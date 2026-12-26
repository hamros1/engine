/// One player against an enemy who slows and holds, with everything between them going over a line.
module engine.apps.rehearse.play;

import engine.apps.rehearse.line : Line, Quality;
import engine.client.predict.moving : Mover;
import engine.client.view.track : Pose, ServerClock, Track;
import engine.core.flags : Flags;
import engine.core.math : length, lerp, Vec3;
import engine.core.random : Random;
import engine.core.time : Tick, ticksPerSecond;
import engine.game.cast_ : whyNot;
import engine.game.collision : CollisionMap;
import engine.game.control;
import engine.game.defs;
import engine.game.events : CastFailure;
import engine.game.mapdata : buildCollision, MapTables, standingAt;
import engine.game.rules : Rules;
import engine.game.step : Command, Move, step, UseSpell;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol.messages : JumpResult;
import engine.server.intent : InputQueue;
import std.algorithm : max;
import std.math : atan2, PI;

struct Report
{
    int answers;                /// that reached the player
    int corrections;            /// individual result or snapshot corrections over 0.011 yards
    double largest = 0;         /// correction, in yards
    double largestNet = 0;      /// physical displacement over all deliveries in one step
    double roughest = 0;        /// the longest way that the own unit was shown to go in one step, in yards
    double enemyOff = 0;        /// the most that the enemy was shown away from where it had been, in yards
    double enemyRoughest = 0;
    double enemyAgeMs = 0;      /// how old what is shown of the enemy is, on average
    double travelled = 0;       /// yards that the server moved the player
}

private enum sendsInputEvery = 2, sendsStateEvery = 3;      /// steps: 30 and 20 times a second
private enum inputsInPacket = 8, pressesInPacket = 4;       /// ours, together the 12 of a message
private enum warmUp = 2 * ticksPerSecond;

private struct Answer
{
    OwnState own;
    Pose enemy;
    uint jumpSerial, jumpThrough;
    JumpResult[] results;
}

/// Calm: the enemy does nothing, so that the line is the only cause of trouble.
Report play(Tables tables, const MapTables places, Quality quality, uint seconds, bool calm, ulong seed) @safe
{
    tables.classStats = tables.classStats.dup;
    foreach (ref row; tables.classStats)
        if (row.stat == Stat.maxHealth)
            row.value *= 1000;                              // nobody dies here
    const map = buildCollision(places);
    auto world = new World(new Rules(tables), map, tables.matchModes[0].id, seed);
    const own = world.spawn(tables.classes[1].id, 80, 0, standingAt(places, places.markers[0].name));
    const enemy = world.spawn(tables.classes[0].id, 80, 1, standingAt(places, places.markers[1].name));
    const tricks = calm ? null : hindrances(world.rules, tables.classes[0].id);

    auto up = Line!(MoveInput[])(quality, seed, 1);
    auto down = Line!Answer(quality, seed, 2);
    auto reliable = quality;
    reliable.inOrder = true;
    auto outcomes = Line!(JumpResult[])(reliable, seed, 5); // ours, independent of movement and keys
    JumpResult[] results;
    InputQueue queue;
    auto mover = Mover(map, world.rules.movement, ownState(world, own, 0));
    ServerClock clock;
    Track track;
    auto keys = Keys(Random(seed, 3)), enemyKeys = Keys(Random(seed, 4));

    Report report;
    Vec3[] enemyWas = [world.unit(enemy).body_.position];
    Vec3 ownBefore, enemyBefore;
    bool heard;
    foreach (ulong now; 1 .. seconds * ticksPerSecond + 1)
    {
        const ms = now * 1000.0 / ticksPerSecond;
        // the client
        keys.next(now);
        if (world.rounds.number && Tick(now) <= world.rounds.begins)
            mover.rest();       // in the break before a round the server lets nobody move, and the game's own client takes no steps then either
        else
            mover.step(keys.buttons, keys.facing);
        if (now % sendsInputEvery == 0)
            up.send(mover.recent(inputsInPacket, pressesInPacket), ms);

        // the server
        foreach (inputs; up.receive(ms))
            results ~= queue.receive(inputs, cast(uint) world.now.number);
        const before = world.unit(own).body_.position;
        enemyKeys.next(now);
        step(world, [Command(own, typeof(Command.action)(moveOf(queue.take(), queue.late)))]
            ~ hinder(world, enemy, own, tricks, enemyKeys, now));
        results ~= queue.finish(cast(uint) world.now.number, world.unit(own).tookOff, world.unit(own).body_.remembers > 0);
        report.travelled += length(world.unit(own).body_.position - before);
        enemyWas ~= world.unit(enemy).body_.position;
        if (now % sendsStateEvery == 0)
        {
            const body_ = world.unit(enemy).body_;
            down.send(Answer(ownState(world, own, queue.lastInput),
                Pose(world.now, body_.position, body_.facing, body_.medium), queue.jumpSerial, queue.jumpThrough,
                quality.inOrder ? results : null), ms);
            if (!quality.inOrder)
            {
                if (results.length)
                    outcomes.send(results, ms);
                else
                    outcomes.idle(ms);
            }
            results = null;
        }

        // the client again
        void measure(float off) @safe
        {
            if (now > warmUp)
            {
                report.corrections += off > 0.011;
                report.largest = max(report.largest, off);
            }
        }
        const beforeDelivery = mover.state.body_.position;
        foreach (batch; outcomes.receive(ms))
            foreach (result; batch)
                measure(mover.result(result));
        foreach (answer; down.receive(ms))
        {
            foreach (result; answer.results)
                measure(mover.result(result));
            measure(mover.answer(answer.own, answer.jumpSerial, answer.jumpThrough));
            clock.heard(answer.own.at, now);
            track.heard(answer.enemy);
            heard = true;
            if (now <= warmUp)
                continue;
            report.answers++;
        }
        if (now > warmUp)
            report.largestNet = max(report.largestNet, length(mover.state.body_.position - beforeDelivery));
        if (!heard)
            continue;
        const time = clock.tick(now);
        const ownNow = mover.shown, enemyNow = track.shown(time).position;
        if (now > warmUp)
        {
            report.roughest = max(report.roughest, length(ownNow - ownBefore));
            report.enemyRoughest = max(report.enemyRoughest, length(enemyNow - enemyBefore));
            report.enemyOff = max(report.enemyOff, length(enemyNow - at(enemyWas, time - Track.delay)));
            report.enemyAgeMs += (now - (time - Track.delay)) * 1000 / ticksPerSecond / (seconds * ticksPerSecond - warmUp);
        }
        ownBefore = ownNow;
        enemyBefore = enemyNow;
    }
    return report;
}

private Vec3 at(const Vec3[] positions, double tick) @safe
{
    const whole = cast(size_t) max(0, tick);
    return whole + 1 < positions.length ? lerp(positions[whole], positions[whole + 1], cast(float)(tick - whole)) : positions[$ - 1];
}

/// Somebody who runs about, changes direction often, and likes to jump.
private struct Keys
{
    Random random;
    Flags!Button buttons;
    float facing = 0;

    void next(ulong now) @safe
    {
        buttons.remove(Button.jump);
        facing += random.between(-30, 30) * 0.002f;
        if (facing > PI || facing < -PI)
            facing = 0;
        if (random.below(60) == 0)
            buttons.add(Button.jump);
        if (random.below(25) != 0)
            return;
        buttons = Flags!Button.init;
        if (random.below(10) < 8)
            buttons.add(random.below(5) ? Button.forward : Button.back);
        if (random.below(10) < 4)
            buttons.add(random.below(2) ? Button.left : Button.right);
    }
}

/// What this class has that slows or holds somebody else.
private const(SpellId)[] hindrances(const Rules rules, ClassId class_) @safe
{
    SpellId[] found;
    foreach (ref row; rules.tables.classSpells)
    {
        bool hinders;
        foreach (ref effect; rules.effectsOf(row.spell))
            hinders |= effect.targets.shape != Shape.caster && (effect.aura == AuraKind.root || effect.aura == AuraKind.speedDown);
        if (row.class_ == class_ && hinders)
            found ~= row.spell;
    }
    return found;
}

/// Runs about for two seconds, then stands for two and casts.
private Command[] hinder(const World world, UnitId self, UnitId victim, const SpellId[] tricks, const Keys keys, ulong now) @safe
{
    const unit = world.unit(self);
    const to = world.unit(victim).body_.position - unit.body_.position;
    const casts = tricks.length && now / (2 * ticksPerSecond) % 2 == 1;
    if (!casts)
    {
        auto move = moveOf(MoveInput(0, keys.buttons, keys.facing));
        if (tricks.length && length(to) > 8)
            move = Move(to, atan2(to.y, to.x));
        return [Command(self, typeof(Command.action)(move))];
    }
    auto commands = [Command(self, typeof(Command.action)(Move(Vec3.init, atan2(to.y, to.x))))];
    foreach (spell; tricks)
        if (whyNot(world, unit, spell, victim, false) == CastFailure.none)
            return commands ~ Command(self, typeof(Command.action)(UseSpell(spell, victim)));
    return commands;
}

version (unittest)
{
    import engine.apps.rehearse.files : baseline, smallArena;

    private Report tried(Quality quality, bool calm, ulong seed = 1)
    {
        return play(baseline("../.."), smallArena("../.."), quality, 60, calm, seed);
    }
}

unittest // if nothing is lost and nobody interferes, the guess is always right, at any distance
{
    foreach (ping; [0, 40, 100, 300])
    {
        const report = tried(Quality("", ping), true);
        assert(report.answers > 1100 && report.corrections == 0 && report.largest == 0);
        assert(report.enemyOff < 0.2 && report.travelled > 150);
    }
}

unittest // what the enemy does cannot be guessed, and is put right
{
    const report = tried(Quality("", 100), false);
    assert(report.corrections > 0 && report.corrections < report.answers / 10);
    assert(report.largest < 3);
}

unittest // a poor line still lets the player move, and shows nobody leaping about
{
    foreach (ulong seed; 1 .. 6)
    {
        const report = tried(Quality("", 200, 60, 5), true, seed);
        // the most: a turn that was lost just before a jump, because in the air there is no steering
        assert(report.answers > 1000 && report.largest < 2.5 && report.travelled > 150);
        assert(report.roughest < 0.6 && report.enemyRoughest < 1);
    }
}

unittest // over TCP nothing is lost, but it comes in clumps
{
    const report = tried(Quality("", 100, 20, 1, true), true);
    assert(report.answers > 1100 && report.largest < 2.5 && report.travelled > 150);
}

unittest // the same seed gives the same report
{
    assert(tried(Quality("", 100, 20, 1), false, 3) == tried(Quality("", 100, 20, 1), false, 3));
}

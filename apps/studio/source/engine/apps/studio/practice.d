/// One Studio partner operating its own controls. It cannot see the human's commands.
module engine.apps.studio.practice;

import engine.apps.studio.practiceways : breaksByStep, counters, leftBehind, open;
import engine.core.math : dot, length, normalized, Vec3;
import engine.core.random : Random;
import engine.core.table : Key, Numbered, Ref, Table;
import engine.core.time : fromMs, Ticks, ticksPerSecond;
import engine.game.auras : hasAura;
import engine.game.cast_ : whyNot;
import engine.game.control : Button, MoveInput, moveOf;
import engine.game.defs : AuraKind, EffectKind, ClassDef, ClassId, DisplaceDirection, SpellDef, SpellFlag, SpellId, Stat, ZoneShape, ZoneStart;
import engine.game.events : CastFailure;
import engine.game.rules : Rules;
import engine.game.channel : heldBy;
import engine.game.marks : marksOn;
import engine.game.sight : isSmoked;
import engine.game.space : canSee, distance, limitsOf, mayAttack, mayHelp;
import engine.game.step : ChooseTalent, Command, StopCasting, UseSpell;
import engine.game.talents : isFor;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import engine.game.zones : inside;
import std.algorithm : any, filter, max, min;
import std.array : array;
import std.math : atan2, cos, PI, sin;

@Table("practice") struct PracticeDef
{
    @Key uint id;
    @Ref!ClassDef ClassId class_;
    ushort reactMs;                 /// this late it knows what the enemy and its own health do
    ubyte hurtPercent;              /// of its health, and below
    ubyte feintPercent;
    ubyte cancelFromPercent;
    ubyte cancelToPercent;
}

/// Ready: whenever it can. The others also wait for what they name.
enum When : ubyte { ready, enemyCasts, enemyClose, enemyFar, hurt, stunned, slowed, hot,
    primed,                         /// what the move spends is on the enemy
    friendHurt, friendInDanger }   /// oneself too, if the spell allows that

@Table("practice_moves") struct PracticeMoveDef
{
    @Key @Numbered uint id;
    @Ref!PracticeDef uint practice;
    ubyte order;                    /// the lowest that fits is used
    @Ref!SpellDef SpellId spell;
    When when;
}

/// What a person at the screen knows of one moment.
private struct Seen
{
    bool visible;
    Vec3 position;
    SpellId spell;                  /// what the enemy winds up, if it can hurt
    long elapsed, length;           /// of its bar, in steps
    bool hurt, stunned, slowed, hot;    /// of its own body. hot: at least 60% of its power
    UnitId weakest, weakestFriend;  /// on its side, with the least health, and the same without itself
    int weakestPercent = 100, friendPercent = 100;
}

final class Practice
{
    private PracticeDef row;
    private PracticeMoveDef[] moves;
    private Random random;
    private uint request, attempt;
    private Ticks cancelAt;
    private bool feinted;           /// the next press is not another wind-up, if there is a choice
    private Seen[] past;            /// the oldest first, never more than the reaction needs
    private bool answering;         /// an enemy's bar is being watched
    private int answerPercent;
    private bool chosen;            /// its talents, in this match
    private bool hides;
    private Vec3 shelter;
    private int turn = 1;           /// the side on which it walks around things
    private Command[2] commands;    // steering and at most one press

    this(PracticeDef row, const PracticeMoveDef[] all, const Rules rules, Random random)
    {
        import std.algorithm : sort;

        this.row = row;
        this.random = random;
        foreach (ref move; all)
            if (move.practice == row.id)
                moves ~= move;
        moves.sort!((a, b) => a.order < b.order);
        check(rules);
    }

    /// Whether its rows still fit the rules.
    void check(const Rules rules) const
    {
        import std.conv : text;
        import std.exception : enforce;

        const name = text("practice row ", row.id);
        enforce(row.feintPercent <= 100 && row.cancelFromPercent > 0 && row.cancelFromPercent <= row.cancelToPercent
            && row.cancelToPercent < 100, name ~ " needs a chance and an interval inside the cast");
        enforce(row.reactMs > 0 && row.reactMs <= 2000 && row.hurtPercent <= 100, name ~ " needs a time to react and a share of health");
        enforce(moves.any!(move => move.when == When.ready && rules.isHarmful(move.spell) && rules.needsTarget(move.spell)),
            name ~ " needs an attack that is ready");
        foreach (i, ref move; moves)
        {
            enforce(!i || moves[i - 1].order != move.order, text(name, " has two moves with the order ", move.order));
            enforce(rules.tables.classSpells.any!(known => known.class_ == row.class_ && known.spell == move.spell)
                && !rules.isPassive(move.spell), text(name, " does not know the spell of move ", move.order));
        }
    }

    /// Keep the random stream across rematches, never an old plan.
    void reset()
    {
        request = attempt = 0;
        cancelAt = Ticks.init;
        past = null;
        feinted = answering = hides = chosen = false;
    }

    /// One of each row, before anything else. It does not use up the dice for the fight.
    private Command[] talents(const World world, const ref Unit unit)
    {
        chosen = true;
        auto dice = random;
        Command[] choices;
        foreach (ref row; world.rules.tables.talentRows)
        {
            auto options = world.rules.tables.talents.filter!(talent => isFor(talent, unit.class_) && talent.row == row.id).array;
            if (!options.length)
                continue;
            const pick = dice.below(cast(uint) options.length + row.beforeFighting);      // what may stay empty sometimes does
            if (pick < options.length)
                choices ~= Command(unit.id, typeof(Command.action)(ChooseTalent(options[pick].id)));
        }
        return choices;
    }

    Command[] think(const World world, UnitId self, UnitId enemy, bool fights)
    {
        const unit = world.unit(self);
        if (!unit.alive)
            return null;
        if (fights && !chosen)
            return talents(world, unit);
        Seen seen;
        if (fights)
            seen = remember(world, unit, world.unit(enemy));
        else
            past = null;
        if (!seen.visible)
        {
            answering = hides = feinted = false;
            return unit.isCasting ? press(self, still(unit.body_.facing), StopCasting(unit.cast_.request))
                : steer(self, still(unit.body_.facing));
        }
        const to = seen.position - unit.body_.position;
        const facing = to.x || to.y ? cast(float) atan2(to.y, to.x) : unit.body_.facing;
        Vec3 aside;
        if (seesLine(world, unit, aside))
            return steer(self, aside == unit.body_.position ? still(facing) : towards(world, unit.body_.position, aside));
        const gap = length(to);
        const answers = watch(seen);
        if (unit.isCasting)
        {
            if (!cancels(world, unit))
                return steer(self, kite(world, unit, unit.cast_.spell, facing, gap));
            feinted = true;
            return press(self, still(facing), StopCasting(unit.cast_.request));
        }

        if (const held = heldBy(world, self).spell)
            if (!seen.hurt && !answers)
                return steer(self, kite(world, unit, held, facing, gap));
        auto movement = walk(world, unit, seen, facing, gap);
        const wary = hides || flees(world, unit, gap, world.rules.combat.meleeReachMin);
        // After a fake first look for something without a wind-up.
        foreach (anything; feinted ? [false, true] : [true])
            foreach (ref move; moves)
            {
                const spell = world.rules.spell(move.spell);
                if (spell.castMs && (!anything || wary && breaksByStep(world.rules, move.spell)) || !fits(world, unit, enemy, seen, move, gap, answers))
                    continue;
                MoveInput travel;
                if (auto effect = world.rules.displacement(move.spell))
                    if (effect.direction == DisplaceDirection.fromInput)
                    {
                        const ahead = move.when == When.enemyFar;
                        if (ahead && gap < effect.travelDistance)
                            continue;       // it would land behind the enemy
                        travel.facing = facing;
                        travel.buttons.add(ahead ? Button.forward : Button.back);
                    }
                UnitId whom = enemy;
                float look = facing;
                if (world.rules.helps(move.spell))
                {
                    whom = spell.flags.has(SpellFlag.othersOnly) ? seen.weakestFriend : seen.weakest;
                    if (!whom || !world.unit(whom).alive)
                        continue;
                    const way = world.unit(whom).body_.position - unit.body_.position;
                    if (whom != self)
                        look = cast(float) atan2(way.y, way.x);
                }
                const reason = whyNot(world, unit, move.spell, whom, false, false, travel);
                if (reason == CastFailure.moving || reason == CastFailure.notFacing)
                    return steer(self, still(look));        // stand and look first
                if (whom != enemy && (reason == CastFailure.outOfRange || reason == CastFailure.notInSight) && distance(unit, world.unit(whom)) > spell.minRange)
                    return steer(self, towards(world, unit.body_.position, world.unit(whom).body_.position));
                if (reason != CastFailure.none)
                    continue;
                feinted = false;
                if (movement.facing != look)
                    movement = still(look);
                return press(self, movement, UseSpell(move.spell, whom, ++request, 0, travel));
            }
        return steer(self, movement);
    }

    private static MoveInput still(float facing)
    {
        MoveInput input = {facing: facing};
        return input;
    }

    /// Whatever may be cast on the move is cast backing away.
    private MoveInput kite(const World world, const ref Unit unit, SpellId spell, float facing, float gap) const
    {
        enum float enough = 20, look = 2;   // ours, yards
        MoveInput input = {facing: facing};
        const behind = unit.body_.position - Vec3(cos(facing), sin(facing), 0) * look;
        if (!breaksByStep(world.rules, spell) && !meleeFighter(world.rules) && gap < enough && open(world, unit.body_.position, behind))
            input.buttons.add(Button.back);
        return input;
    }

    private Command[] steer(UnitId self, MoveInput movement)
    {
        commands[0] = Command(self, typeof(Command.action)(moveOf(movement)));
        return commands[0 .. 1];
    }

    private Command[] press(T)(UnitId self, MoveInput movement, T action)
    {
        steer(self, movement);
        commands[1] = Command(self, typeof(Command.action)(action));
        return commands[];
    }

    /// Does an enemy's line lie there, and has it had the time to see that? Then the nearest way out, or this place until it is over.
    private bool seesLine(const World world, const ref Unit unit, out Vec3 aside) const
    {
        enum float margin = 0.5f;       // ours, yards beyond the edge
        const at = unit.body_.position;
        foreach (ref zone; world.zones)
        {
            const def = world.rules.zone(zone.def);
            if (def.shape != ZoneShape.line && !def.endSpell || zone.side == unit.side || world.now - zone.begins < fromMs(row.reactMs))
                continue;
            if (def.shape != ZoneShape.line)
            {
                const way = Vec3(at.x - zone.at.x, at.y - zone.at.y, 0);
                aside = zone.at + (length(way) > 0 ? way / length(way) : Vec3(1, 0, 0)) * (def.radius + margin);
                if (inside(def, zone, at) && open(world, at, aside))
                    return true;
                continue;
            }
            aside = at;
            if (!inside(def, zone, at))
            {
                if (def.start == ZoneStart.launched)
                    continue;       // it stays where it is
                return true;
            }
            const left = Vec3(-sin(zone.facing), cos(zone.facing), 0);
            const across = dot(at - zone.at, left);
            foreach (sign; across < 0 ? [-1, 1] : [1, -1])
            {
                aside = at + left * (sign * (def.width / 2 + margin) - across);
                if (open(world, at, aside))
                    return true;
            }
            return true;
        }
        return false;
    }

    /// Notes this step and returns the one that has reached the mind by now.
    private Seen remember(const World world, const ref Unit unit, const ref Unit target)
    {
        Seen now = {hurt: unit.health * 100L <= unit.stat(Stat.maxHealth) * row.hurtPercent, stunned: hasAura(world, unit, AuraKind.stun),
            slowed: hasAura(world, unit, AuraKind.speedDown) || hasAura(world, unit, AuraKind.root)};
        const power = world.rules.class_(unit.class_).power;
        now.hot = unit.powers[power].whole * 5 >= world.maximumOf(unit, power) * 3;
        foreach (ref friend; world.units)
            if (mayHelp(unit, friend))
            {
                const percent = cast(int)(friend.health * 100L / cast(long) friend.stat(Stat.maxHealth));
                if (!now.weakest || percent < now.weakestPercent)
                {
                    now.weakest = friend.id;
                    now.weakestPercent = percent;
                }
                if (friend.id != unit.id && (!now.weakestFriend || percent < now.friendPercent))
                {
                    now.weakestFriend = friend.id;
                    now.friendPercent = percent;
                }
            }
        now.visible = mayAttack(unit, target) && canSee(world, unit, target);
        if (now.visible)
        {
            now.position = target.body_.position;
            if (target.isCasting && world.rules.isHarmful(target.cast_.spell))
            {
                now.spell = target.cast_.spell;
                now.length = target.cast_.length.count;
                now.elapsed = now.length - (target.cast_.ends - world.now).count;
            }
        }
        past ~= now;
        if (past.length <= fromMs(row.reactMs).count)
            return Seen.init;
        const known = past[0];
        past = past[1 .. $];
        return known;
    }

    /// Is it time to answer the enemy's bar? Nobody knows a fake, so the moment is drawn from the part in which it fakes itself.
    private bool watch(const ref Seen seen)
    {
        if (!seen.spell)
        {
            answering = hides = false;
            return false;
        }
        if (!answering)
        {
            answering = true;
            answerPercent = random.between(0, row.cancelToPercent);
        }
        return seen.elapsed * 100 >= seen.length * answerPercent;
    }

    /// Choose once, only on seeing our own actual bar. Count progress after any pushback.
    private bool cancels(const World world, const ref Unit unit)
    {
        const active = unit.cast_;
        if (!active.request || active.request != request)
            return false;
        const left = active.ends - world.now;
        if (attempt != active.request)
        {
            attempt = active.request;
            cancelAt = Ticks.init;
            const low = (active.length.count * row.cancelFromPercent + 99) / 100;
            const high = active.length.count * row.cancelToPercent / 100;
            if (low <= high && random.percent(row.feintPercent))
                cancelAt = Ticks(random.between(cast(int) low, cast(int) high));
        }
        // Commands are for the next step, before cast completion.
        return cancelAt.count && active.length.count - left.count + 1 >= cancelAt.count;
    }

    private bool fits(const World world, const ref Unit unit, UnitId enemy, const ref Seen seen,
        const ref PracticeMoveDef move, float gap, bool answers) const
    {
        const close = gap <= world.rules.combat.meleeReachMin;
        Vec3 left;
        if (leftBehind(world, unit, move.spell, left))      // go back when it helps
            return (close || seen.hurt) && length(left - unit.body_.position) > 8;     // ours, yards
        final switch (move.when)
        {
            case When.enemyCasts:   // a counter lasts only so long
                return answers && (!counters(world.rules, move.spell)
                    || seen.length - seen.elapsed - fromMs(row.reactMs).count <= fromMs(world.rules.spell(move.spell).durationMs).count * 3 / 4);
            case When.enemyClose: return close;
            case When.enemyFar: return !close;
            case When.hurt: return seen.hurt;
            case When.friendHurt, When.friendInDanger:
                enum hurt = 80, inDanger = 50;      // ours, percent of health
                const alone = world.rules.spell(move.spell).flags.has(SpellFlag.othersOnly);
                const whom = alone ? seen.weakestFriend : seen.weakest;
                return (alone ? seen.friendPercent : seen.weakestPercent) < (move.when == When.friendHurt ? hurt : inDanger)
                    && !world.unit(whom).auras.any!(aura => aura.caster == unit.id && aura.spell == move.spell);
            case When.primed:
                enum enough = 4;                    // ours, marks
                if (const wanted = world.rules.spell(move.spell).marks)
                    return marksOn(world, unit.id, world.unit(enemy)) >= min(enough, wanted);
                import engine.game.modifiers : shareTag;
                foreach (ref effect; world.rules.effectsOf(move.spell))
                    if (effect.kind == EffectKind.spendAura)
                        return world.unit(enemy).auras.any!(aura => aura.caster == unit.id && shareTag(effect.affects, world.rules.spell(aura.spell).tags));
                return false;
            case When.slowed: return seen.slowed;
            case When.hot: return seen.hot;
            case When.stunned: return seen.stunned && hasAura(world, unit, AuraKind.stun);
            case When.ready:        // not again while the last one still works
                return !world.unit(enemy).auras.any!(aura => aura.caster == unit.id && aura.spell == move.spell);
        }
    }

    /// Does it fight with what only reaches a neighbour?
    private bool meleeFighter(const Rules rules) const
    {
        return moves.any!(move => move.when == When.ready && rules.spell(move.spell).flags.has(SpellFlag.meleeRange));
    }

    private MoveInput walk(const World world, const ref Unit unit, const ref Seen seen, float facing, float gap)
    {
        const at = unit.body_.position;
        MoveInput stand = {facing: facing};
        const melee = meleeFighter(world.rules);
        const reach = world.rules.combat.meleeReachMin;
        const speed = world.rules.movement.runSpeed;
        if (seen.spell && !hides && !(melee && gap <= reach) && !world.rules.spell(seen.spell).flags.has(SpellFlag.meleeRange))
        {
            const spent = seen.elapsed + past.length;       // a cast that was delayed can be over its first length
            hides = findShelter(world, at, seen, spent < seen.length ? speed * (seen.length - spent) / ticksPerSecond : 0);
        }
        if (hides)
            return length(shelter - at) < speed / ticksPerSecond ? stand : towards(world, at, shelter);

        const eyes = Vec3(0, 0, world.rules.movement.bodyHeight);
        const clear = world.map.isClear(at + eyes, seen.position + eyes) && !isSmoked(world, at, seen.position);
        if (!clear)
            return towards(world, at, seen.position);
        if (melee)      // so near that whoever runs is still in reach when it is noticed
            return gap > max(1.0f, reach - speed * row.reactMs / 1000) ? towards(world, at, seen.position) : stand;
        if (gap > farthest(world.rules) - reach)
            return towards(world, at, seen.position);
        if (flees(world, unit, gap, 2 * reach))
            return towards(world, at, at + (at - seen.position));
        return stand;
    }

    /// Whoever fights from afar runs from a neighbour, unless something holds it.
    private bool flees(const World world, const ref Unit unit, float gap, float within) const
    {
        return gap <= within && !meleeFighter(world.rules) && !limitsOf(world, unit).held;
    }

    /// From where all its attacks reach.
    private float farthest(const Rules rules) const
    {

        float result = float.max;
        foreach (ref move; moves)
            if (move.when == When.ready && rules.needsTarget(move.spell))
                result = min(result, rules.spell(move.spell).range);
        return result;
    }

    /// The nearest place that the enemy's eyes do not reach and that can be reached in time.
    private bool findShelter(const World world, Vec3 at, const ref Seen seen, float within)
    {
        enum directions = 24, spacing = 0.5f;       // ours, how finely it looks around
        const eyes = Vec3(0, 0, world.rules.movement.bodyHeight);
        for (float far = 0; far <= within; far += spacing)
            foreach (i; 0 .. directions)
            {
                const angle = i * 2 * PI / directions;
                const place = at + Vec3(cos(angle), sin(angle), 0) * far;
                if (!world.map.isClear(seen.position + eyes, place + eyes) && open(world, at, place))
                {
                    shelter = place;
                    return true;
                }
            }
        return false;
    }

    /// Straight ahead, or along whatever stands in the way.
    private MoveInput towards(const World world, Vec3 at, Vec3 goal)
    {
        enum look = 3.0f;           // ours, yards
        Vec3 way = goal - at;
        way.z = 0;
        const far = length(way);
        const heading = cast(float) atan2(way.y, way.x);
        MoveInput result = {facing: heading};
        result.buttons.add(Button.forward);
        const step = far < look ? far : look;
        foreach (i; 0 .. 7)
            foreach (side; [turn, -turn])
            {
                const angle = heading + side * i * PI / 8;
                if (!open(world, at, at + Vec3(cos(angle), sin(angle), 0) * step))
                    continue;
                if (i)
                    turn = side;
                result.facing = cast(float) angle;
                return result;
            }
        return result;
    }
}

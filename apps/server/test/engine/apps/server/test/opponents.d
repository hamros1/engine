/// The computer's opponents on the server, with the real rows of our own classes.
module engine.apps.server.test.opponents;

import engine.apps.server.house : opponentsOf, MindTables, plansOf;
import engine.assets.content : Content;
import engine.core.math : length;
import engine.core.random : Random;
import engine.game.defs : ClassId, SpellId, Stat, Tables;
import engine.game.encounter : Encounter;
import engine.game.events : CastLaunched;
import engine.game.mind : Mind;
import engine.game.minds : mindOf;
import engine.game.partner : Partner;
import engine.game.rules : Rules;
import engine.game.space : mayAttack;
import engine.game.step : Command, step, UseSpell;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.server.area : Area, Seat;
import engine.server.arearows : AreaPlan;
import std.algorithm : all, any, canFind, count, countUntil, filter, find, map, reduce;
import std.array : array;
import std.conv : text;
import std.exception : assertThrown;
import std.sumtype : match;

private enum first = UnitId(1), second = UnitId(2);
private enum narai = ClassId(13);

private struct Launch
{
    uint spell, step;
}

/// The arena of the set, and what is needed to fight in it.
private struct Arena
{
    const Content content;
    const Rules rules;
    const MindTables rows;
    const(AreaPlan)[] plans;

    static Arena open(bool rounds = false)
    {
        const content = Content.named("../..", "free");
        auto tables = content.load!Tables;
        if (!rounds)
            foreach (ref row; tables.matchModes)
                row.roundsToWin = row.breakMs = row.pauseMs = 0;  // one fight, from the first step to the last
        return Arena(content, new Rules(tables), content.load!MindTables, plansOf(content).find!(plan => plan.kind.ends)[0 .. 1]);
    }

    Seat[] seats(ClassId one, ClassId other) const
    {
        return [Seat("Erna", one, 80, 0, plans[0].starts[0]), Seat("Computer", other, 80, 1, plans[0].starts[1])];
    }

    /// Both seats are the computer's, so nobody has to come before it begins.
    Area area(const Seat[] seats, ulong seed, Mind[2] minds) const
    {
        const plan = &plans[0];
        auto kind = cast() plan.kind;
        kind.startMs = 0;
        auto area = new Area(kind, rules, plan.map, plan.area.mode, 1, 8, seats, seed, plan.area.map);
        area.seat(first, minds[0]);
        area.seat(second, minds[1]);
        return area;
    }

    World world(const Seat[] seats, ulong seed) const
    {
        auto world = new World(rules, plans[0].map, plans[0].area.mode, seed);
        foreach (ref seat; seats)
            world.spawn(seat.class_, seat.level, seat.side, seat.start);
        return world;
    }
}

/// How the server chose an enemy until batch 1: the nearest who lives, anew in every step.
private Command[] asBefore(const World world, UnitId who, Mind mind)
{
    const self = world.unit(who);
    UnitId enemy;
    float nearest = float.infinity;
    foreach (ref unit; world.units)
    {
        const far = length(unit.body_.position - self.body_.position);
        if (unit.alive && mayAttack(self, unit) && far < nearest)
        {
            nearest = far;
            enemy = unit.id;
        }
    }
    return self.alive && enemy ? mind.think(world, who, enemy, true) : null;
}

/// Hides in the first step, and then stands there.
private final class Hider : Mind
{
    private SpellId spell;
    private bool hidden;

    this(SpellId spell) { this.spell = spell; }
    void check(const Rules) const {}
    void reset() {}
    uint reactMs() const => 0;
    Command[] think(const World, UnitId self, UnitId, bool)
    {
        if (hidden)
            return null;
        hidden = true;
        return [Command(self, typeof(Command.action)(UseSpell(spell, self)))];
    }
}

unittest // One against one, the arena's opponents do in every step what they did before, to the end of the fight. Each class once from each side, and once against somebody hidden.
{
    const arena = Arena.open;
    const all = opponentsOf(arena.rows, arena.rules).filter!(one => !one.isCreature).array;
    assert(all.map!(one => one.class_).array == [4, 3, 5, 6, 7, 8, 9, 10, 11, 12].map!(id => ClassId(id)).array);   // the same list, or the seed would choose others
    const stealth = arena.rows.spells[arena.content.namesIn("spells").countUntil("stealth")].id;
    foreach (i; 0 .. 2 * all.length)
    {
        const hides = i >= all.length;
        const computer = &all[i % all.length], enemy = &all[(i + 3) % all.length];
        const seed = 40 + i;
        Mind[2] minds() { return [hides ? new Hider(stealth) : enemy.made(Random(seed)), computer.made(Random(seed, 1))]; }
        const seats = arena.seats(hides ? ClassId(2) : enemy.class_, computer.class_);
        auto area = arena.area(seats, seed, minds);
        auto before = arena.world(seats, seed);
        auto old = minds;
        size_t blows;
        foreach (now; 0 .. 60 * (hides ? 30 : 180))
        {
            if (before.ended)
                break;
            area.advance();
            auto commands = asBefore(before, first, old[0]).dup;
            step(before, commands ~ asBefore(before, second, old[1]));
            assert(area.state.units == before.units && area.state.events == before.events && area.isOver == before.ended,
                text("class ", computer.class_, ", step ", now));
            blows += before.events.length;
        }
        assert(hides ? before.unit(second).talents.length > 0 : blows > 100, text(computer.class_, " ", blows));
    }
}

unittest // A creature is only for where rows bring it, also with a row in practice
{
    const arena = Arena.open;
    auto rows = arena.content.load!MindTables;
    auto more = rows.practice[0];
    more.id = 11;
    more.class_ = narai;
    rows.practice ~= more;
    const all = opponentsOf(rows, arena.rules);
    const creatures = arena.rules.tables.creatures;
    assert(all.count!(one => !one.isCreature) == 10 && all.all!(one => one.isCreature == creatures.any!((ref const row) => row.class_ == one.class_)));
    foreach (ref one; all)
        if (one.isCreature)                 // the training post has no rows to fight by
        {
            const fights = rows.encounterPhases.any!((ref const row) => row.class_ == one.class_);
            assert((cast(Encounter) one.made(Random(1)) !is null) == fights && (fights || one.class_ == ClassId(14) && !one.made(Random(1))));
        }
}

unittest // Boss rows that do not fit are refused when the server starts
{
    const arena = Arena.open;
    auto rows = arena.content.load!MindTables;
    rows.encounterPhases[0].fromPercent = 90;
    assertThrown(opponentsOf(rows, arena.rules));
}

/// Does nothing at all.
private final class Dummy : Mind
{
    void check(const Rules) const {}
    void reset() {}
    uint reactMs() const => 0;
    Command[] think(const World, UnitId, UnitId, bool) { return null; }
}

unittest // Narai on the server makes the same moves as in Studio from the same seed, in both phases: against each class, and against somebody who only stands there
{
    const arena = Arena.open;
    foreach (id; 2 .. 13)
    {
        const stands = id == 2;
        const enemy = ClassId(stands ? 3 : id), seed = 70UL + id;
        Mind one() { return stands ? new Dummy : mindOf(arena.rows, enemy, arena.rules, Random(seed, 1)); }
        Mind boss() { return mindOf(arena.rows, narai, arena.rules, Random(seed)); }
        const seats = arena.seats(enemy, narai);
        auto area = arena.area(seats, seed, [one, boss]);
        // Studio's own loop
        auto studio = arena.world(seats, seed);
        auto partners = [Partner(true, one), Partner(true, boss)];
        Launch[] launches;
        foreach (now; 0 .. 60 * 60)
        {
            if (studio.ended)
                break;
            if (now == 60 * 20)
                foreach (world; [studio, cast(World) area.state])
                    world.unit(second).health = 900_000;        // half, where the second phase begins
            area.advance();
            Command[] commands;
            foreach (i, ref partner; partners)
                commands ~= partner.think(studio, UnitId(cast(uint) i + 1));
            step(studio, commands);
            assert(area.state.units == studio.units && area.state.events == studio.events && area.isOver == studio.ended, text("against ", enemy, ", step ", now));
            foreach (ref event; studio.events)
                event.match!((const CastLaunched go) { if (go.caster == second) launches ~= Launch(go.spell.value, now); }, (const _) {});
        }
        // Long Arms is due after 2 s and winds up for 1.5: step 210, and again 7 s after its press. Rising Spears after 6 s, at once. The Cross after 12 s, with a
        // wind-up of 2.5. At 17 s the spears are due again but wait for the arms, which land at 17.5. At 20 s it changes.
        if (stands)
            assert(launches[0 .. 7] == [Launch(320, 210), Launch(321, 360), Launch(320, 630), Launch(323, 870), Launch(320, 1050), Launch(321, 1051), Launch(329, 1200)]);
        assert(launches.canFind!(one => one.spell == 329), text("against ", enemy));
    }
}

unittest // Two computers play a whole match in rounds: 480 steps of break before each, in which nobody moves, 120 more after a blow, and the first with two rounds has won
{
    import engine.game.practiceways : anyVow;
    import engine.game.rounds : isBreak, isPause;
    import engine.game.talents : isVow;

    const arena = Arena.open(true);
    const all = opponentsOf(arena.rows, arena.rules).filter!(one => !one.isCreature).array;
    size_t vows;
    foreach (i; 0 .. all.length)
    {
        const one = &all[i], other = &all[(i + 3) % all.length], seed = 70 + i;
        auto seats = arena.seats(one.class_, other.class_);
        auto oaths = Random(seed, 2);
        foreach (ref seat; seats)
            seat.kept = [anyVow(arena.rules, oaths)];
        auto area = arena.area(seats, seed, [one.made(Random(seed)), other.made(Random(seed, 1))]);
        const world = area.state;
        uint number, breaks;
        size_t wins;
        while (!area.isOver)
        {
            area.advance();
            assert(world.now.number < 90_000, text("no end: class ", one.class_, " and ", other.class_));      // the 25 minutes
            const won = reduce!"a + b"(0, world.rounds.won);
            if (won != wins)
            {
                assert(won == wins + 1 && (area.isOver || world.rounds.begins.number == world.now.number + 600));
                wins = won;
            }
            else if (isBreak(world) && !isPause(world))
            {
                breaks++;
                foreach (j, ref unit; world.units)
                    assert(unit.alive && unit.body_.position == seats[j].start.position && unit.health == cast(int) unit.stat(Stat.maxHealth));
            }
            if (world.rounds.number != number)
                assert(world.rounds.number == ++number);
        }
        const won = world.rounds.won, winner = area.winner;
        assert(won[winner] == 2 && wins == number && number >= 2 && number <= 3, text(won, winner, number));
        assert(breaks == 480 * number, text(breaks));
        foreach (ref unit; world.units)
            vows += unit.talents.count!(id => isVow(arena.rules, id));
    }
    assert(vows == 2 * all.length, text(vows));      // each computer brings one
}

/// The computer's opponents on the server, with the real rows of our own classes.
module engine.apps.server.test.opponents;

import engine.apps.server.house : opponentsOf, OpponentTables, plansOf;
import engine.assets.content : Content;
import engine.core.math : length;
import engine.core.random : Random;
import engine.game.defs : ClassId, SpellId, Tables;
import engine.game.mind : Mind;
import engine.game.rules : Rules;
import engine.game.space : mayAttack;
import engine.game.step : Command, step, UseSpell;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.server.area : Area, Seat;
import engine.server.arearows : AreaPlan;
import std.algorithm : countUntil, find, map;
import std.array : array;
import std.conv : text;

private enum first = UnitId(1), second = UnitId(2);

/// The arena of the set, and what is needed to fight in it.
private struct Arena
{
    const Content content;
    const Rules rules;
    const OpponentTables rows;
    const(AreaPlan)[] plans;

    static Arena open()
    {
        const content = Content.named("../..", "free");
        string all;
        return Arena(content, new Rules(content.load!Tables), content.load!OpponentTables, plansOf(content, all).find!(plan => plan.kind.ends)[0 .. 1]);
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
    const all = opponentsOf(arena.rows, arena.rules);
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

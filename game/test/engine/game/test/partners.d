/// Whom a unit fights that the computer plays.
module engine.game.test.partners;

import engine.core.math : Vec3;
import engine.game.combat : enterCombat;
import engine.game.mapdata : buildCollision, MapSolidDef, SolidKind;
import engine.game.mind : Mind;
import engine.game.partner : Aim, Partner;
import engine.game.rules : Rules;
import engine.game.step : CancelAura, Command, step;
import engine.game.test.support;
import engine.game.unit : Body, place, UnitId;
import engine.game.world : World;

private enum third = UnitId(3);

/// Only remembers against whom it was asked to fight, and how often it had to begin anew.
private final class Watcher : Mind
{
    UnitId enemy;
    uint resets;
    private uint reacts;

    this(uint reacts = 0) { this.reacts = reacts; }
    uint reactMs() const => reacts;

    void check(const Rules) const {}
    void reset() { resets++; }
    Command[] think(const World, UnitId, UnitId enemy, bool)
    {
        this.enemy = enemy;
        return null;
    }
}

/// The unit stands at 0, its first enemy at so many yards to one side, and the second at so many to the other.
private World between(float one, float other)
{
    auto world = duel(withoutLuck, rogue, mage, one);
    world.spawn(mage, 80, 1, Body(Vec3(-other, 0, 0), 0));
    return world;
}

unittest // It keeps its first enemy at 10 yards when another comes to 8 or 5, and changes at under 5, which is less than half as far
{
    auto world = between(10, 30);
    auto mind = new Watcher;
    auto partner = Partner(true, mind);
    UnitId at(float other)
    {
        world.unit(third).body_.position = Vec3(-other, 0, 0);
        partner.think(world, first);
        return mind.enemy;
    }
    assert(at(30) == second && at(8) == second && at(5) == second);
    assert(at(4.9f) == third);
    assert(at(8) == third && at(19) == third);      // now 10 yards are not less than half of 19
    assert(at(20.1f) == second);
}

/// The unit stands at 0 with a wall 6 yards wide 4 yards before it, its first enemy 8 yards away behind that, and the second to the side.
private World walled(float aside)
{
    auto arena = smallArena();
    arena.solids ~= MapSolidDef(0, SolidKind.box, Vec3(-26, 0, 0), Vec3(1, 6, 5));
    auto world = new World(new Rules(withoutLuck()), buildCollision(arena), elimination, 1);
    world.spawn(rogue, 80, 0, Body(Vec3(-30, 0, 0)));
    world.spawn(mage, 80, 1, Body(Vec3(-22, 0, 0)));
    world.spawn(mage, 80, 1, Body(Vec3(-30, aside, 0)));
    return world;
}

unittest // Whoever stays behind a wall is left for somebody nearer in the open. It looks after 18 steps and after 36: they are at 8 yards there, so for somebody at 7 and not for somebody at 9
{
    foreach (aside; [7, 9])
    {
        auto world = walled(20);
        auto mind = new Watcher(300);
        auto partner = Partner(true, mind);
        void steps(uint number, UnitId whom)
        {
            foreach (_; 0 .. number)
            {
                partner.think(world, first);
                assert(mind.enemy == whom);
                step(world, null);
            }
        }
        steps(1, second);
        world.unit(third).body_.position = Vec3(-30, aside, 0);
        steps(35, second);
        steps(60, aside == 7 ? third : second);
        if (aside == 9)
            continue;
        world.unit(second).body_.position = Vec3(-30, -4, 0);
        steps(60, third);                           // in the open again at 4 yards, more than half of 7
        world.unit(second).body_.position.y = -3;
        steps(1, second);
    }
}

unittest // Behind the wall for 35 steps, and at the side of it for one: nobody runs away from that. From one behind it to another there only at less than half of the way
{
    auto world = walled(20);
    auto mind = new Watcher(300);
    auto partner = Partner(true, mind);
    foreach (now; 0 .. 360)
    {
        world.unit(second).body_.position.y = now % 36 == 18 ? 7 : 0;
        partner.think(world, first);
        assert(mind.enemy == second);
        world.unit(third).body_.position = Vec3(-30, 7, 0);
        step(world, null);
    }
    world = walled(20);
    world.unit(third).body_.position = Vec3(-22, 1, 0);     // a little farther than 8 yards
    partner = Partner(true, new Watcher(300));
    foreach (now; 0 .. 120)
    {
        partner.think(world, first);
        assert(partner.goesFor == second);
        world.unit(third).body_.position = Vec3(-25, 0, 0); // 5
        step(world, null);
    }
}

unittest // Two step in and out in turn, 8 yards away behind the wall and 6 in the open, for half a second or two seconds each: it leaves the first one once in 20 s and does not come back
{
    foreach (each; [30, 120])
    {
        auto world = walled(20);
        auto mind = new Watcher(300);
        auto partner = Partner(true, mind);
        uint changes;
        UnitId was;
        foreach (now; 0 .. 1200)
        {
            const turn = now / each % 2;
            partner.think(world, first);
            changes += was && mind.enemy != was;
            was = mind.enemy;
            world.unit(second).body_.position = turn ? Vec3(-30, 6, 0) : Vec3(-22, 0, 0);
            world.unit(third).body_.position = turn ? Vec3(-22, 0, 0) : Vec3(-30, 6, 0);
            step(world, null);
        }
        assert(changes == 1);
    }
}

unittest // Nobody is kept who is dead
{
    auto world = between(10, 8);
    auto mind = new Watcher;
    auto partner = Partner(true, mind);
    partner.think(world, first);
    assert(mind.enemy == third);
    world.unit(third).alive = false;
    partner.think(world, first);
    assert(mind.enemy == second);
}

unittest // With a ward as its aim it goes past somebody at 2 yards for whoever is at 25. When that one hides or is dead it takes the nearest, and comes back
{
    auto world = duel(withoutLuck, mage, rogue, 25);
    world.spawn(mage, 80, 1, Body(Vec3(-2, 0, 0), 0));
    auto mind = new Watcher;
    auto partner = Partner(true, mind, Aim.ward, second);
    UnitId now()
    {
        partner.think(world, first);
        return mind.enemy;
    }
    assert(now == second);
    play(world, 100, use(second, "stealth"));       // (425 - 400) * 0.3 + 1.5: seen from 9 yards at most
    assert(now == third);
    play(world, 100, order(second, CancelAura(spell("stealth"))));
    assert(now == second);
    world.unit(second).alive = false;
    assert(now == third);
}

unittest // With a ward as its aim it waits while nobody could help that one: the helper stands 41 yards from it and 16 from the ward. At 15 it begins, and goes on when the helper runs
{
    auto world = duel(withoutLuck, mage, rogue, 25);
    world.spawn(mage, 80, 1, Body(Vec3(41, 0, 0), 0));
    auto mind = new Watcher;
    auto partner = Partner(true, mind, Aim.ward, second);
    partner.think(world, first);
    assert(!partner.goesFor && !mind.enemy);
    world.unit(third).alive = false;            // nobody is left who could come
    assert(Partner(true, mind, Aim.ward, second).think(world, first) is null && mind.enemy == second);
    world.unit(third).alive = true;
    world.unit(third).body_.position.x = 39.9f;
    partner.think(world, first);
    assert(partner.goesFor == second);
    world.unit(third).body_.position.x = 80;
    partner.think(world, first);
    assert(partner.goesFor == second);
    // And whoever is attacked does not wait
    auto other = Partner(true, new Watcher, Aim.ward, second);
    other.think(world, first);
    assert(!other.goesFor);
    enterCombat(world, third, first);
    other.think(world, first);
    assert(other.goesFor == second);
}

unittest // With the aim others it leaves the ward at 2 yards alone for whoever is at 25, until that one is dead
{
    auto world = duel(withoutLuck, rogue, mage, 25);
    world.spawn(mage, 80, 1, Body(Vec3(-2, 0, 0), 0));
    auto mind = new Watcher;
    auto partner = Partner(true, mind, Aim.others, third);
    UnitId now()
    {
        partner.think(world, first);
        return mind.enemy;
    }
    assert(now == second);
    world.unit(second).alive = false;
    assert(now == third);
    world.unit(second).alive = true;
    assert(now == second);
}

unittest // In turns: 12 s for each, 720 steps, also for whoever is farther away. Nobody who is dead gets a turn, and somebody alone has it always
{
    auto world = between(10, 30);
    auto mind = new Watcher;
    auto partner = Partner(true, mind, Aim.turns);
    UnitId now()
    {
        partner.think(world, first);
        assert(partner.goesFor == mind.enemy);
        return mind.enemy;
    }
    assert(now == second);
    play(world, 11_983);
    assert(now == second);
    play(world, 16);
    assert(now == third);
    play(world, 12_000);
    assert(now == second);
    world.unit(second).alive = false;
    assert(now == third);
    play(world, 12_000);
    assert(now == third);
}

unittest // Whoever it goes for leaves: the next one is its enemy, and its mind does not begin anew. In turns it is the next place, also when that has been used before
{
    foreach (aim; [Aim.nearest, Aim.turns])
    {
        auto world = between(10, 30);
        auto mind = new Watcher;
        auto partner = Partner(true, mind, aim);
        partner.think(world, first);
        assert(mind.enemy == second);
        world.leave(second);
        partner.think(world, first);
        assert(mind.enemy == third && !mind.resets);
        play(world, 30_000);                        // a place rests for so long
        const again = world.spawn(mage, 80, 1, Body(Vec3(10, 0, 0), 0));
        assert(again != second && again.place == second.place);
        const fourth = world.spawn(mage, 80, 1, Body(Vec3(12, 0, 0), 0));
        if (aim == Aim.nearest)
            continue;
        UnitId[] order;
        foreach (_; 0 .. 4)
        {
            partner.think(world, first);
            order ~= mind.enemy;
            play(world, 12_000);
        }
        assert(order == [fourth, again, third, fourth]);
    }
}

unittest // A turn does not end in the middle of a cast, and with nobody to be seen it keeps the one it had
{
    auto world = duel(withoutLuck, mage, rogue, 20);
    world.spawn(rogue, 80, 1, Body(Vec3(-25, 0, 0), 0));
    auto mind = new Watcher;
    auto partner = Partner(true, mind, Aim.turns);
    partner.think(world, first);
    assert(mind.enemy == second);
    play(world, 11_000);
    play(world, 1500, use(first, "frostbolt", second));             // 3 s, so it ends at 14
    assert(world.unit(first).isCasting);
    partner.think(world, first);
    assert(mind.enemy == second);
    play(world, 2000);
    assert(!world.unit(first).isCasting);
    partner.think(world, first);
    assert(mind.enemy == third);

    world = duel(withoutLuck, mage, rogue, 20);
    partner = Partner(true, mind, Aim.turns);
    partner.think(world, first);
    play(world, 100, use(second, "stealth"));
    mind.enemy = UnitId.init;
    partner.think(world, first);
    assert(mind.enemy == second);
}

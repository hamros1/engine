/// Whom a unit fights that the computer plays.
module engine.game.test.partners;

import engine.core.math : Vec3;
import engine.game.mapdata : buildCollision, MapSolidDef, SolidKind;
import engine.game.mind : Mind;
import engine.game.partner : Aim, Partner;
import engine.game.rules : Rules;
import engine.game.step : CancelAura, Command;
import engine.game.test.support;
import engine.game.unit : Body, place, UnitId;
import engine.game.world : World;

private enum third = UnitId(3);

/// Only remembers against whom it was asked to fight, and how often it had to begin anew.
private final class Watcher : Mind
{
    UnitId enemy;
    uint resets;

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

unittest // Whoever stands behind a wall counts as twice as far: at 8 yards there they are farther than somebody in the open at 15, and nearer than at 17
{
    auto arena = smallArena();
    arena.solids ~= MapSolidDef(0, SolidKind.box, Vec3(-26, 0, 0), Vec3(1, 6, 5));
    auto world = new World(new Rules(withoutLuck()), buildCollision(arena), elimination, 1);
    world.spawn(rogue, 80, 0, Body(Vec3(-30, 0, 0)));
    world.spawn(mage, 80, 1, Body(Vec3(-22, 0, 0)));
    world.spawn(mage, 80, 1, Body(Vec3(-30, 17, 0)));
    auto mind = new Watcher;
    auto partner = Partner(true, mind);
    UnitId now()
    {
        partner.think(world, first);
        return mind.enemy;
    }
    assert(now == second);
    world.unit(third).body_.position.y = 15;
    assert(now == third);                           // and it does not run around the wall for the one it had
    world.unit(second).body_.position = Vec3(-30, -8, 0);
    assert(now == third);                           // in the open again at 8 yards, more than half of 15
    world.unit(second).body_.position.y = -7;
    assert(now == second);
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

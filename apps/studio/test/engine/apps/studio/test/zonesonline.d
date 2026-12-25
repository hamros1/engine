/// The ground as two clients see it, with and without delay.
module engine.apps.studio.test.zonesonline;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.repeated : Bodies;
import engine.core.input : Key;
import engine.core.math : length, Vec3;
import engine.game.damage : apply, Hit;
import engine.game.defs : ClassId, Power, School, Schools, SpellId, Stat;
import engine.game.unit : powerUnit, UnitId;
import engine.game.world : World;
import engine.scene.frame : Frame;
import std.conv : text;
import std.math : abs;

private enum melee = ClassId(3), caster = ClassId(4);
private enum one = UnitId(1), two = UnitId(2);

private void press(Pair pair, size_t i, Key key)
{
    pair.key(i, key);
    pair.key(i, key, false);
}

/// A test may reach into the server's world to begin where it wants.
private World worldOf(Pair pair) => cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);

unittest // The edge is two yards away, 15 steps at 8.5 yards a second. Whoever sees 25 steps left gets out, with 8 they do not, whatever the delay.
{
    auto bodies = Bodies.load();
    foreach (delay; [false, true])
    foreach (left; [25, 8])
    {
        const context = text(delay, " ", left);
        auto pair = new Pair(delay, caster, melee, 10, "free", bodies.sides, 2, false, float.nan, -5);
        auto world = worldOf(pair);
        world.unit(one).powers[Power.strain].parts = 100 * powerUnit;
        pair.run(20);
        press(pair, 0, Key.tab);
        press(pair, 0, Key.digit8);
        bool walked, seen;
        foreach (i; 0 .. 260)
        {
            pair.run(1);
            foreach (seat, connection; pair.connections)
            {
                const zones = connection.view.world.zones;
                assert(zones.length <= 1, context);
                if (!zones.length)
                    continue;
                assert(zones[0].side == 0 && zones[0].owner == one && length(zones[0].at - world.unit(one).body_.position) < 0.01f, context);
                Frame frame;
                pair.windows[seat].show(frame, null, 16f / 9);
                assert(frame.effects.length > 35 * 4 * 6, context);     // 35 rows of four, two triangles each
                if (seat && !walked && (zones[0].ends - connection.view.world.now).count <= left)
                {
                    walked = true;
                    pair.key(1, Key.q);
                }
            }
            seen |= world.zones.length == 1;
        }
        assert(seen && walked && !world.zones.length && !world.unit(one).isCasting, context);
        const hurt = world.unit(two).health < world.unit(two).stat(Stat.maxHealth);
        assert(hurt == (left == 8), context);
        foreach (connection; pair.connections)
            assert(!connection.view.world.zones.length, context);
    }
}

unittest // Pieces are the same three for both, and who takes one is told to both. Somebody who comes back sees those that are left.
{
    auto bodies = Bodies.load();
    foreach (delay; [false, true])
    {
        auto pair = new Pair(delay, melee, caster, 20, "free", bodies.sides, 2, false, float.nan, -10);
        auto world = worldOf(pair);
        press(pair, 0, Key.digit6);
        pair.run(20);
        Hit hit = {source: two, target: one, amount: 58_000, schools: Schools(School.nature)};
        apply(world, hit);
        assert(world.zones.length == 3);
        pair.run(40);
        foreach (connection; pair.connections)
        {
            const zones = connection.view.world.zones;
            assert(zones.length == 3);
            foreach (i, ref zone; zones)
                assert(zone.id == world.zones[i].id && zone.at == world.zones[i].at && zone.owner == one);
        }
        world.unit(two).body_.position = world.zones[1].at;
        pair.run(20);
        assert(world.zones.length == 2);
        foreach (connection; pair.connections)
            assert(connection.view.world.zones.length == 2);
    }
}

unittest // Whoever cannot be seen is not named as the owner of what lies on the ground.
{
    import engine.game.launch : trigger;
    import engine.game.space : canSee;

    auto bodies = Bodies.load();
    auto pair = new Pair(false, melee, caster, 20, "free", bodies.sides, 2, false, float.nan, -10);
    auto world = worldOf(pair);
    press(pair, 0, Key.digit6);
    pair.run(20);
    trigger(world, world.unit(one), SpellId(22), one);
    pair.run(2);
    assert(!canSee(world, world.unit(two), world.unit(one)));
    foreach (ref aura; world.unit(one).auras)
        if (aura.spell == SpellId(62))
        {
            import engine.game.zones : dropPieces;
            dropPieces(world, world.unit(one), aura.spell);
            break;
        }
    assert(world.zones.length == 3);
    pair.run(20);
    assert(!canSee(world, world.unit(two), world.unit(one)));
    foreach (i, connection; pair.connections)
    {
        const zones = connection.view.world.zones;
        assert(zones.length == 3);
        foreach (ref zone; zones)
            assert(zone.owner == (i ? UnitId.init : one), text(i, " ", zone.owner));
        foreach (ref message; connection.client.world.zones)
            assert((message.owner == 0) == (i == 1));       // the client itself would have hidden the mistake
    }
}

unittest // Frost Nova shows somebody who was hidden: the number flies over them and not over the middle of the map.
{
    auto pair = new Pair(false);
    auto fight = pair.windows[1];
    auto view = pair.connections[1].view;
    pair.key(0, Key.minus);
    pair.run(5);
    pair.key(0, Key.w);
    pair.run(280);                                          // at 70% of 7 yd/s: 9 yards are left
    pair.key(0, Key.w, false);
    pair.run(5);
    assert(view.world.units.length == 1);
    pair.key(1, Key.digit3);
    foreach (_; 0 .. 10)
    {
        pair.run(1);
        if (fight.display.numberPlaces.length)
            break;
    }
    const places = fight.display.numberPlaces;
    assert(places.length == 1 && view.world.units.length == 2);
    const feet = view.world.units[0].body_.position;
    assert(abs(feet.x) > 5 && length(places[0] - feet - Vec3(0, 0, 1.9 + 0.4)) < 0.2);
}

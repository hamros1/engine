/// Two windows while one of them vanishes and is found again. Nothing on the other's screen begins anew.
module engine.apps.studio.test.vanishing;

import engine.apps.studio.test.online : Pair;
import engine.core.input : Key;
import engine.core.math : length, Vec3;
import engine.game.events : AuraApplied;
import std.math : abs;
import std.sumtype : match;

private enum float oneStep = 1000.0f / 60;

unittest // The other one vanishes, and the mage becomes unit 1. The cast, the cooldowns and the auras go on as if nothing had happened.
{
    auto pair = new Pair(false);
    auto fight = pair.windows[1];
    auto view = pair.connections[1].view;
    pair.key(1, Key.tab);
    pair.key(1, Key.digit7);                                // Icy Veins, 180 s, without the global cooldown
    pair.run(3);
    pair.key(1, Key.digit1);
    pair.run(20);
    pair.key(0, Key.minus);
    auto before = fight.motionOf(fight.self);
    const total = fight.screen.slots[6].cooldownTotal, number = fight.self;
    assert(before[0] > 250 && total > 170 && number.value == 2);
    foreach (_; 0 .. 10)
    {
        pair.run(1);
        const now = fight.motionOf(fight.self);
        assert(abs(now[0] - before[0] - oneStep) < 0.01 && abs(now[1] - before[1] - oneStep) < 0.01);
        before = now;
        foreach (ref event; view.world.events)
            event.match!((const AuraApplied _) { assert(false, "an old aura begins again"); }, (const _) {});
    }
    assert(view.world.units.length == 1 && fight.self.value == 1 && !fight.screen.hasTarget);
    assert(fight.screen.player.cast_.active && fight.screen.slots[6].cooldownTotal == total);
}

unittest // Running legs do not stumble either, when somebody vanishes and is found again.
{
    auto pair = new Pair(false);
    auto fight = pair.windows[1];
    pair.key(1, Key.w);
    pair.run(12);
    auto before = fight.motionOf(fight.self)[1];
    pair.run(1);
    const each = fight.motionOf(fight.self)[1] - before;      // how fast the clip runs is the table's affair
    before += each;
    assert(each > 0);
    uint seen;
    foreach (i; 0 .. 270)                                   // 31.5 yards, right up to whoever hides
    {
        if (i == 5)
            pair.key(0, Key.minus);
        pair.run(1);
        const now = fight.motionOf(fight.self)[1];
        assert(abs((now - before + 1000) % 1000 - each) < 0.01);  // the clip is a second long and begins again
        before = now;
        seen |= 1 << pair.connections[1].view.world.units.length;
    }
    assert(seen & 1 << 1 && pair.connections[1].view.world.units.length == 2);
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

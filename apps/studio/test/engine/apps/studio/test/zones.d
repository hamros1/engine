/// Open Core's line and the pieces of a broken Harden, on the real rows. Yards and steps are worked out by hand.
module engine.apps.studio.test.zones;

import engine.apps.studio.test.rows : even;
import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.practice : drill;
import engine.assets.content : Content;
import engine.core.math : length, Vec3;
import engine.core.time : Ticks;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events : Damaged;
import engine.game.rules : Rules, RulesException;
import engine.game.step : Move, step, StopAttack;
import engine.game.unit;
import engine.game.world : World;
import engine.game.zones : inside, Zone;
import std.exception : assertThrown;
import std.conv : text;
import std.math : abs, PI;
import std.sumtype : match;

private enum melee = ClassId(3), caster = ClassId(4);
private enum one = UnitId(1), two = UnitId(2);
private enum core = SpellId(72);

/// Ten yards apart in the open, and the cast begins in the first step. It lasts 194 steps and lands in step 195.
private World charging()
{
    auto w = duel(caster, 1, melee);
    w.unit(one).body_.position = Vec3(-10, 0, 0);
    w.unit(two).body_.position = Vec3(0, 0, 0);
    w.unit(one).powers[Power.strain].parts = 100 * powerUnit;
    play(w, 1, use(one, 72));
    return w;
}

unittest // The line appears 60 steps before the end, points at where the target stands then, and goes with the cast.
{
    auto w = charging();
    play(w, 126);
    assert(!w.zones.length);
    w.unit(two).body_.position = Vec3(0, 4, 0);
    play(w, 1);
    assert(w.zones.length == 1 && w.unit(one).cast_.ends - w.now == Ticks(60));
    const zone = w.zones[0];
    assert(zone.owner == one && zone.side == 0 && zone.at == Vec3(-10, 0, 0) && abs(zone.facing - 0.380506f) < 0.0001f);
    w.unit(two).body_.position = Vec3(0, -4, 0);
    play(w, 59);
    assert(w.zones.length == 1 && w.zones[0].facing == zone.facing);
    assert(!play(w, 1).length && !w.zones.length && !w.unit(one).isCasting);
    assert(w.unit(one).powers[Power.strain].whole == 0);      // it went off, into the air
}

unittest // Two yards to each side are inside, and so is the whole length. The line stands at the feet and not at the edge of the body.
{
    const rules = new Rules(even(Content.named("../..", "free").load!Tables));
    const def = rules.zonesOf(core)[0];
    const Zone east = {at: Vec3(1, 1, 0)};
    assert(inside(def, east, Vec3(1, 1, 0)) && inside(def, east, Vec3(20, 3, 0)) && inside(def, east, Vec3(36, -1, 0)));
    assert(!inside(def, east, Vec3(20, 3.01f, 0)) && !inside(def, east, Vec3(20, -1.01f, 0)));
    assert(!inside(def, east, Vec3(0.99f, 1, 0)) && !inside(def, east, Vec3(36.01f, 1, 0)));
    Zone north = {at: Vec3(1, 1, 0), facing: PI / 2};
    assert(inside(def, north, Vec3(1, 30, 0)) && inside(def, north, Vec3(2.99f, 5, 0)) && !inside(def, north, Vec3(3.01f, 5, 0)));
    const piece = rules.zonesOf(SpellId(62))[0];
    assert(inside(piece, east, Vec3(2.2f, 1, 1.9f)) && !inside(piece, east, Vec3(2.21f, 1, 0)) && !inside(piece, east, Vec3(1, 1, 3.1f)));
}

unittest // Whoever stands in the line is hit, also somebody who was not the target. One step aside, or behind a pillar, is safe.
{
    foreach (mode; ["stays", "aside", "both", "pillar"])
    {
        auto w = charging();
        const now = w.now;
        w.now = typeof(w.now).init;
        const third = w.spawn(melee, 80, 1, Body(Vec3(mode == "both" ? 5 : -10, mode == "both" ? 1 : 15, 0), 0));
        w.now = now;
        play(w, 127);
        assert(w.zones.length == 1);
        if (mode == "aside")
            w.unit(two).body_.position.y = 2.1f;
        if (mode == "pillar")
        {
            w.unit(one).body_.position = Vec3(-12, 6, 0);
            w.zones[0].at = Vec3(-12, 6, 0);
            w.unit(two).body_.position = Vec3(0, 6, 0);
        }
        play(w, 59);
        const hits = play(w, 1);
        assert(hits.length == (mode == "stays" ? 1 : mode == "both" ? 2 : 0), mode);
        assert(w.unit(two).body_.travel.forced == (hits.length > 0) && w.unit(third).body_.travel.forced == (mode == "both"), mode);
    }
}

unittest // Lash ends the line too, and eats the Strain. Damage delays the cast, and the line stays until it goes off. A dead target does not save the one behind.
{
    auto w = charging();
    play(w, 133);
    assert(w.zones.length == 1);
    w.unit(two).body_.position = Vec3(-8, 0, 0);
    play(w, 1, use(two, 57), order(two, StopAttack()));
    assert(!w.unit(one).isCasting && !w.zones.length && w.unit(one).powers[Power.strain].whole < 2);

    w = charging();
    play(w, 133);
    const ends = w.zones[0].ends;
    Hit hit = {source: two, target: one, amount: 100, schools: Schools(School.nature)};
    apply(w, hit);
    play(w, 1);
    assert(w.unit(one).cast_.delays == 1 && w.zones[0].ends > ends);
    const left = cast(uint)(w.unit(one).cast_.ends - w.now).count;
    assert(!play(w, left - 1).length && w.zones.length == 1);
    assert(play(w, 1).length == 1 && !w.zones.length);
}

/// A shield of four growths, used up by one hit. Nobody is near.
private World broken(Vec3 at = Vec3(-12, 0, 0))
{
    auto w = duel(melee, 1, caster);
    w.unit(one).body_ = Body(at, 0);
    w.unit(two).body_.position = Vec3(12, 0, 0);
    play(w, 1, use(one, 62));
    assert(w.unit(one).powers[Power.growths].whole == 0);
    Hit hit = {source: two, target: one, amount: 58_000, schools: Schools(School.nature)};
    apply(w, hit);
    return w;
}

unittest // Three pieces, 3.5 yards away, in front and behind to both sides. They lie for eight seconds. A shield that runs out leaves none.
{
    auto w = broken;
    assert(w.zones.length == 3 && w.unit(one).health == cast(int) w.unit(one).stat(Stat.maxHealth));
    foreach (i, y; [0, 3.5f * 0.8660254f, -3.5f * 0.8660254f])
        assert(length(w.zones[i].at - Vec3(i ? -13.75f : -8.5f, y, 0)) < 0.001f);
    play(w, 479);
    assert(w.zones.length == 3);
    play(w, 1);
    assert(!w.zones.length);

    auto whole = duel(melee, 1, caster);
    play(whole, 1, use(one, 62));
    play(whole, 310);
    assert(!whole.zones.length && whole.unit(one).auras.length == 1);
}

unittest // The owner gets a growth from each, after half a second. An enemy treads on it for nothing, and a friend cannot take it.
{
    auto w = broken;
    w.unit(one).body_.position = w.zones[0].at;
    play(w, 29);
    assert(w.zones.length == 3);
    const parts = w.unit(one).powers[Power.growths].parts;
    play(w, 1);
    // One whole point, and what comes back by itself in a step: a point in four seconds.
    assert(w.zones.length == 2 && abs(w.unit(one).powers[Power.growths].parts - parts - powerUnit - powerUnit / 240) < 2);
    const theirs = w.unit(two).powers[Power.growths].whole;
    w.unit(two).body_.position = w.zones[0].at;
    play(w, 1);
    assert(w.zones.length == 1 && w.unit(two).powers[Power.growths].whole == theirs);
    w.unit(two).side = 0;
    w.unit(two).body_.position = w.zones[0].at;
    play(w, 60);
    assert(w.zones.length == 1);
}

unittest // They fall to the ground under a jump, and on this side of a wall.
{
    auto w = broken(Vec3(-20.5f, 0, 1.5f));
    foreach (zone; w.zones)
        assert(abs(zone.at.z) < 0.01f && zone.at.x >= -22 + 1f / 3 - 0.001f);
    assert(abs(w.zones[0].at.x + 17) < 0.001f);
}

unittest // Rows that contradict each other
{
    foreach (mode; ["nothing inside", "lead", "two shapes", "circle in a cast", "nobody", "at an enemy", "no zone"])
    {
        auto tables = Content.named("../..", "free").load!Tables;
        foreach (ref row; tables.zones)
        {
            const line = row.shape == ZoneShape.line;
            if (mode == "lead" && line) row.leadMs = 4001;
            if (mode == "two shapes" && line) row.radius = 1;
            if (mode == "circle in a cast" && line)
            {
                row.shape = ZoneShape.circle;
                row.length = row.width = 0;
                row.radius = 1;
            }
            if (mode == "nobody" && !line) row.ownerSpell = SpellId.init;
            if (mode == "at an enemy" && !line) row.ownerSpell = SpellId(73);
        }
        foreach (ref row; tables.effects)
            if (mode == "nothing inside" && row.spell == core) row.targets.shape = Shape.target;
        if (mode == "no zone")
            tables.zones = tables.zones[1 .. $];
        assertThrown!RulesException(new Rules(tables), mode);
    }
}

unittest // It walks out of Open Core's line, one reaction after it lies still. Two and a half yards take 18 steps, and it has 60.
{
    auto w = duel(caster, 1, melee);
    w.unit(one).powers[Power.strain].parts = 100 * powerUnit;
    w.unit(two).body_.position = w.unit(one).body_.position + Vec3(12, 0, 0);
    auto partner = drill(w, 3);
    step(w, [use(one, 72)]);
    assert(w.unit(one).cast_.spell == SpellId(72));
    while (!w.zones.length)
        step(w, null);
    foreach (i; 0 .. 70)
    {
        const before = w.unit(two).body_.position;
        foreach (ref event; step(w, partner.think(w, two, one)))
            event.match!((const Damaged hit) { assert(hit.target != two, text(hit)); }, (const _) {});
        assert(i >= 17 || w.unit(two).body_.position.y == before.y);
    }
    assert(!w.zones.length);
}

unittest // Open Core reaches as far as its line: 34.9 yards from middle to middle, and not 36.
{
    foreach (yards, reaches; [34.9f: true, 36f: false])
    {
        auto w = duel(ClassId(4), 1, ClassId(3));
        w.unit(UnitId(1)).body_.position = Vec3(-18, -3, 0);
        w.unit(UnitId(2)).body_.position = Vec3(-18 + yards, -3, 0);
        w.unit(UnitId(1)).powers[Power.strain].parts = 100 * powerUnit;
        const hits = play(w, 60 * 5, use(UnitId(1), 72));
        assert((hits.length > 0) == reaches);
        assert(w.unit(UnitId(1)).powers[Power.strain].whole >= 100 || reaches);
    }
}

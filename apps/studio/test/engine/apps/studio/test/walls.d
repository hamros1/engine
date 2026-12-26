/// A wall that stops a throw, and the grab of Overgrowth. The numbers are worked out by hand.
module engine.apps.studio.test.walls;

import engine.apps.studio.test.rows : even, ran;
import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.assets.content : Content;
import engine.core.math : length, Vec3;
import engine.core.time : Ticks;
import engine.game.auras : hasAura, removeAuras;
import engine.game.defs;
import engine.game.events : AuraEnd, Damaged;
import engine.game.launch : trigger;
import engine.game.mapdata : buildCollision, MapSolidDef, MapTables, MapWaterDef, SolidKind;
import engine.game.rules : Rules, RulesException;
import engine.game.step : Move, StopAttack;
import engine.game.unit;
import engine.game.world : World;
import std.conv : text;
import std.exception : assertThrown;
import std.math : abs, atan2;

private enum melee = ClassId(3), caster = ClassId(4);
private enum one = UnitId(1), two = UnitId(2);
private enum impale = SpellId(55), pin = SpellId(61), wall = SpellId(73);

/// The melee's instant Impale from three yards away, in this direction. Only the wall's hits come back.
private Damaged[] throwAt(World w, Vec3 victim, Vec3 way, uint steps)
{
    w.unit(two).body_.position = victim;
    w.unit(one).body_.position = victim - way * 3;
    w.unit(one).body_.facing = atan2(way.y, way.x);
    foreach (_; 0 .. 3)
        trigger(w, w.unit(one), SpellId(228), one);
    Damaged[] walls;
    foreach (hit; play(w, steps, use(one, 55), order(one, StopAttack())))
        if (hit.spell == wall)
            walls ~= hit;
    return walls;
}

/// The court with a block of 3 yards, a step of 0.8 and a deep pool standing on its floor.
private World furnished()
{
    const content = Content.named("../..", "free");
    auto map = content.at.load!MapTables;
    map.solids ~= MapSolidDef(100, SolidKind.box, Vec3(14, 0, 0), Vec3(6, 6, 3));
    map.solids ~= MapSolidDef(101, SolidKind.box, Vec3(0, 12, 0), Vec3(8, 4, 0.8f));
    map.waters ~= MapWaterDef(1, Vec3(-16, -3, 0), Vec3(-12, 3, 3));
    const rules = new Rules(even(content.load!Tables));
    auto w = new World(rules, buildCollision(map), rules.tables.matchModes[0].id, 1);
    w.spawn(melee, 80, 0, Body.init);
    w.spawn(caster, 80, 1, Body.init);
    return w;
}

private bool stunned(World w)
{
    return hasAura(w, w.unit(two), AuraKind.stun);
}

unittest // The pillar and an edge too high to step on are walls. Open ground, a low step, the water and the end of the way are none.
{
    static struct Place { string name; Vec3 at, way; bool hits; }
    foreach (place; [Place("pillar", Vec3(-10, 6, 0), Vec3(1, 0, 0), true), Place("open", Vec3(-2, -12, 0), Vec3(1, 0, 0), false),
        Place("block", Vec3(9, 0, 0), Vec3(1, 0, 0), true), Place("ledge", Vec3(15.5f, 0, 3), Vec3(1, 0, 0), false),
        Place("step", Vec3(0, 8, 0), Vec3(0, 1, 0), false), Place("water", Vec3(-18, 0, 0), Vec3(1, 0, 0), false),
        Place("too far", Vec3(-13.5f, 6, 0), Vec3(1, 0, 0), false)])
    {
        auto w = furnished();
        const walls = throwAt(w, place.at, place.way, 12);
        assert(walls.length == place.hits, place.name);
        assert(stunned(w) == place.hits, place.name);
        if (place.hits)
            assert(walls[0].source == one && walls[0].amount == 9984, place.name);  // 9,600 x 1.04
        else
            assert(length(w.unit(two).body_.position - place.at) > 0.5f, text(place.name, w.unit(two).body_.position));
    }
}

unittest // One second, in the same group as Pin: the next stun lasts half as long. The other way round the wall holds for half a second.
{
    foreach (pinFirst; [false, true])
    {
        auto w = duel(melee);
        if (pinFirst)
        {
            trigger(w, w.unit(one), pin, two);
            removeAuras(w, w.unit(two), AuraEnd.removed, (const ref aura) => aura.spell == pin);
        }
        const walls = throwAt(w, Vec3(-10, 6, 0), Vec3(1, 0, 0), 12);
        assert(walls.length == 1 && w.unit(two).auras[$ - 1].length == Ticks(pinFirst ? 29 : 58));
        if (pinFirst)
            continue;
        play(w, 58);
        assert(!stunned(w));
        trigger(w, w.unit(one), pin, two);
        assert(w.unit(two).auras[$ - 1].length == Ticks(72), text(w.unit(two).auras[$ - 1].length));     // half of 150, with a Control of 6
    }
}

unittest // A stun on the way ends the throw, and then the wall next to it does nothing. A thrower who died does nothing either.
{
    foreach (dies; [false, true])
    {
        auto w = duel(melee);
        // Four steps of half a yard, and a hand's breadth from the wall
        assert(!throwAt(w, Vec3(22 - 1f / 3 - 2.02f, 0, 0), Vec3(1, 0, 0), 5).length && w.unit(two).body_.travel.forced);
        if (dies)
        {
            w.unit(one).alive = false;
            w.unit(one).health = 0;
        }
        else
            trigger(w, w.unit(one), pin, two);
        assert(!play(w, 20).length && (w.ended || !w.unit(two).thrown.onWall));
    }
}

unittest // Open Core does the same.
{
    auto w = duel(caster, 1, melee);
    w.unit(two).body_.position = Vec3(-10, 6, 0);
    w.unit(one).body_.position = Vec3(-18, 6, 0);
    w.unit(one).powers[Power.strain].parts = 100 * powerUnit;
    play(w, 189, use(one, 72));
    assert(w.unit(two).body_.travel.forced);
    const hits = play(w, 8);
    assert(hits.length == 1 && hits[0].spell == wall && stunned(w));
}

private World grown(float x, float y = 10)
{
    auto w = duel(melee);
    w.unit(one).body_.position = Vec3(-20, y, 0);
    w.unit(two).body_.position = Vec3(-20 + x, y, 0);
    w.unit(one).powers[Power.strain].parts = 100 * powerUnit;
    play(w, 1, use(one, 71));
    return w;
}

private float gap(World w)
{
    return length(w.unit(one).body_.position - w.unit(two).body_.position);
}

unittest // From 8 to 20 yards, once, as far as an arm. 30 yards a second, so 10 yards less 1.5 take 17 steps.
{
    foreach (start; [7.9f, 10f, 20.1f])
    {
        auto w = grown(start);
        play(w, 30);
        assert(abs(gap(w) - (start == 10 ? 1.5f : start)) < 0.0001f);
        if (start != 10)
            continue;
        w.unit(two).body_.position.x = -10;
        play(w, 60);
        assert(gap(w) == 10);
        // The next one is new. Whoever was pulled is protected for a while: firm.d
        removeAuras(w, w.unit(one), AuraEnd.removed, (const ref aura) => aura.spell == SpellId(71));
        removeAuras(w, w.unit(two), AuraEnd.removed, (const ref aura) => aura.spell == w.rules.combat.movedSpell);
        w.unit(one).powers[Power.strain].parts = 100 * powerUnit;
        w.unit(one).cooldowns = null;       // 60 s
        play(w, 60);
        assert(gap(w) == 10);
        play(w, 40, use(one, 71));
        assert(abs(gap(w) - 1.5f) < 0.0001f);
    }
}

unittest // Whoever runs is caught at the first look beyond 8 yards, one in 6 steps. A pillar between them saves, and a root only waits.
{
    auto w = grown(7);
    play(w, 9, order(two, Move(Vec3(1, 0, 0), 0)));     // 8.5 yards a second, and 2% more or less with each point of Speed
    assert(!w.unit(two).body_.travel.forced && abs(gap(w) - 7 - ran(w, 9, two)) < 0.001f);
    play(w, 6);
    assert(w.unit(two).body_.travel.forced);

    auto hidden = duel(melee);
    hidden.unit(one).body_.position = Vec3(-12, 6, 0);
    hidden.unit(two).body_.position = Vec3(0, 6, 0);
    hidden.unit(one).powers[Power.strain].parts = 100 * powerUnit;
    play(hidden, 60, use(one, 71));
    assert(hasAura(hidden, hidden.unit(one), AuraKind.periodicTrigger));
    assert(gap(hidden) == 12);

    auto bound = grown(7);
    trigger(bound, bound.unit(one), SpellId(78), two);
    bound.unit(two).body_.position.x = -8;
    play(bound, 60);
    assert(gap(bound) == 12);
    removeAuras(bound, bound.unit(two), AuraEnd.removed, (const ref aura) => aura.spell == SpellId(78));
    play(bound, 40);
    assert(abs(gap(bound) - 1.5f) < 0.0001f);
}

unittest // Each of two, and the grab breaks a cast but harms nobody.
{
    auto w = grown(12);
    const third = spawnLate(w, Vec3(-20, -2, 0));
    const health = w.unit(two).health;
    play(w, 40);
    assert(abs(gap(w) - 1.5f) < 0.0001f && w.unit(two).health == health);
    assert(length(w.unit(third).body_.position - w.unit(one).body_.position) < 1.6f);
}

/// The world only takes units before the first step.
private UnitId spawnLate(World w, Vec3 at)
{
    const now = w.now;
    w.now = typeof(w.now).init;
    const id = w.spawn(caster, 80, 1, Body(at, 0));
    w.now = now;
    return id;
}

unittest // Rows that contradict each other
{
    foreach (mode; ["chain", "period", "each", "outside", "nobody"])
    {
        auto tables = Content.named("../..", "free").load!Tables;
        foreach (ref row; tables.effects)
        {
            if (mode == "chain" && row.spell == impale) row.triggerSpell = SpellId(72);
            if (row.aura == AuraKind.periodicTrigger)
            {
                if (mode == "period") row.periodMs = 0;
                if (mode == "nobody") row.triggerSpell = SpellId.init;
            }
            if (mode == "each" && row.spell == impale) row.onceEach = true;
            if (row.kind == EffectKind.pull)
            {
                if (mode == "outside") row.targets.innerRadius = 25;
            }
        }
        assertThrown!RulesException(new Rules(tables), mode);
    }
}

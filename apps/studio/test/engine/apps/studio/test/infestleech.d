/// Infest heals whoever hits the infested one for 40% of what the hit costs them, and two of them on one enemy still pay 40%.
module engine.apps.studio.test.infestleech;

import engine.apps.studio.test.livingweapon : order;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.rows : even;
import engine.assets.content : Content;
import engine.core.input : Key;
import engine.core.math : Vec3;
import engine.game.auras : applyAura;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.rules : Rules;
import engine.game.step : step;
import engine.game.unit : AuraEffect, Body, Unit, UnitId;
import engine.game.world : World;
import engine.scene.frame : Frame;
import std.algorithm : all, canFind, count, filter, map, max;
import std.array : array;
import std.conv : text;
import std.math : PI;
import std.sumtype : match;

private enum caster = ClassId(4), melee = ClassId(3), healer = ClassId(11), support = ClassId(12);
private enum one = UnitId(1), two = UnitId(2), friend = UnitId(3), enemy = UnitId(4);
private enum infest = SpellId(58), tithe = SpellId(160), dampened = SpellId(130), harden = SpellId(62), pulse = SpellId(163);

/// Two of a class that marks, a friend, and somebody ten yards away.
private World team(ClassId first, ClassId second)
{
    const content = Content.named("../..", "free");
    const rules = new Rules(even(content.load!Tables));
    auto w = new World(rules, buildCollision(content.at.load!MapTables), rules.tables.matchModes[0].id, 3);
    foreach (i, class_; [first, second, melee])
        w.spawn(class_, 80, 0, Body(Vec3(-5, -6 + 3f * i, 0), 0));
    w.spawn(melee, 80, 1, Body(Vec3(5, -3, 0), PI));
    foreach (ref unit; w.units)
        unit.health = unit.id == enemy ? 200_000 : 10_000;
    return w;
}

/// A blow of so much that no armour stops.
private Healed[] blow(World w, UnitId by, UnitId whom, int amount, bool periodic = false)
{
    w.events.length = 0;
    const before = w.unit(whom).health;
    Hit hit = {source: by, target: whom, schools: Schools(School.arcane), defense: Defense.magic, outcome: Outcome.hit, periodic: periodic, amount: amount, measured: true};
    apply(w, hit);
    Healed[] all;
    foreach (ref event; w.events)
        event.match!((const Healed help) { all ~= help; }, (const _) {});
    return all;
}

private bool is_(const Healed[] got, UnitId source, UnitId target, SpellId spell, int amount)
{
    return got.length == 1 && got[0] == Healed(source, target, spell, amount, 0, Outcome.hit, false);
}

unittest // 10,000 lost give 4,000, to a friend as to the caster. A tick gives nothing, nor does a blow at somebody else, nor one by the other side
{
    auto w = team(caster, caster);
    assert(!blow(w, friend, enemy, 10_000).length);
    trigger(w, w.unit(one), infest, enemy);
    const taken = w.unit(enemy).health;
    auto got = blow(w, friend, enemy, 10_000);
    assert(taken - w.unit(enemy).health == 10_000 && got.is_(one, friend, infest, 4000) && w.unit(friend).health == 14_000, text(got));
    assert(blow(w, one, enemy, 10_000).is_(one, one, infest, 4000));
    assert(!blow(w, friend, enemy, 10_000, true).length);
    assert(!blow(w, enemy, friend, 1000).length);
    // The infested one's own friend who strikes them, which nobody can do today, would get nothing from it.
    w.unit(two).side = w.unit(enemy).side;
    assert(!blow(w, two, enemy, 10_000).length);
}

unittest // What a shield takes pays nothing: 10,000 at a shield of 6,000 cost 4,000 and give 1,600. 5,000 wholly taken give nothing
{
    auto w = team(caster, caster);
    trigger(w, w.unit(one), infest, enemy);
    void shield(int amount)
    {
        const spell = w.rules.spell(harden);
        AuraEffect[] effects;
        foreach (ref row; w.rules.effectsOf(harden))
            if (row.aura == AuraKind.absorb)
                effects ~= AuraEffect(row.id, amount);
        assert(effects.length == 1);
        applyAura(w, enemy, w.unit(enemy), spell, effects, 0);
    }
    shield(6000);
    assert(blow(w, friend, enemy, 10_000).is_(one, friend, infest, 1600));
    shield(6000);
    assert(!blow(w, friend, enemy, 5000).length);
}

unittest // The blow that kills pays for the 400 health that were left: 160. At full health all of it is too much
{
    auto w = team(caster, caster);
    trigger(w, w.unit(one), infest, enemy);
    w.unit(friend).health = cast(int) w.unit(friend).stat(Stat.maxHealth);
    const got = blow(w, friend, enemy, 10_000);
    assert(got.length == 1 && got[0].amount == 0 && got[0].tooMuch == 4000);
    w.unit(friend).health = 10_000;
    w.unit(enemy).health = 400;
    assert(blow(w, friend, enemy, 10_000).is_(one, friend, infest, 160) && !w.unit(enemy).alive);
}

unittest // Whatever makes healing less counts: Dampening of 4% leaves 3,840 of 4,000
{
    auto w = team(caster, caster);
    trigger(w, w.unit(one), infest, enemy);
    foreach (ref row; w.rules.tables.effects)
        if (row.aura == AuraKind.modHealingTakenPercent && row.min == -4)
            applyAura(w, friend, w.unit(friend), w.rules.spell(row.spell), [AuraEffect(row.id, -4)], 0);
    assert(blow(w, friend, enemy, 10_000).is_(one, friend, infest, 3840));
}

unittest // Two casters, two Infests: both hurt, 6 times 14,500 before armour, and one pays, the older. When it is gone the other does. Two Tithes pay both, as they did
{
    auto w = team(caster, caster);
    trigger(w, w.unit(one), infest, enemy);
    trigger(w, w.unit(two), infest, enemy);
    assert(w.unit(enemy).auras.count!(aura => aura.spell == infest) == 2);
    assert(blow(w, friend, enemy, 10_000).is_(one, friend, infest, 4000));
    assert(blow(w, two, enemy, 10_000).is_(one, two, infest, 4000));
    UnitId[] hurt;
    w.unit(enemy).health = 300_000;
    foreach (_; 0 .. 181)
    {
        step(w, null);
        foreach (ref event; w.events)
            event.match!((const Damaged tick) { if (tick.periodic && tick.spell == infest) hurt ~= tick.source; }, (const _) {});
    }
    assert(hurt.canFind(one) && hurt.canFind(two), text(hurt));
    w.unit(enemy).auras = w.unit(enemy).auras.filter!(aura => aura.caster != one).array;
    assert(blow(w, friend, enemy, 10_000).is_(two, friend, infest, 4000));

    w = team(healer, healer);
    trigger(w, w.unit(one), tithe, enemy);
    trigger(w, w.unit(two), tithe, enemy);
    assert(blow(w, friend, enemy, 10_000).map!(help => help.amount).array == [2500, 2500]);
}

unittest // An Infest and a Tithe are two spells, and both pay: 4,000 and 2,500
{
    auto w = team(caster, healer);
    trigger(w, w.unit(one), infest, enemy);
    trigger(w, w.unit(two), tithe, enemy);
    assert(blow(w, friend, enemy, 10_000).map!(help => help.amount).array == [4000, 2500]);
}

unittest // In both windows three strings of shards fly from the infested one to whoever has hit them, once for each hit. The healed one does not flinch as if Infest had struck them
{
    foreach (delay; [false, true])
    {
        auto pair = new Pair(delay, caster, melee, 10, "free", battleSeed: 3);
        pair.run(delay ? 30 : 4);
        auto server = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
        const me = UnitId(pair.connections[0].client.world.area.you), him = UnitId(pair.connections[1].client.world.area.you);
        server.unit(me).health = 10_000;
        trigger(server, server.unit(me), infest, him);
        pair.run(60);
        void tap(Key key)
        {
            pair.key(0, key);
            pair.key(0, key, false);
        }
        tap(Key.tab);
        pair.run(20);
        tap(Key.digit1);        // Shard, 16,640 by its rows and a spread of a few percent
        size_t[2] flown;
        bool healed, struck;
        foreach (_; 0 .. 60)
        {
            foreach (window; pair.windows)
            {
                Frame frame;                    // where the bodies are drawn comes with the picture
                window.show(frame, null, 16 / 9.0f);
            }
            pair.run(1);
            foreach (who; 0 .. 2)
            {
                const view = pair.connections[who].view;
                const enemyOfOwn = UnitId(3 - view.own.value), caster = who ? enemyOfOwn : view.own, infested = who ? view.own : enemyOfOwn;
                const now = pair.windows[who].visuals.missiles.filter!(m => m.spell == infest).array;
                flown[who] = max(flown[who], now.length);
                assert(now.all!(m => m.source == infested && m.target == caster), text(who, now));
            }
            foreach (ref event; pair.connections[0].view.world.events)
                event.match!(
                    (const Healed help) { healed |= help.spell == infest && help.amount > 6000 && help.amount < 7300; },
                    (const SpellLanded landed) { struck |= landed.spell == infest; },
                    (const _) {});
        }
        assert(flown == [3, 3] && healed && !struck, text(delay, flown, healed, struck));
        assert(!pair.windows[0].visuals.missiles.length && server.unit(me).health >= 16_000);
    }
}

unittest // Pulse hurts an enemy and heals friends by a row of its own, so it lands on both, once each and in both windows
{
    foreach (delay; [false, true])
    {
        auto pair = new Pair(delay, support, melee, 10, "free", battleSeed: 3);
        pair.run(delay ? 30 : 4);
        auto server = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
        server.unit(UnitId(pair.connections[0].client.world.area.you)).health = 10_000;
        foreach (key; [Key.tab, Key.digit1])
        {
            pair.key(0, key);
            pair.key(0, key, false);
            pair.run(key == Key.tab ? 20 : 0);
        }
        size_t[2][2] landings;          // by window: on the caster and on the enemy
        foreach (_; 0 .. 90)
        {
            pair.run(1);
            foreach (who; 0 .. 2)
            {
                const view = pair.connections[who].view;
                foreach (ref event; view.world.events)
                    event.match!((const SpellLanded landed) {
                        if (landed.spell == pulse)
                            landings[who][landed.target == landed.caster ? 0 : 1]++;
                    }, (const _) {});
            }
        }
        assert(landings == [[1, 1], [1, 1]], text(delay, landings));
    }
}

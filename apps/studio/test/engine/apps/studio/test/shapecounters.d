/// What feeds Overgrowth, and what the living weapon's shapes do to whoever answers them. On the real rows, worked out by hand. Force 6 is 4% more.
module engine.apps.studio.test.shapecounters;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.shapes;
import engine.apps.studio.test.talents : with_;
import engine.core.math : Vec3;
import engine.game.auras : hasAura;
import engine.game.defs;
import engine.game.launch : trigger;
import engine.game.step : StopAttack, UseSpell;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : filter;
import std.array : array;
import std.conv : text;
import std.math : abs, PI;

private enum thorns = SpellId(244), thorn = SpellId(245), whip = SpellId(226);

private double strain(const World w) => w.unit(one).powers[Power.strain].parts / double(powerUnit);

/// As `shaped`, with more enemies. They must be there before the first step.
private World crowd(int changes, Vec3[] more...)
{
    auto w = shaped(0);
    foreach (at; more)
        w.spawn(caster, 80, 1, Body(at, PI));
    foreach (_; 0 .. changes)
        play(w, 1, order(one, UseSpell(change)));
    play(w, 241);
    return w;
}

/// Strain after 100 steps of Overgrowth in which this button is used once. A third fighter stands where a line and a circle also find it.
private double fed(int changes, SpellId button)
{
    auto w = crowd(changes, Vec3(4, -3, 0));
    w.unit(one).powers[Power.strain].parts = 100 * powerUnit;
    play(w, 1, order(one, UseSpell(overgrowth)), order(one, StopAttack()));
    play(w, 95);                                    // its global cooldown
    play(w, 101, button ? [order(one, UseSpell(button, two)), order(one, StopAttack())] : null);
    return strain(w);
}

unittest // Each ability that draws blood gives back 8 once, less 6% for a Spirit of 4: however many it hits, however often, and also through a place or an aura.
{
    const nothing = fed(0, SpellId.init);
    assert(abs(fed(0, slash) - nothing - 7.52) < 0.01, text(fed(0, slash), " ", nothing));
    assert(abs(fed(0, forest) - nothing - 7.52) < 0.01, text(fed(0, forest), " ", nothing));
    assert(abs(fed(1, slash) - nothing - 7.52) < 0.01, text(fed(1, slash), " ", nothing));      // Crack
    assert(abs(fed(2, slash) - nothing - 7.52) < 0.01, text(fed(2, slash), " ", nothing));      // Grind
    assert(abs(fed(0, harden) - nothing) < 0.01);
}

unittest // Grind again after its global cooldown of 1 s: nothing of the first is lost, so two give ten bites.
{
    auto w = shaped(2);
    assert(amounts(w, 61, slash, bite).length == 3);
    assert(amounts(w, 121, slash, bite).length == 7);
    assert(!play(w, 60).filter!(hit => hit.spell == bite).array.length);
}

unittest // Five bites bring the next Growth a second closer, whether one enemy stands there or three.
{
    double after(int more)
    {
        auto w = more ? crowd(2, Vec3(0, -2, 0), Vec3(0, -1, 0)) : crowd(2);
        w.unit(one).powers[Power.growths] = PowerPool.init;
        amounts(w, 100, slash, bite);
        return w.unit(one).powers[Power.growths].parts / double(powerUnit);
    }
    assert(abs(after(2) - after(0)) < 0.001 && after(0) > 0.6, text(after(0), " ", after(2)));
}

unittest // Last Bite heals by half of what it takes. Nothing for biting an empty skin or a shield.
{
    foreach (mode; ["bare", "skin", "shield"])
    {
        auto w = shaped(0);
        w.unit(one).powers[Power.strain].parts = 100 * powerUnit;
        play(w, 1, order(one, UseSpell(overgrowth)));
        play(w, 95);
        if (mode != "bare")
            trigger(w, w.unit(two), mode == "skin" ? skin : harden, two);
        w.unit(one).health = 100_000;
        const before = w.unit(two).health;
        play(w, 1, use(one, overgrowth.value), order(one, StopAttack()));
        const lost = before - w.unit(two).health;
        assert(abs(w.unit(one).health - 100_000 - lost / 2) <= 1, text(mode, lost, " ", w.unit(one).health));
        assert(mode == "bare" ? lost > 40_000 : mode == "skin" ? !lost : lost < 20_000, text(mode, lost));
    }
}

unittest // An empty skin takes what is aimed at it. A Crack at somebody else passes through it, and a step behind it is no blow.
{
    auto w = shaped(0, 6);
    const far = w.spawn(caster, 80, 1, Body(Vec3(11, w.unit(two).body_.position.y, 0), PI));
    play(w, 1, order(one, UseSpell(change)));
    play(w, 241);
    trigger(w, w.unit(far), skin, far);
    assert(amounts(w, 1, slash, crack).length == 2 && has(w, far, skin));
    trigger(w, w.unit(two), skin, two);
    play(w, 60);
    amounts(w, 1, slash, crack);
    assert(!has(w, two, skin) && w.unit(two).health == 300_000 - 8320);

    w = shaped(0, 9);
    amounts(w, 60, forest, bone);
    trigger(w, w.unit(two), skin, two);
    play(w, 1, order(one, UseSpell(forest, two)));
    assert(w.unit(one).body_.position.x > w.unit(two).body_.position.x && has(w, two, skin));
}

unittest // A surprise goes through an empty skin. Without one the skin takes the blow.
{
    foreach (surprises; [true, false])
    {
        auto w = shaped(0);
        play(w, 1, order(one, UseSpell(change)));
        if (!surprises)
            play(w, 241);
        trigger(w, w.unit(two), skin, two);
        assert(amounts(w, 1, slash, crack).length == (surprises ? 1 : 0));
        assert(has(w, two, skin) == surprises);
    }
}

unittest // Two with Thorns and Harden: a blow is answered once, and the answer is not. Bore breaks the armour first, so nothing is left to prick.
{
    foreach (drill; [false, true])
    {
        auto w = with_(weapon, thorns, weapon);
        w.unit(two).body_.position.x = w.unit(one).body_.position.x + 3;
        foreach (_; 0 .. drill ? 2 : 0)
            play(w, 1, order(one, UseSpell(change)));
        if (drill)
            play(w, 241);
        w.unit(two).auras ~= w.unit(one).auras.filter!(a => a.spell == thorns).array;
        foreach (who; [one, two])
            trigger(w, w.unit(who), harden, who);
        const hits = drill ? play(w, 100, use(one, impale.value), order(one, StopAttack())) : play(w, 30, use(one, slash.value), order(one, StopAttack()));
        assert(hits.filter!(hit => hit.spell == thorn).array.length == (drill ? 0 : 1), text(hits));
    }
}

unittest // Shed Skin also ends the slow of a Wire, which somebody else holds and which has no mechanic.
{
    auto w = with_(weapon, skin);
    trigger(w, w.unit(two), SpellId(116), one);
    assert(hasAura(w, w.unit(one), AuraKind.speedDown));
    play(w, 1, order(one, UseSpell(skin)));
    assert(!hasAura(w, w.unit(one), AuraKind.speedDown));
}

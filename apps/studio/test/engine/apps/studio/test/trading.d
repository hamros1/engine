/// What fights are traded with: a way out of a stun every 40 s, a setup that is spent when it is evaded, and what one sees of it.
module engine.apps.studio.test.trading;

import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.assets.content : Content;
import engine.client.looks : Looks, SpellLooks, Tracked;
import engine.client.view.moves : Moves;
import engine.client.watched : Watched;
import engine.core.math : length, Vec3;
import engine.core.time : Ticks;
import engine.game.auras : hasAura;
import engine.game.cast_ : cooldownEnds, whyNot;
import engine.game.defs;
import engine.game.events;
import engine.game.forms : buttonsOf;
import engine.game.launch : trigger;
import engine.game.powers : gain;
import engine.game.step;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : canFind, filter;
import std.array : array;
import std.conv : text;
import std.math : abs, isClose, PI;

private enum weapon = ClassId(3), machine = ClassId(5);
private enum one = UnitId(1), two = UnitId(2);
private enum pin = SpellId(61), harden = SpellId(62), breakFree = SpellId(93), reboot = SpellId(102), hamstring = SpellId(100), palm = SpellId(206),
    guard = SpellId(133), shell = SpellId(154), ghost = SpellId(171), decoy = SpellId(247);

private Looks looksOf(const World w)
{
    const rows = Content.named("../..", "free").load!LookTables;
    Looks looks;
    looks.spells = SpellLooks(rows.spellLooks);
    return looks;
}

unittest // Every spec has one way out of a stun, ready again after 2,400 steps, and no shield can be raised in one.
{
    foreach (class_; 3 .. 13)
    {
        auto w = duel(ClassId(class_), 1, weapon);
        const buttons = buttonsOf(w.rules, w.unit(one).class_, 80);
        const ways = [breakFree, reboot, ghost, decoy].filter!(spell => buttons.canFind(spell)).array;
        assert(ways.length == 1, text(class_));
        assert(w.rules.spell(ways[0]).cooldownMs == 40_000, text(class_));
        trigger(w, w.unit(two), pin, one);
        foreach (shield; [harden, guard, shell])
            assert(!buttons.canFind(shield) || whyNot(w, w.unit(one), shield, one, false) == CastFailure.stunned, text(class_));
        assert(whyNot(w, w.unit(one), ways[0], one, false) == (ways[0] == ghost ? CastFailure.stunned : CastFailure.none), text(class_));
    }
}

unittest // The Ghost ends a stun when it was left before, and brings its owner back.
{
    auto w = duel(ClassId(10), 1, weapon);
    const from = w.unit(one).body_.position;
    play(w, 1, order(one, UseSpell(ghost, one)));
    play(w, 40);
    w.unit(one).body_.position = from + Vec3(-6, 0, 0);
    trigger(w, w.unit(two), pin, one);
    assert(hasAura(w, w.unit(one), AuraKind.stun) && whyNot(w, w.unit(one), ghost, one, false) == CastFailure.none);
    play(w, 1, order(one, UseSpell(ghost, one)));
    assert(!hasAura(w, w.unit(one), AuraKind.stun) && length(w.unit(one).body_.position - from) < 0.1f);
    assert(cooldownEnds(w, w.unit(one), w.rules.spell(ghost)) > w.now + Ticks(2390));
}

unittest // The Decoy: out of the stun and 8 yards back from where one looks, and a doll stands there for 180 steps. A wall stops the way.
{
    auto w = duel(ClassId(8), 1, weapon);
    w.unit(one).body_.position = Vec3(0, -3, 0);
    w.unit(two).body_.position = Vec3(3, -3, 0);
    const from = w.unit(one).body_.position;
    trigger(w, w.unit(two), pin, one);
    play(w, 1, order(one, UseSpell(decoy, one)), order(two, StopAttack()));
    assert(!hasAura(w, w.unit(one), AuraKind.stun));
    assert(abs(w.unit(one).body_.position.x - (from.x - 8)) < 0.05f && abs(w.unit(one).body_.position.y - from.y) < 0.05f, text(w.unit(one).body_.position));
    assert(w.zones.length == 1 && length(w.zones[0].at - from) < 0.1f);
    play(w, 181);
    assert(!w.zones.length && whyNot(w, w.unit(one), decoy, one, false) == CastFailure.cooldown);
}

unittest // A Shock Palm that is evaded is on cooldown all the same, 1,200 steps. One that its caster stops is not.
{
    foreach (evaded; [true, false])
    {
        auto w = duel(machine, 1, weapon);
        gain(w, w.unit(one), Power.heat, 60);
        play(w, 10, use(one, hamstring.value), order(one, StopAttack()));
        assert(w.unit(one).isCasting && w.unit(one).cast_.spell == palm);
        if (evaded)
            w.unit(two).body_.position.x += 9;
        else
            play(w, 1, order(one, StopCasting(0)));
        play(w, 40);
        assert(!w.unit(one).isCasting && !hasAura(w, w.unit(two), AuraKind.stun));
        assert((cooldownEnds(w, w.unit(one), w.rules.spell(palm)) > w.now + Ticks(1100)) == evaded, text(evaded));
    }
}

unittest // The marks: nothing is dark before one sees it used, and then it fills again in the 40 s that it takes. The Ghost counts from the way back.
{
    auto w = duel(machine, 1, weapon);
    const looks = looksOf(w);
    Watched seen;
    void run(uint steps, Command[] commands...)
    {
        foreach (i; 0 .. steps)
        {
            step(w, i ? null : commands);
            seen.heard(w, looks, w.events);
        }
    }
    auto marks() { return seen.marksOf(w, looks, w.unit(one)); }
    assert(marks.length == 2 && marks[0].left == 0 && marks[1].left == 0);      // it has no shield
    trigger(w, w.unit(two), pin, one);
    run(1, order(one, UseSpell(reboot, one)));
    assert(isClose(marks[0].left, 40.0f, 0.01) && marks[0].total == 40 && marks[0].fresh > 0.9f && marks[1].left == 0);
    run(1200);
    assert(isClose(marks[0].left, 20.0f, 0.01) && !marks[0].fresh);
    run(1200);
    assert(marks[0].left == 0);

    w = duel(ClassId(10), 1, weapon);
    seen = Watched.init;
    run(60, order(one, UseSpell(ghost, one)));
    assert(marks.length == 3 && marks[0].left == 0);                            // it still stands, and can bring its owner back
    run(1, order(one, UseSpell(ghost, one)));
    assert(isClose(marks[0].left, 40.0f, 0.01));
}

unittest // What the Domain's luck gives back is no longer dark at the frame.
{
    auto w = duel(ClassId(8), 1, weapon);
    const looks = looksOf(w);
    Watched seen;
    w.unit(one).body_.position = w.unit(two).body_.position + Vec3(-3, 0, 0);
    step(w, [order(one, UseSpell(guard, one))]);
    seen.heard(w, looks, w.events);
    assert(seen.marksOf(w, looks, w.unit(one))[1].left > 15);
    import engine.game.defs : SpellZoneDef;
    import std.algorithm : find;
    const luck = w.rules.tables.zones.find!(def => def.luckSpell)[0].luckSpell;
    trigger(w, w.unit(one), luck, one);
    seen.heard(w, looks, w.events);
    assert(!seen.marksOf(w, looks, w.unit(one))[1].left);
}

unittest // An evaded Palm shows as spent, and a feint does not.
{
    foreach (evaded; [true, false])
    {
        auto w = duel(machine, 1, weapon);
        const looks = looksOf(w);
        Watched seen;
        gain(w, w.unit(one), Power.heat, 60);
        foreach (i; 0 .. 60)
        {
            step(w, i == 0 ? [use(one, hamstring.value), order(one, StopAttack())] : i == 15 && !evaded ? [order(one, StopCasting(0))] : null);
            if (i == 15 && evaded)
                w.unit(two).body_.position.x += 9;
            seen.heard(w, looks, w.events);
        }
        assert((seen.marksOf(w, looks, w.unit(one))[1].left > 15) == evaded, text(evaded));
    }
}

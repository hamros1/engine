/// Narai against what the other pages brought: long controls, quick forms, spirits and natures. On the real rows, worked out by hand. PLANS.md, sections 48, 49, 54, 56 and 63.
module engine.apps.studio.test.naraimeets;

import engine.apps.studio.test.given : has;
import engine.apps.studio.test.livingweapon : order, play;
import engine.apps.studio.test.narai : Hunt;
import engine.core.math : Vec3;
import engine.game.auras : hasAura;
import engine.game.defs;
import engine.game.launch : trigger;
import engine.game.lessons : learntBy, lessonOf, teethOf;
import engine.game.step : StopAttack;
import engine.game.unit;
import engine.game.world : World;
import std.conv : text;

private enum weapon = ClassId(3), healer = ClassId(6);
private enum player = UnitId(1), boss = UnitId(2);
private enum sleep = SpellId(470), swallow = SpellId(471), blackout = SpellId(472), prison = SpellId(473);
private enum slash = SpellId(53), pin = SpellId(61), shard = SpellId(65), elbow = SpellId(451), splinter = SpellId(453);
private enum heavy = SpellId(562), swift = SpellId(565);

/// So many blows, 45 steps apart: he learns nothing twice within 700 ms, which are 42.
private void strike(World w, SpellId spell, uint times)
{
    foreach (_; 0 .. times)
    {
        trigger(w, w.unit(player), spell, boss);
        play(w, 45, order(player, StopAttack()));
    }
}

private uint teeth(World w)
{
    const known = learntBy(w, w.unit(boss));
    return known ? known.stacks : 0;
}

unittest // No long control takes hold of him in any form. It teaches nothing, breaks no full ring, and what he knows stays
{
    foreach (ubyte form; 1 .. 4)
        foreach (spell; [sleep, swallow, blackout, prison])
        {
            auto h = Hunt([weapon], form, 1, 0, false);
            auto w = h.world;
            trigger(w, w.unit(player), spell, boss);
            assert(!has(w, boss, spell) && !teeth(w), text(form, " ", spell));
            const most = teethOf(w, *lessonOf(w, w.unit(boss)), SpellId(304));
            strike(w, slash, most);
            assert(teeth(w) == most);
            trigger(w, w.unit(player), spell, boss);
            assert(!has(w, boss, spell) && teeth(w) == most && !hasAura(w, w.unit(boss), AuraKind.stun), text(form, " ", spell));
        }
}

unittest // A stun breaks his full ring and holds him for 2.5 s, which are 150 steps. A long control then does not hold him longer
{
    foreach (spell; [sleep, prison])
    {
        auto h = Hunt([healer], 3, 1, 0, false);
        auto w = h.world;
        strike(w, shard, 3);
        trigger(w, w.unit(player), pin, boss);
        assert(!teeth(w) && hasAura(w, w.unit(boss), AuraKind.stun));
        play(w, 10);
        trigger(w, w.unit(player), spell, boss);
        assert(!has(w, boss, spell), text(spell));
        uint steps = 10;
        for (; hasAura(w, w.unit(boss), AuraKind.stun); steps++)
            play(w, 1);
        assert(steps >= 149 && steps <= 151, text(steps));
    }
}

unittest // The quick form is the same kind of attack: one tooth for each, and the two together fill one ring
{
    foreach (pair; [[slash, elbow], [shard, splinter]])
    {
        auto h = Hunt([pair[0] == slash ? weapon : healer], 1, 1, 0, false);
        auto w = h.world;
        strike(w, pair[0], 1);
        const known = learntBy(w, w.unit(boss)).spell;
        strike(w, pair[1], 2);
        assert(teeth(w) == 3 && learntBy(w, w.unit(boss)).spell == known, text(pair, teeth(w)));
    }
}

unittest // Heavy and Swift change how hard and how often one strikes, and not what one blow teaches: one tooth
{
    int[3] lost;
    foreach (i, nature; [SpellId.init, heavy, swift])
    {
        auto h = Hunt([weapon], 1, 1, 0, false);
        auto w = h.world;
        if (nature)
            trigger(w, w.unit(player), nature, player);
        const before = w.unit(boss).health;
        strike(w, slash, 1);
        assert(teeth(w) == 1);
        lost[i] = before - w.unit(boss).health;
    }
    assert(lost[1] > lost[0] && lost[0] > lost[2], text(lost));
}

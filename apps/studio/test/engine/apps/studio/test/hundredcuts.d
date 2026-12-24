/// Hundred Cuts, what Cut is while somebody is already dead, and the Chain close by. PLANS.md, section 48. A Force of 6 adds 4%.
module engine.apps.studio.test.hundredcuts;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.rows : castSteps;
import engine.core.math : length, Vec3;
import engine.game.cast_ : whyNot;
import engine.game.defs;
import engine.game.events;
import engine.game.forms : current;
import engine.game.launch : trigger;
import engine.game.marks : marksOn;
import engine.game.step : StopAttack;
import engine.game.unit;
import engine.game.uses : stored;
import engine.game.world : World;
import std.algorithm : any, filter;
import std.array : array;
import std.conv : text;

private enum one = UnitId(1), two = UnitId(2);
private enum mark = SpellId(129), cut = SpellId(130), execute = SpellId(131), chain = SpellId(132), dead = SpellId(350), line = SpellId(351),
    sheathe = SpellId(352), hundred = SpellId(450);

private int lines(World w)
{
    foreach (ref aura; w.unit(two).auras)
        if (aura.spell == dead)
            return aura.stacks;
    return 0;
}

private int cuts(World w) => stored(w.unit(one), w.rules.spell(cut)).count;

/// Side by side, five marks, and Execute has just landed.
private World begun()
{
    auto w = duel(ClassId(8), 3, ClassId(3));
    w.unit(one).body_.position = Vec3(-1.5, -3, 0);
    w.unit(two).body_.position = Vec3(1.5, -3, 0);
    foreach (_; 0 .. 5)
        trigger(w, w.unit(one), mark, two);
    assert(current(w, w.unit(one), cut) == cut);
    play(w, castSteps(w, one, execute) + 1, use(one, execute.value), order(one, StopAttack()));
    assert(lines(w) == 5 && !marksOn(w, one, w.unit(two)) && current(w, w.unit(one), cut) == hundred, text(lines(w)));
    play(w, 15);                // what is left of the second of Execute
    return w;
}

unittest // One every 30 steps: 6,240, a mark and a line, and all three Cuts are still there. Five of them make ten lines, which open for 8,000 each.
{
    auto w = begun();
    foreach (n; 1 .. 6)
    {
        const hits = play(w, 1, use(one, cut.value), order(one, StopAttack())).filter!(h => h.spell == hundred).array;
        assert(hits.length == 1 && hits[0].amount == 6_240, text(n, hits));
        play(w, 28);
        assert(whyNot(w, w.unit(one), hundred, two, false) == CastFailure.globalCooldown);      // not before the 30th
        play(w, 2);
        assert(lines(w) == 5 + n && marksOn(w, one, w.unit(two)) == n && cuts(w) == 3, text(n, " ", lines(w)));
    }
    const opened = play(w, 1, use(one, execute.value), order(one, StopAttack())).filter!(h => h.spell == line).array;
    assert(opened.length == 1 && opened[0].amount == 83_200, text(opened));
}

unittest // Whoever puts the blade away early has an ordinary Cut again at once, and so has whoever lets the four seconds pass.
{
    foreach (early; [false, true])
    {
        auto w = begun();
        play(w, early ? 60 : 1, order(one, StopAttack()));
        if (early)
            play(w, 1, use(one, execute.value), order(one, StopAttack()));
        else
            play(w, 240);
        assert(!lines(w) && current(w, w.unit(one), cut) == cut && current(w, w.unit(one), execute) == execute, text(early));
    }
}

unittest // The Execute that Death Point lights up, at once, does the same. Whoever is already dead dies of something else: both buttons are themselves again.
{
    enum point = SpellId(366), pointExecute = SpellId(367);
    auto w = duel(ClassId(8), 3, ClassId(3));
    w.unit(one).body_.position = Vec3(-1.5, -3, 0);
    w.unit(two).body_.position = Vec3(1.5, -3, 0);
    trigger(w, w.unit(one), mark, two);
    trigger(w, w.unit(one), point, one);
    assert(current(w, w.unit(one), execute) == pointExecute);
    play(w, 3, use(one, execute.value), order(one, StopAttack()));
    assert(lines(w) == 1 && current(w, w.unit(one), cut) == hundred && current(w, w.unit(one), execute) == sheathe, text(lines(w)));
    w.unit(two).health = 1;
    trigger(w, w.unit(one), line, two, 1);
    play(w, 2);
    assert(!w.unit(two).alive && current(w, w.unit(one), cut) == cut && current(w, w.unit(one), execute) == execute);
}

unittest // Execute itself kills: nobody is left to cut.
{
    auto w = duel(ClassId(8), 3, ClassId(3));
    w.unit(one).body_.position = Vec3(-1.5, -3, 0);
    w.unit(two).body_.position = Vec3(1.5, -3, 0);
    trigger(w, w.unit(one), mark, two);
    w.unit(two).health = 1;
    play(w, castSteps(w, one, execute) + 3, use(one, execute.value), order(one, StopAttack()));
    assert(!w.unit(two).alive && current(w, w.unit(one), cut) == cut && current(w, w.unit(one), execute) == execute);
}

unittest // The Chain close by: 15,000 x 1.04 and a mark, and nobody is moved through anybody.
{
    auto w = duel(ClassId(8), 3, ClassId(3));
    w.unit(one).body_.position = Vec3(-1.5, -3, 0);
    w.unit(two).body_.position = Vec3(1.5, -3, 0);
    const hits = play(w, 30, use(one, chain.value), order(one, StopAttack())).filter!(h => h.spell == chain).array;
    assert(hits.length == 1 && hits[0].amount == 15_600 && marksOn(w, one, w.unit(two)) == 1, text(hits));
    const gap = length(w.unit(two).body_.position - w.unit(one).body_.position);
    assert(gap > 0.9 && gap <= 3.01, text(gap));
}

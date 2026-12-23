/// Awakening on the real rows: when it comes, that it does not feed itself, and what each spec's ability becomes. Worked out by hand, each times what the class's Force adds.
module engine.apps.studio.test.awakening;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.core.math : Vec3;
import engine.game.auras : hasAura;
import engine.game.defs;
import engine.game.events;
import engine.game.forms : current;
import engine.game.launch : trigger;
import engine.game.marks : marksOn;
import engine.game.step : step, StopAttack, UseSpell;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : all, any, count, filter, map, sort, sum;
import std.array : array;
import std.conv : text;
import std.sumtype : match;

private enum one = UnitId(1), two = UnitId(2);
private enum step_ = SpellId(399), own = SpellId(375), impale = SpellId(55), hamstring = SpellId(97);

private bool has(World w, UnitId who, SpellId spell) => w.unit(who).auras.any!(a => a.spell == spell);
private int stacks(World w) { foreach (ref a; w.unit(one).auras) if (a.spell == step_) return a.stacks; return 0; }

private World ready(uint who, float gap = 3, SpellId lit = SpellId.init)
{
    auto w = duel(ClassId(who), 3, ClassId(5));
    w.unit(one).body_.position = Vec3(-gap / 2, -3, 0);
    w.unit(two).body_.position = Vec3(gap / 2, -3, 0);
    if (lit)
        trigger(w, w.unit(one), lit, one);
    return w;
}

private int times(World w, double amount) => cast(int)(amount * (1 + w.unit(one).stat(Stat.forceBonus) / 100) + 0.001);

private int[] press(World w, uint button, uint steps = 60, UnitId at = two)
{
    return play(w, steps, order(one, UseSpell(SpellId(button), at)), order(one, StopAttack()), order(two, StopAttack())).filter!(h => h.source == one && h.spell && !h.periodic).map!(h => h.amount).array;
}

unittest // The second lit button awakens, ends a slow, and a third one meanwhile counts for nothing. After ten seconds it is over, and counting begins again.
{
    auto w = ready(3);
    void light()
    {
        w.unit(one).globalCooldownEnds = w.now;
        w.unit(two).health = 400_000;
        trigger(w, w.unit(one), own, one);
        w.unit(one).body_.position = w.unit(two).body_.position - Vec3(3, 0, 0);
        press(w, impale.value, 2);
        assert(!has(w, one, own));
    }
    light();
    assert(stacks(w) == 1 && !has(w, one, SpellId(400)));
    trigger(w, w.unit(two), hamstring, one);
    light();
    assert(stacks(w) == 0 && has(w, one, SpellId(400)));
    assert(!hasAura(w, w.unit(one), AuraKind.speedDown));
    play(w, 60);
    light();
    assert(stacks(w) == 0);
    play(w, 600);
    assert(!has(w, one, SpellId(400)));
    light();
    assert(stacks(w) == 1);
}

unittest // An ordinary button counts for nothing.
{
    auto w = ready(3);
    press(w, impale.value);
    assert(stacks(w) == 0);
}

unittest // Everything comes twice as often: Death Point after a Cut in 40 of 100. 400 tries give 160, and three times 9.8 to each side.
{
    int found;
    foreach (seed; 0 .. 400)
    {
        auto w = duel(ClassId(8), seed + 1, ClassId(5));
        trigger(w, w.unit(one), SpellId(405), one);
        play(w, 30, use(one, 130), order(two, StopAttack()));
        found += has(w, one, SpellId(366));
    }
    assert(found > 130 && found < 190, text(found));
}

unittest // What lights the button up goes before what Awakening makes of it, and Awakening before the ordinary button.
{
    auto w = ready(4, 12, SpellId(401));
    assert(current(w, w.unit(one), SpellId(65)) == SpellId(411));
    trigger(w, w.unit(one), SpellId(380), one);
    assert(current(w, w.unit(one), SpellId(65)) == SpellId(381));
}

unittest // Slash 14,000 to everybody around. Shard three of 10,000. Overload 34,000 and 16,000, twice, without a cooldown. Debris three of 17,000 for one piece.
{
    auto w = ready(3, 3, SpellId(400));
    assert(press(w, 53, 2) == [times(w, 14_000)]);

    w = ready(4, 12, SpellId(401));
    auto hits = press(w, 65, 90);
    assert(hits.length == 3 && hits[0] == times(w, 10_000) && w.unit(one).powers[Power.growths].whole >= 3, text(hits));

    w = ready(7, 12, SpellId(404));
    foreach (_; 0 .. 2)
    {
        trigger(w, w.unit(one), SpellId(117), two);
        w.unit(one).globalCooldownEnds = w.now;
        hits = press(w, 118, 2);
        assert(hits.dup.sort.array == [times(w, 16_000), times(w, 34_000)], text(hits));
    }

    w = ready(10, 12, SpellId(408));
    const pieces = w.unit(one).powers[Power.rubble].whole, pressure = w.unit(one).powers[Power.pressure].whole;
    hits = press(w, 147, 60);
    assert(hits.length == 3 && hits[0] == times(w, 17_000), text(hits));
    assert(w.unit(one).powers[Power.rubble].whole >= pieces - 1 && w.unit(one).powers[Power.pressure].whole == pressure + 9);
}

unittest // Strike and three shells of 5,000, and one shell for each blow of Barrage.
{
    auto w = ready(5, 3, SpellId(403));
    const hits = press(w, 94, 60);
    assert(hits.count!(h => h == times(w, 5000)) == 3, text(hits));
    w = ready(5, 3, SpellId(403));
    w.unit(one).powers[Power.heat].parts = 60 * powerUnit;
    const more = press(w, 94, 130);
    assert(more.count!(h => h == times(w, 5000)) == 5, text(more));
}

unittest // Cut and a Black Spark leave two marks, and so does Hex, which strikes twice for 18,000.
{
    auto w = ready(8, 3, SpellId(405));
    auto hits = press(w, 130, 2);
    assert(hits.count!(h => h == times(w, 14_000)) == 2 && marksOn(w, one, w.unit(two)) == 2, text(hits));
    w = ready(9, 12, SpellId(406));
    hits = press(w, 139, 2);
    assert(hits.count!(h => h == times(w, 18_000)) == 2 && marksOn(w, one, w.unit(two)) == 2, text(hits));
}

unittest // Mend at once, 44,000 on whoever has a Ward, and that stays. Graft grows with its whole strength.
{
    auto w = ready(11, 12, SpellId(407));
    trigger(w, w.unit(one), SpellId(159), one);
    w.unit(one).health = 1000;
    press(w, 158, 1, one);
    assert(w.unit(one).health - 1000 == times(w, 44_000) && has(w, one, SpellId(159)), text(w.unit(one).health));

    w = ready(6, 12, SpellId(402));
    w.unit(one).health = 1000;
    press(w, 108, 1, one);
    assert(w.unit(one).health - 1000 == times(w, 14_000) && has(w, one, SpellId(108)), text(w.unit(one).health));
}

unittest // Pulse breaks around the enemy: 9,500 there, and whoever stands within 10 yards of them is healed for 9,000 on top of the usual.
{
    foreach (gap; [6, 14])
    {
        auto w = ready(12, gap, SpellId(409));
        w.unit(one).health = 1000;
        const hits = press(w, 163, 8);
        assert(hits == [times(w, 9500)], text(hits));
        assert(w.unit(one).health - 1000 == times(w, 9000) * (gap < 10 ? 2 : 1), text(gap, " ", w.unit(one).health));
    }
}

private World three(uint who, SpellId lit, float[3] along)
{
    auto w = duel(ClassId(who), 3, ClassId(5));
    w.spawn(ClassId(5), 80, 1, Body(Vec3(0, -3, 0), 0));
    foreach (i, x; along)
        w.unit(UnitId(cast(uint) i + 1)).body_.position = Vec3(x, -3, 0);
    trigger(w, w.unit(one), lit, one);
    return w;
}

unittest // Slash leaps, and strikes around the place where it lands: from 10 yards away also whoever stands 4 yards behind the target, and nobody 10 yards from there.
{
    auto w = three(3, SpellId(400), [-5, 5, 9]);
    assert(press(w, 53, 3) == [times(w, 14_000), times(w, 14_000)]);
    w = three(3, SpellId(400), [-5, 5, -8]);
    assert(press(w, 53, 3) == [times(w, 14_000)]);
}

unittest // Pulse reaches whoever floats, and everybody within 10 yards of the target.
{
    auto w = three(12, SpellId(409), [-6, 6, 12]);
    trigger(w, w.unit(two), SpellId(267), two);
    assert(press(w, 163, 8) == [times(w, 9500), times(w, 9500)]);
}

unittest // The shells of Strike are a proc in flight as well: a Catch raised after the blow is not spent on them.
{
    auto w = ready(5, 3, SpellId(403));
    play(w, 1, order(one, UseSpell(SpellId(94), two)), order(one, StopAttack()), order(two, StopAttack()));
    assert(w.projectiles.length == 3 && w.projectiles.all!(p => p.triggered));
}

unittest // Awakening is told as a proc, once, so that it can be seen and heard.
{
    auto w = ready(3);
    int told;
    foreach (_; 0 .. 2)
    {
        w.unit(one).globalCooldownEnds = w.now;
        w.unit(one).cooldowns = null;
        trigger(w, w.unit(one), own, one);
        w.unit(one).body_.position = w.unit(two).body_.position - Vec3(3, 0, 0);
        step(w, [order(one, UseSpell(impale, two))]);
        foreach (ref event; w.events)
            event.match!((const SpellTriggered proc) { told += proc.spell == SpellId(400) && proc.caster == one; }, (const _) {});
        play(w, 40);
    }
    assert(told == 1);
}

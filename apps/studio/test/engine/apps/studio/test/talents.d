/// The talents of the living weapon on the real rows. Amounts and steps are worked out by hand.
module engine.apps.studio.test.talents;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.assets.content : Content;
import engine.core.math : Vec3;
import engine.core.time : Tick, Ticks;
import engine.game.auras : hasAura;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.rules : Rules, RulesException;
import engine.game.step : ChooseTalent, Move, step;
import engine.game.unit;
import engine.game.uses : mostUses, stored;
import engine.game.world : World;
import std.algorithm : any, map;
import std.array : array;
import std.exception : assertThrown;
import std.math : abs;

private enum melee = ClassId(3), caster = ClassId(4);
private enum one = UnitId(1), two = UnitId(2);

/// With this talent in force, whatever its row says.
package World with_(ClassId class_, SpellId talent, ClassId other = melee)
{
    auto w = duel(class_, 1, other);
    foreach (ref row; w.rules.tables.talents)
        if (row.class_ == class_ && row.spell == talent)
        {
            w.now = Tick(2400);     // 40 s: every row is open
            play(w, 1, order(one, ChooseTalent(row.id)));
            assert(w.unit(one).talents == [row.id] && w.unit(one).auras.any!(a => a.spell == talent));
            foreach (ref unit; w.units)
            {
                unit.cooldowns = null;
                unit.uses = null;
            }
            return w;
        }
    assert(false);
}

unittest // Attack at once, defence after 20 s, movement after 40. A plan can change until then and not afterwards.
{
    auto w = duel(melee, 1, caster);
    TalentId[] ids(size_t i) => w.units[i].talents;
    // 2 is Cruel Impale, 1 the other of its row, 3 and 4 defence, 5 movement, 7 the caster's, 99 nobody's
    step(w, [order(one, ChooseTalent(TalentId(2))), order(one, ChooseTalent(TalentId(7))), order(one, ChooseTalent(TalentId(99))),
        order(one, ChooseTalent(TalentId(5))), order(one, ChooseTalent(TalentId(3))), order(two, ChooseTalent(TalentId(9)))]);
    assert(ids(0) == [TalentId(2)] && !ids(1).length && w.units[0].planned.length == 2);
    step(w, [order(one, ChooseTalent(TalentId(1))), order(one, ChooseTalent(TalentId(4)))]);
    assert(ids(0) == [TalentId(2)] && w.units[0].planned == [TalentId(5), TalentId(4)]);
    while (w.now < Tick(1199))
        step(w, null);
    assert(ids(0).length == 1 && !ids(1).length);
    step(w, null);
    assert(ids(0) == [TalentId(2), TalentId(4)] && ids(1) == [TalentId(9)]);
    while (w.now < Tick(2400))
        step(w, null);
    assert(ids(0) == [TalentId(2), TalentId(4), TalentId(5)] && !w.units[0].planned.length);
}

unittest // Impale: 1.0 s instead of 1.5, 60 steps. Or a fifth more, but only on somebody who bleeds.
{
    auto w = with_(melee, SpellId(81), caster);
    play(w, 1, use(one, 55));
    assert(w.unit(one).cast_.length == Ticks(60));

    double[2] amounts;
    foreach (i; 0 .. 2)
    {
        import engine.game.amounts : amountRange;
        import engine.game.auras : stateOf;
        w = with_(melee, SpellId(82), caster);
        if (i)
            play(w, 1, use(one, 54));
        const spell = w.rules.spell(SpellId(55));
        const state = stateOf(w, w.unit(one), w.unit(two), spell);
        assert(state.has(TargetState.bleeding) == (i == 1));
        amounts[i] = amountRange(w.rules, w.unit(one), spell, w.rules.effectsOf(spell.id)[0], 0, state).low;
    }
    assert(abs(amounts[1] / amounts[0] - 1.2) < 1e-9);
}

unittest // Mending Armour: 5% of 29,434 is 1,471, and never more than is missing.
{
    foreach (missing; [2000, 1000])
    {
        auto w = with_(melee, SpellId(83), caster);
        const full = cast(int) w.unit(one).stat(Stat.maxHealth);
        w.unit(one).health = full - missing;
        play(w, 1, use(one, 62));
        assert(w.unit(one).health == (missing == 2000 ? full - 2000 + 1471 : full));
    }
}

unittest // Patient Armour: one growth when the shield is broken, nothing when its time is over.
{
    foreach (broken; [true, false])
    {
        auto w = with_(melee, SpellId(84), caster);
        play(w, 1, use(one, 62));
        assert(w.unit(one).powers[Power.growths].whole == 0);
        if (broken)
        {
            Hit hit = {source: two, target: one, amount: 5700, schools: Schools(School.nature)};
            apply(w, hit);
            assert(w.unit(one).powers[Power.growths].whole == 1);
        }
        else
        {
            const before = w.unit(one).powers[Power.growths].parts;
            play(w, 300);       // 5 s give a point and a quarter by themselves
            assert(w.unit(one).powers[Power.growths].parts - before <= powerUnit * 5 / 4 + 300);
        }
    }
}

unittest // Twin Lunge: two one after the other, and 15 s for each. Whoever had used the only one gets no other for nothing.
{
    auto w = with_(caster, SpellId(79));
    const spell = w.rules.spell(SpellId(69));
    assert(mostUses(w.unit(one), spell) == 2 && stored(w.unit(one), spell).count == 2);
    w.unit(two).body_.position = Vec3(15, 0, 0);
    w.unit(one).body_.position = Vec3(12, 0, 0);
    play(w, 1, use(one, 69));
    assert(stored(w.unit(one), spell) == Stored(1, w.now + Ticks(900)));
    play(w, 40);
    play(w, 1, use(one, 69));
    assert(stored(w.unit(one), spell).count == 0 && w.unit(one).body_.travel.remaining);

    auto late = duel(melee, 1, caster);
    const lunge = late.rules.spell(SpellId(68));
    late.unit(two).body_.position = late.unit(one).body_.position + Vec3(10, 0, 0);
    late.now = Tick(2300);
    play(late, 1, use(one, 68), order(one, ChooseTalent(TalentId(5))));
    assert(stored(late.unit(one), lunge) == Stored(0, Tick(2301 + 900)));
    while (late.now < Tick(3201))
        step(late, null);
    assert(stored(late.unit(one), lunge) == Stored(1, Tick(3201 + 900)));
}

unittest // Crippling Lunge: half speed for 3 s from the moment the tendril is there, 9 steps after the press.
{
    auto w = with_(melee, SpellId(80), caster);
    w.unit(two).body_.position = w.unit(one).body_.position + Vec3(10, 0, 0);
    play(w, 1, use(one, 68));
    int from = -1, until = -1;
    foreach (i; 1 .. 220)
    {
        const slowed = hasAura(w, w.unit(two), AuraKind.speedDown);
        if (slowed && from < 0)
            from = i;
        if (!slowed && from >= 0 && until < 0)
            until = i;
        play(w, 1);
    }
    assert(from >= 8 && from <= 11 && until - from == 180);
}

unittest // Walking Beam: steps are free in the first half of 2.5 s / 1.24, 122 steps, and break the second.
{
    foreach (until; [59, 62])
    {
        auto w = with_(caster, SpellId(85));
        Move walk = {direction: Vec3(0, 1, 0)}, stand;
        play(w, 1, order(one, walk));
        play(w, 1, order(one, walk), use(one, 59));
        assert(w.unit(one).isCasting && w.unit(one).cast_.length == Ticks(122));
        foreach (i; 0 .. until)
            play(w, 1, order(one, walk));
        assert(w.unit(one).isCasting == (until == 59));
        const at = w.unit(one).body_.position;
        play(w, 1, order(one, stand));
        play(w, 80);
        assert(!w.unit(one).isCasting && (w.unit(two).health < w.unit(two).stat(Stat.maxHealth)) == (until == 59), "the Beam");
        assert(at.y > 5);
    }
    // Without the talent the first step breaks it.
    auto w = duel(caster, 1, melee);
    Move walk = {direction: Vec3(0, 1, 0)};
    play(w, 1, use(one, 59));
    assert(w.unit(one).isCasting);
    play(w, 1, order(one, walk));
    assert(!w.unit(one).isCasting);
}

unittest // Hungry Beam: a tenth more on whoever carries Infest.
{
    import engine.game.amounts : amountRange;
    import engine.game.auras : stateOf;
    auto w = with_(caster, SpellId(86));
    const spell = w.rules.spell(SpellId(59));
    const effect = w.rules.effectsOf(spell.id)[0];
    const before = amountRange(w.rules, w.unit(one), spell, effect, 0, stateOf(w, w.unit(one), w.unit(two), spell)).low;
    play(w, 1, use(one, 58));
    assert(w.unit(two).auras.any!(a => a.spell == SpellId(58)));
    const after = amountRange(w.rules, w.unit(one), spell, effect, 0, stateOf(w, w.unit(one), w.unit(two), spell)).low;
    assert(abs(after / before - 1.1) < 1e-9);
}

unittest // Steady Armour: Lash stops nothing while Harden holds, and does when it is gone.
{
    foreach (hard; [true, false])
    {
        auto w = with_(caster, SpellId(87));
        if (hard)
            play(w, 1, use(one, 62));
        play(w, 1, use(one, 59));
        assert(w.unit(one).isCasting);
        w.unit(two).body_.position = w.unit(one).body_.position + Vec3(2, 0, 0);
        w.unit(two).body_.facing = 3.14159f;
        play(w, 1, use(two, 57));
        assert(w.unit(one).isCasting == hard);
        assert((w.unit(one).lockedUntil[School.arcane] > w.now) == !hard);
    }
}

unittest // Rooting Burst: a root instead of the slow. It ends after a tenth of a health bar in damage, 2,943.
{
    auto w = with_(caster, SpellId(88));
    w.unit(two).body_.position = w.unit(one).body_.position + Vec3(5, 0, 0);
    play(w, 1, use(one, 60));
    assert(hasAura(w, w.unit(two), AuraKind.root) && !hasAura(w, w.unit(two), AuraKind.speedDown));
    const ends = w.unit(two).auras[$ - 1].ends;
    assert(ends == w.now + Ticks(480));
    Hit hit = {source: one, target: two, amount: 2900, schools: Schools(School.nature)};
    apply(w, hit);
    assert(hasAura(w, w.unit(two), AuraKind.root));
    hit.amount = 100;
    apply(w, hit);
    assert(!hasAura(w, w.unit(two), AuraKind.root));
}

unittest // Rows that contradict each other
{
    foreach (mode; ["not passive", "known already", "no row"])
    {
        auto tables = Content.named("../..", "free").load!Tables;
        if (mode == "not passive") tables.talents[0].spell = SpellId(53);
        if (mode == "known already") tables.talents[0].spell = SpellId(63);
        if (mode == "no row") tables.talents[0].row = TalentRowId(9);
        assertThrown!RulesException(new Rules(tables), mode);
    }
}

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
import engine.game.talents : ChoiceFailure, whyNotChoose;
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
            assert(w.unit(one).talents == [row.id] 
                && (w.unit(one).auras.any!(a => a.spell == talent) || !w.rules.spell(talent).flags.has(SpellFlag.passive)));     // or it is a button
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
    // 24 is Open Vein, 23 the other of its row, 30 and 26 defence, 5 movement, 7 the caster's, 99 nobody's
    step(w, [order(one, ChooseTalent(TalentId(24))), order(one, ChooseTalent(TalentId(7))), order(one, ChooseTalent(TalentId(99))),
        order(one, ChooseTalent(TalentId(5))), order(one, ChooseTalent(TalentId(30))), order(two, ChooseTalent(TalentId(9)))]);
    assert(ids(0) == [TalentId(24)] && !ids(1).length && w.units[0].planned.length == 2);
    step(w, [order(one, ChooseTalent(TalentId(23))), order(one, ChooseTalent(TalentId(26)))]);
    assert(ids(0) == [TalentId(24)] && w.units[0].planned == [TalentId(5), TalentId(26)]);
    while (w.now < Tick(1199))
        step(w, null);
    assert(ids(0).length == 1 && !ids(1).length);
    step(w, null);
    assert(ids(0) == [TalentId(24), TalentId(26)] && ids(1) == [TalentId(9)]);
    while (w.now < Tick(2400))
        step(w, null);
    assert(ids(0) == [TalentId(24), TalentId(26), TalentId(5)] && !w.units[0].planned.length);
}

unittest // Why not: each reason alone, in a match whose vow row closes with the first fight. The Late Vow, 15, ripens after 30 s, 1,800 steps.
{
    auto w = duel(melee, 1, caster);
    ChoiceFailure why(uint id) => whyNotChoose(w, w.unit(one), TalentId(id));
    // 24 and 23 are of one row, 5 opens after 40 s, 8 is the caster's, 13 is the Rooted Vow, 99 is nobody's
    foreach (id; [24, 23, 5, 13, 15])
        assert(why(id) == ChoiceFailure.none);
    assert(why(99) == ChoiceFailure.unknown && why(8) == ChoiceFailure.otherClass);
    step(w, [order(one, ChooseTalent(TalentId(24))), order(one, ChooseTalent(TalentId(5)))]);
    assert(why(23) == ChoiceFailure.decided && why(24) == ChoiceFailure.decided && why(5) == ChoiceFailure.none);     // 5 is only planned
    w.now = Tick(1799);
    assert(why(15) == ChoiceFailure.none);
    w.now = Tick(1800);
    assert(why(15) == ChoiceFailure.tooLate && why(13) == ChoiceFailure.none);
    w.unit(one).hasFought = true;
    assert(why(15) == ChoiceFailure.closed && why(13) == ChoiceFailure.closed && why(5) == ChoiceFailure.none);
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

unittest // Steps are free in the first half of 2.5 s / 1.24, 122 steps, and break the second.
{
    foreach (until; [56, 60])
    {
        auto w = duel(caster, 1, melee);
        Move walk = {direction: Vec3(0, 1, 0)}, stand;
        play(w, 1, order(one, walk));
        play(w, 1, order(one, walk), use(one, 59));
        assert(w.unit(one).isCasting && w.unit(one).cast_.length == Ticks(117));
        foreach (i; 0 .. until)
            play(w, 1, order(one, walk));
        assert(w.unit(one).isCasting == (until == 56));
        const at = w.unit(one).body_.position;
        play(w, 1, order(one, stand));
        play(w, 80);
        assert(!w.unit(one).isCasting && (w.unit(two).health < w.unit(two).stat(Stat.maxHealth)) == (until == 56), "the Beam");
        assert(at.y > 4);
    }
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
        assert(hasAura(w, w.unit(one), AuraKind.eats) == hard);      // it waits until the Harden is gone
    }
}

unittest // Rooting Burst: a root instead of the slow. It ends after a tenth of a health bar in damage, 48,000.
{
    auto w = with_(caster, SpellId(88));
    w.unit(two).body_.position = w.unit(one).body_.position + Vec3(5, 0, 0);
    play(w, 1, use(one, 60));
    assert(hasAura(w, w.unit(two), AuraKind.root) && !hasAura(w, w.unit(two), AuraKind.speedDown));
    const ends = w.unit(two).auras[$ - 1].ends;
    assert(ends == w.now + Ticks(508));
    Hit hit = {source: one, target: two, amount: 46_000, schools: Schools(School.nature)};
    apply(w, hit);
    assert(hasAura(w, w.unit(two), AuraKind.root));
    hit.amount = 3000;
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

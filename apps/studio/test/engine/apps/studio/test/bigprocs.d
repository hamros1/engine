/// The big procs of the living weapon, the machine body and the two who help, on the real rows. Worked out by hand, each times what the class's Force adds.
module engine.apps.studio.test.bigprocs;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.core.math : Vec3;
import engine.core.time : fromMs;
import engine.game.cast_ : whyNot;
import engine.game.defs;
import engine.game.events;
import engine.game.forms : current;
import engine.game.launch : trigger;
import engine.game.step : Command, step, StopAttack, UseSpell;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, filter, map;
import std.array : array;
import std.conv : text;
import std.sumtype : match;

private enum weapon = ClassId(3), caster = ClassId(4), machine = ClassId(5), healer = ClassId(6), hacker = ClassId(7), mender = ClassId(11), helper = ClassId(12);
private enum one = UnitId(1), two = UnitId(2);
private enum slash = SpellId(53), impale = SpellId(55), pin = SpellId(61), shard = SpellId(65), strike = SpellId(94), graft = SpellId(108), virus = SpellId(117), overload = SpellId(118),
    flash = SpellId(125), mark = SpellId(129), mend = SpellId(158), ward = SpellId(159), pulse = SpellId(163), push = SpellId(167), bunker = SpellId(213), whip = SpellId(226), drill = SpellId(227),
    regrow = SpellId(314), release = SpellId(360), own = SpellId(375), willImpale = SpellId(376), willReap = SpellId(377), willBore = SpellId(378), rain = SpellId(380), rebirth = SpellId(382),
    chambered = SpellId(384), zero = SpellId(387), counter = SpellId(390), reversal = SpellId(393), reflection = SpellId(396);

private bool has(World w, UnitId who, SpellId spell) => w.unit(who).auras.any!(a => a.spell == spell);

private World lit(ClassId who, SpellId aura, float gap = 3)
{
    auto w = duel(who, 3, ClassId(5));
    w.unit(one).body_.position = Vec3(-gap / 2, -3, 0);
    w.unit(two).body_.position = Vec3(gap / 2, -3, 0);
    trigger(w, w.unit(one), aura, one);
    assert(has(w, one, aura));
    return w;
}

/// Presses the button, whatever it is now, and says what everything that struck did. The luck of a hit is off.
private int[] press(World w, SpellId button, uint steps = 60, UnitId at = two)
{
    return play(w, steps, order(one, UseSpell(button, at)), order(one, StopAttack()), order(two, StopAttack())).filter!(h => h.source == one && h.spell && !h.periodic).map!(h => h.amount).array;
}

private int times(World w, double amount) => cast(int)(amount * (1 + w.unit(one).stat(Stat.forceBonus) / 100) + 0.001);

private int healed(World w, SpellId button)
{
    w.unit(one).health = 1000;
    foreach (ref event; step(w, [order(one, UseSpell(button, one)), order(two, StopAttack())]))
    {
        int amount;
        event.match!((const Healed h) { amount = h.amount; }, (const _) {});
        if (amount > 20_000)
            return amount;
    }
    return 0;
}

unittest // A button that luck lights up says so, and how much of its time is left. Nothing else on the bar lights up.
{
    import engine.client.lighting : Light, lightOf;
    import engine.core.time : Ticks;
    import engine.uimodel.views : Glow;

    auto w = lit(weapon, own);
    Light light(SpellId id) => lightOf(w, w.unit(one), w.rules.spell(id));
    assert(light(willImpale) == Light(Glow.proc, 1, 8, true) && light(slash) == Light.init && light(impale) == Light.init);
    foreach (ref aura; w.unit(one).auras)
        if (aura.spell == own)
            aura.ends = w.now + Ticks(aura.length.count / 4);
    assert(light(willImpale) == Light(Glow.proc, 0.25f, 2, true), text(light(willImpale)));
}

unittest // The ten ultimates and the five forms that talents give them: golden when they are paid for and recovered. Nothing else is, though it
// takes all of a power, and nothing that a vow forbids
{
    import engine.client.lighting : lightOf;
    import engine.core.time : Ticks;
    import engine.uimodel.views : Glow;

    enum halfMonster = SpellId(246);
    auto w = duel(weapon, 3, machine);
    size_t great;
    foreach (ref row; w.rules.tables.tags.filter!(row => row.great))
        foreach (ref spell; w.rules.tables.spells.filter!(spell => spell.tags.any!(tag => tag == row.id)))
        {
            great++;
            w.unit(one).cooldowns = null;
            w.unit(one).powers[spell.power].parts = (spell.cost - 1) * powerUnit;
            assert(lightOf(w, w.unit(one), spell).glow != Glow.ultimate, text(spell.id));
            w.unit(one).powers[spell.power].parts = 100 * powerUnit;
            assert(lightOf(w, w.unit(one), spell).glow == Glow.ultimate, text(spell.id));
            w.unit(one).cooldowns ~= Cooldown(spell.id, w.now + Ticks(60));
            assert(lightOf(w, w.unit(one), spell).glow != Glow.ultimate, text(spell.id));
        }
    assert(great == 15, text(great));
    w.unit(one).powers[Power.strain].parts = 100 * powerUnit;
    assert(lightOf(w, w.unit(one), w.rules.spell(halfMonster)).glow == Glow.full);
    const overgrowth = w.rules.spell(SpellId(71));
    w.unit(one).cooldowns = null;
    assert(lightOf(w, w.unit(one), overgrowth).glow == Glow.ultimate);
    trigger(w, w.unit(one), w.rules.tables.effects.filter!(row => row.aura == AuraKind.forbids).front.spell, one);
    assert(lightOf(w, w.unit(one), overgrowth) == typeof(lightOf(w, w.unit(one), overgrowth)).init);
}

unittest // Own Will: 45,000 at once, twice that on a stunned enemy, and no Growth is gone. As a whip 30,000, as a drill 45,000.
{
    foreach (i, form; [willImpale, willReap, willBore])
        foreach (stunned; [false, true])
        {
            auto w = lit(weapon, own);
            if (i)
                trigger(w, w.unit(one), i == 1 ? whip : drill, one);
            if (stunned)
                trigger(w, w.unit(one), pin, two);
            assert(current(w, w.unit(one), impale) == form, text(i, " ", current(w, w.unit(one), impale)));
            const hits = press(w, impale, 2);
            assert(hits == [times(w, i == 1 ? 30_000 : 45_000) * (stunned ? 2 : 1)], text(i, stunned, hits));
            assert(!has(w, one, own) && w.unit(one).powers[Power.growths].whole == 4);
        }
}

unittest // Whoever changes shape while it waits keeps it, in the new shape.
{
    auto w = lit(weapon, own);
    assert(current(w, w.unit(one), impale) == willImpale);
    trigger(w, w.unit(one), whip, one);
    assert(current(w, w.unit(one), impale) == willReap);
}

unittest // Crystal Rain: five shards of 8,000 for nothing.
{
    auto w = lit(caster, rain, 12);
    w.unit(one).uses[shard] = Stored(0, w.now);
    const hits = press(w, shard, 80);
    assert(hits.length == 5 && hits[0] == times(w, 8000), text(hits));
    assert(!has(w, one, rain) && w.unit(one).powers[Power.growths].whole == 4);
}

unittest // Rebirth: 30,000 and 25,000 for each of three Grafts, and they stay.
{
    auto w = lit(healer, rebirth);
    foreach (_; 0 .. 3)
        trigger(w, w.unit(one), graft, one);
    const got = healed(w, regrow);
    assert(got == times(w, 105_000), text(got));
    assert(w.unit(one).auras.any!(a => a.spell == graft && a.stacks == 3) && !has(w, one, rebirth));
}

unittest // Chambered: 35,000 without a wind-up, and 70,000 on a stunned enemy.
{
    foreach (stunned; [false, true])
    {
        auto w = lit(machine, chambered);
        if (stunned)
            trigger(w, w.unit(one), pin, two);
        const hits = press(w, bunker, 2);
        assert(hits == [times(w, 35_000) * (stunned ? 2 : 1)], text(hits));
    }
}

unittest // Zero Day: 68,000 for the Virus, which stays, and 32,000. Without a Virus only the second.
{
    foreach (infected; [true, false])
    {
        auto w = lit(hacker, zero, 12);
        if (infected)
            trigger(w, w.unit(one), virus, two);
        const hits = press(w, overload, 2);
        assert(hits == (infected ? [times(w, 68_000), times(w, 32_000)] : [times(w, 32_000)]), text(hits));
        assert(has(w, two, virus) == infected && !has(w, one, zero));
    }
}

unittest // Counter-hack: Flash once more, beside its own cooldown.
{
    auto w = lit(hacker, counter);
    w.unit(one).cooldowns ~= Cooldown(flash, w.now + fromMs(20_000));
    assert(whyNot(w, w.unit(one), current(w, w.unit(one), flash), one, false) == CastFailure.none);
    press(w, flash, 2, one);
    assert(!has(w, one, counter) && w.unit(two).auras.any!(a => a.spell == SpellId(391)));
    assert(whyNot(w, w.unit(one), current(w, w.unit(one), flash), one, false) != CastFailure.none);
}

unittest // Reversal: a Mend of 44,000 at once, and the Ward stays.
{
    auto w = lit(mender, reversal);
    trigger(w, w.unit(one), ward, one);
    const got = healed(w, mend);
    assert(got == times(w, 44_000), text(got));
    assert(has(w, one, ward) && !has(w, one, reversal));
}

unittest // Full Reflection: a Push of 40,000, and what the Shield has kept stays for the next one.
{
    auto w = lit(helper, reflection);
    trigger(w, w.unit(one), release, one);
    const hits = press(w, push, 2);
    assert(hits == [times(w, 40_000)], text(hits));
    assert(has(w, one, release) && !has(w, one, reflection));
}

unittest // Fifteen or twenty-five in a hundred for each first blow: 400 tries give 60 or 100, and three times 7.1 or 8.7 to each side.
{
    foreach (row; [[3, 53, 375, 15], [4, 65, 380, 25], [5, 94, 384, 25], [12, 163, 396, 15]])
    {
        int found;
        foreach (seed; 0 .. 400)
        {
            auto w = duel(ClassId(row[0]), seed + 1, ClassId(5));
            play(w, 30, use(one, row[1]), order(two, StopAttack()));
            found += has(w, one, SpellId(row[2]));
        }
        const wanted = row[3] * 4, far = row[3] > 15 ? 27 : 22;
        assert(found > wanted - far && found < wanted + far, text(row, found));
    }
}

unittest // When something of one's own hurts or heals: a fifth of the Grafts' ticks, 35 in a hundred of the Virus's and a quarter of the marks'.
{
    foreach (row; [[6, 108, 382, 20], [7, 117, 387, 35], [11, 129, 393, 25]])
    {
        int found;
        foreach (seed; 0 .. 400)
        {
            auto w = duel(ClassId(row[0]), seed + 1, ClassId(5));
            trigger(w, w.unit(one), SpellId(row[1]), row[0] == 6 ? one : two);
            play(w, row[0] == 6 ? 125 : 185, order(two, StopAttack()));
            found += has(w, one, SpellId(row[2]));
        }
        const wanted = row[3] * 4;
        assert(found > wanted - 29 && found < wanted + 29, text(row, found));
    }
}

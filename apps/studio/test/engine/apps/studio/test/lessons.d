/// The rule of the boss that learns, on the real rows: the numbers of PLANS.md, section 15, worked out by hand with a Force of 6, which is 4% more.
module engine.apps.studio.test.lessons;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.assets.content : Content;
import engine.game.auras : hasAura;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.lessons : learntBy;
import engine.game.step;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : canFind, filter;
import std.array : array;
import std.conv : text;
import std.math : abs;

private enum weapon = ClassId(3), machine = ClassId(5), narai = ClassId(13);
private enum first = UnitId(1), other = UnitId(2);
private enum uint slash = 53, rend = 54, impale = 55, crack = 229, boneHit = 237, strike = 94, shockPalm = 206, bunker = 213;
private enum blades = SpellId(304), whip = SpellId(305), fist = SpellId(307);

/// One blow, with everything ready and paid for. What else it sets off is not counted. As many steps as asked for go by.
private int blow(World w, uint spell, uint steps = 45, bool triggered = false)
{
    auto who = &w.unit(first);
    who.cooldowns = null;
    who.uses = null;
    who.globalCooldownEnds = w.now;
    who.auras = who.auras.filter!(a => !w.rules.spell(a.spell).charges).array;      // nothing that luck has lit up
    if (w.rules.class_(who.class_).power == Power.growths)
        who.powers[Power.growths].parts = 4 * powerUnit;
    who.powers[Power.heat].parts = 0;       // or a Strike would become another blow
    Command[] commands;
    if (triggered)
        trigger(w, *who, SpellId(spell), other);
    else
        commands = [use(first, spell), order(first, StopAttack())];
    int amount;
    foreach (hit; play(w, steps, commands))
        if (hit.spell == SpellId(spell) && hit.source == first && !hit.periodic)
            amount += hit.amount;
    return amount;
}

private int teeth(const World w, SpellId kind)
{
    const knows = learntBy(w, w.unit(other));
    assert(!knows || knows.spell == kind, text(knows ? knows.spell.value : 0));
    return knows ? knows.stacks : 0;
}

private void near(int amount, double hand, size_t line = __LINE__)
{
    assert(abs(amount - hand) <= 1, text("line ", line, ": ", amount, " and not ", hand));
}

private bool isOpen(const World w)
{
    return hasAura(w, w.unit(other), AuraKind.stun);
}

private void fill(World w, uint spell, int times = 4)
{
    foreach (_; 0 .. times)
        blow(w, spell);
}

unittest // The same again takes a fifth less for each tooth: 9,360, 7,488, 5,616, 3,744, and then 1,872.
{
    foreach (who; [weapon, machine])
    {
        auto w = duel(who, 1, narai);
        assert(w.unit(other).health == 1_800_000);
        foreach (i, hand; [9360, 7488, 5616, 3744, 1872])
        {
            near(blow(w, who == weapon ? slash : strike), hand);
            assert(teeth(w, who == weapon ? blades : fist) == (i < 4 ? i + 1 : 4));
        }
    }
}

unittest // Three of one kind and one of another leave one tooth of the other, and what was known before does full damage again.
{
    auto w = duel(weapon, 1, narai);
    fill(w, slash, 3);
    assert(teeth(w, blades) == 3);
    blow(w, crack, 45, true);       // the arms are blades now
    assert(teeth(w, whip) == 1 && !isOpen(w));
    near(blow(w, slash), 9360);
    assert(teeth(w, blades) == 1);
}

unittest // Twice within 0.7 s is one lesson.
{
    auto w = duel(weapon, 1, narai);
    blow(w, slash, 30, true);
    blow(w, slash, 45, true);
    assert(teeth(w, blades) == 1);
    blow(w, slash, 45, true);
    assert(teeth(w, blades) == 2);
}

unittest // After 9.9 s it knows, after 10 s it does not.
{
    auto w = duel(weapon, 1, narai);
    fill(w, slash, 2);
    trigger(w, w.unit(first), SpellId(slash), other);
    int waited;
    while (teeth(w, blades) < 3)
    {
        play(w, 1);
        assert(++waited < 60);
    }
    play(w, 593);
    assert(teeth(w, blades) == 3);
    play(w, 7);
    assert(teeth(w, blades) == 0);
    near(blow(w, slash), 9360);
}

unittest // A stun opens nothing before the ring is full, and holds it for 2.5 s when it is. Then nothing is left of the ring.
{
    auto w = duel(weapon, 1, narai);
    fill(w, slash, 3);
    trigger(w, w.unit(first), SpellId(boneHit), other);
    assert(teeth(w, blades) == 3 && !isOpen(w));
    fill(w, slash, 1);
    assert(teeth(w, blades) == 4);
    trigger(w, w.unit(first), SpellId(boneHit), other);
    assert(teeth(w, blades) == 0 && isOpen(w));
    play(w, 149);
    assert(isOpen(w));
    play(w, 2);
    assert(!isOpen(w));
}

unittest // Any other kind breaks a full ring for 1.5 s, and teaches nothing.
{
    auto w = duel(weapon, 1, narai);
    fill(w, slash);
    trigger(w, w.unit(first), SpellId(crack), other);
    int waited;
    while (!isOpen(w))
    {
        play(w, 1);
        assert(++waited < 30);
    }
    assert(teeth(w, whip) == 0);
    play(w, 89);
    assert(isOpen(w));
    play(w, 2);
    assert(!isOpen(w));
}

unittest // Impale, 46,800: half of it while it is closed, a tenth into its own full ring, and twice as much into the opening.
{
    enum whole = 130;
    {
        auto w = duel(weapon, 1, narai);
        near(blow(w, impale, whole), 23_400);
    }
    foreach (open; [false, true])
    {
        auto w = duel(weapon, 1, narai);
        fill(w, slash);
        if (open)
            trigger(w, w.unit(first), SpellId(boneHit), other);
        near(blow(w, impale, whole), open ? 93_600 : 4680);
    }
}

unittest // Pile Bunker, 36,400: 18,200 closed, 3,640 into the full ring, 72,800 after a Shock Palm.
{
    enum whole = 90;
    {
        auto w = duel(machine, 1, narai);
        near(blow(w, bunker, whole), 18_200);
    }
    foreach (open; [false, true])
    {
        auto w = duel(machine, 1, narai);
        fill(w, strike);
        if (open)
            trigger(w, w.unit(first), SpellId(shockPalm), other);
        near(blow(w, bunker, whole), open ? 72_800 : 3640);
    }
}

unittest // Bleeding neither teaches nor is held back.
{
    int[] bleeds(ClassId on)
    {
        auto w = duel(weapon, 1, on);
        if (on == narai)
            fill(w, slash);
        trigger(w, w.unit(first), SpellId(rend), other);
        const before = on == narai ? 4 : 0;
        const hits = play(w, 420);
        assert(teeth(w, blades) == before);
        return hits.filter!(hit => hit.periodic && hit.spell == SpellId(rend)).array.toAmounts;
    }
    const learns = bleeds(narai), free = bleeds(ClassId(4));
    assert(learns.length > 1 && learns == free, text(learns, free));
}

private int[] toAmounts(const Damaged[] hits)
{
    int[] amounts;
    foreach (ref hit; hits)
        amounts ~= hit.amount;
    return amounts;
}

unittest // Nothing of this is in a fight between people: five Slashes are five times the same.
{
    auto w = duel(weapon, 1, ClassId(4));
    foreach (_; 0 .. 5)
        near(blow(w, slash), 9360);
    foreach (ref unit; w.units)
        assert(!learntBy(w, unit));
}

unittest // Every ability of our classes that hurts has one kind, or stands in the list without one. Of those that do not hurt, only Pin has a kind.
{
    const w = duel(weapon);
    const names = Content.named("../..", "free").namesIn("spells");
    foreach (i, ref spell; w.rules.tables.spells)
    {
        if (spell.id.value < 53 || spell.id.value >= 301)
            continue;       // WoW's own, for testing the rules, and what a creature does
        size_t rows, kinds;
        foreach (ref row; w.rules.tables.spellKinds)
            if (row.spell == spell.id)
            {
                rows++;
                kinds += row.kind.value > 0;
            }
        bool hurts;
        foreach (ref effect; w.rules.effectsOf(spell.id))
            hurts |= effect.targets.shape != Shape.caster && (effect.kind == EffectKind.schoolDamage || effect.kind == EffectKind.weaponDamage || effect.kind == EffectKind.bleedOut || effect.aura == AuraKind.periodicDamage);
        assert(hurts ? rows == 1 : rows == kinds && rows == (names[i] == "living_weapon_pin"), names[i]);
    }
}

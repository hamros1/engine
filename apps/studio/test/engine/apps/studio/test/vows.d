/// The four vows, Release and what comes after it, on the real rows. Worked out by hand.
module engine.apps.studio.test.vows;

import engine.apps.studio.test.livingweapon : duel, order, play;
import engine.core.flags : Flags;
import engine.core.math : Vec3;
import engine.game.auras : hasAura, removeAuras;
import engine.game.cast_ : cooldownEnds, whyNot;
import engine.game.control : Button, MoveInput;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.modifiers : damageDoneFactor, healingDoneFactor;
import engine.game.powers : gain;
import engine.game.space : limitsOf;
import engine.game.step : ChooseTalent, Command, step, StopAttack, UseSpell;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, canFind, find;
import std.conv : text;
import std.math : isClose;

private enum one = UnitId(1), two = UnitId(2);
private enum slash = SpellId(53), harden = SpellId(62), dash = SpellId(70);
private enum rooted = SpellId(190), open_ = SpellId(191), late = SpellId(192), kept = SpellId(193), blood = SpellId(194), release = SpellId(195), spent = SpellId(196);

package TalentId vowOf(const World w, SpellId spell)
{
    return w.rules.tables.talents.find!(row => row.spell == spell)[0].id;
}

private Command swear(const World w, SpellId vow, UnitId who = one)
{
    return order(who, ChooseTalent(vowOf(w, vow)));
}

private World sworn(SpellId vow, uint class_ = 3)
{
    auto w = duel(ClassId(class_));
    step(w, [swear(w, vow)]);
    assert(w.unit(one).auras.any!(a => a.spell == vow));
    return w;
}

private bool has(const World w, UnitId who, SpellId spell)
{
    return w.unit(who).auras.any!(a => a.spell == spell);
}

private E[] eventsOf(E)(World world)
{
    import std.sumtype : match;
    E[] found;
    foreach (ref event; world.events)
        event.match!((ref E it) { found ~= it; }, (ref _) {});
    return found;
}

private Command use(UnitId who, SpellId spell)
{
    return order(who, UseSpell(spell, who == one ? two : one));
}

private Schools physical()
{
    Schools schools;
    schools.add(School.physical);
    return schools;
}

private UseSpell dashes()
{
    return UseSpell(dash, UnitId.init, 1, 0, MoveInput(0, Flags!Button(Button.left), 0));
}

unittest // Any class can swear any one of the four. One is enough, and it is for good.
{
    foreach (class_; [3, 4, 5, 6, 7, 8, 9, 10, 11, 12])
        foreach (vow; [rooted, open_, late, blood])
        {
            auto w = sworn(vow, class_);
            step(w, [swear(w, vow == rooted ? blood : rooted)]);
            assert(w.unit(one).talents == [vowOf(w, vow)] && !w.unit(one).planned.length, text(class_, " ", vow.value));
        }
}

unittest // Too late for whoever has used an ability, or has been hit. Standing around does not matter.
{
    foreach (mode; ["waited", "struck", "was hit", "dashed", "casts"])
    {
        auto w = duel(ClassId(3));
        if (mode == "waited")
            play(w, 600);
        if (mode == "struck")
            play(w, 1, use(one, slash));
        if (mode == "was hit")
            trigger(w, w.unit(two), slash, one);
        if (mode == "casts")
        {
            w.unit(one).powers[Power.growths].parts = 4 * powerUnit;
            step(w, [use(one, SpellId(55))]);
            assert(w.unit(one).isCasting);
        }
        if (mode == "dashed")
            step(w, [order(one, dashes)]);
        step(w, [swear(w, rooted)]);
        assert(has(w, one, rooted) == (mode == "waited"), mode);
    }
}

unittest // Rooted Vow: 15% more of both, and never a Dash. Lunge still goes.
{
    auto w = sworn(rooted);
    assert(isClose(damageDoneFactor(w.rules, w.unit(one), physical), 1.04 * 1.15) && isClose(healingDoneFactor(w.rules, w.unit(one)), 1.04 * 1.15));
    step(w, [order(one, dashes), order(two, dashes)]);
    assert(!w.unit(one).body_.travel.remaining && w.unit(two).body_.travel.remaining > 0);
    assert(eventsOf!CastFailed(w)[0].reason == CastFailure.forbidden);
}

unittest // Open Vow: Harden's cooldown and the time to the next stored Shard are a tenth shorter.
{
    auto w = sworn(open_, 4);
    const ordinary = duel(ClassId(4)).rules.spell(harden).cooldownMs;
    w.unit(one).powers[Power.growths].parts = 3 * powerUnit;
    step(w, [use(one, harden)]);
    assert(cooldownEnds(w.unit(one), w.rules.spell(harden)) - w.now == typeof(w.now - w.now)(ordinary * 9 / 10 * 60 / 1000));
    const shard = w.rules.tables.spells.find!(row => row.maxUses == 3)[0];
    import engine.game.uses : spendUse;
    spendUse(w, w.unit(one), shard);
    assert(w.unit(one).uses[shard.id].next - w.now == typeof(w.now - w.now)(shard.rechargeMs * 9 / 10 * 60 / 1000));
    assert(hasAura(w, w.unit(one), AuraKind.revealed) && !hasAura(w, w.unit(two), AuraKind.revealed));
}

unittest // Late Vow: a tenth less until step 1800, 15% more from then on, for damage only.
{
    auto w = sworn(late);
    while (w.now.number < 1799)
        step(w, null);
    assert(isClose(damageDoneFactor(w.rules, w.unit(one), physical), 1.04 * 0.9) && isClose(healingDoneFactor(w.rules, w.unit(one)), 1.04));
    step(w, null);
    assert(isClose(damageDoneFactor(w.rules, w.unit(one), physical), 1.04 * 1.15) && !has(w, one, late) && has(w, one, kept));
    assert(isClose(healingDoneFactor(w.rules, w.unit(one)), 1.04));

    auto after = duel(ClassId(3));      // too late for this one, and in time for another
    while (after.now.number < 1800)
        step(after, null);
    step(after, [swear(after, late)]);
    assert(!has(after, one, kept) && !has(after, one, late) && !after.unit(one).planned.length);
    step(after, [swear(after, rooted)]);
    assert(has(after, one, rooted));
}

unittest // Blood Vow: Dash costs 9,600 of 480,000 and Rend nothing. The last point of health stays. Strain comes 24% faster instead of 6% slower.
{
    auto w = sworn(blood);
    assert(w.unit(one).stat(Stat.powerBonus) == 24);
    step(w, [order(one, dashes)]);
    assert(w.unit(one).health == 480_000 - 9600 && w.unit(one).body_.travel.remaining > 0);

    auto free = sworn(blood);
    play(free, 1, use(one, SpellId(54)), order(one, StopAttack()));
    assert(free.unit(one).health == 480_000);
    const before = free.unit(one).powers[Power.strain].parts;
    gain(free, free.unit(one), Power.strain, 10);
    assert(isClose((free.unit(one).powers[Power.strain].parts - before) / double(powerUnit), 12.4, 1e-4));

    auto dying = sworn(blood);
    dying.unit(one).health = 500;
    step(dying, [order(one, dashes)]);
    assert(dying.unit(one).health == 1 && dying.unit(one).alive);
}

unittest // Release: only at half health, once, for eight seconds, and then six seconds of weakness. By hand for the living weapon's caster.
{
    auto w = duel(ClassId(4));
    auto unit() => &w.unit(one);
    step(w, [use(one, release)]);
    assert(eventsOf!CastFailed(w)[0].reason == CastFailure.tooHealthy && !has(w, one, release));
    unit.health = 225_000;          // exactly half
    const ran = limitsOf(w, *unit).forward;
    step(w, [use(one, release)]);
    assert(has(w, one, release) && isClose(damageDoneFactor(w.rules, *unit, physical), 1.04 * 1.2) && isClose(healingDoneFactor(w.rules, *unit), 1.04 * 1.2));
    assert(isClose(ran, 0.98, 1e-6) && isClose(limitsOf(w, *unit).forward, 1.13, 1e-6) && unit.stat(Stat.powerBonus) == 94, text(ran, " ", limitsOf(w, *unit).forward, " ", unit.stat(Stat.powerBonus)));
    assert(unit.globalCooldownEnds <= w.now);
    play(w, 479);
    assert(has(w, one, release) && !has(w, one, spent));
    play(w, 1);
    assert(!has(w, one, release) && has(w, one, spent));
    assert(isClose(damageDoneFactor(w.rules, *unit, physical), 1.04 * 0.7) && isClose(limitsOf(w, *unit).forward, 0.78, 1e-6));
    const before = unit.powers[Power.strain].parts;
    gain(w, *unit, Power.strain, 10);
    assert(unit.powers[Power.strain].parts == before);
    play(w, 359);
    assert(has(w, one, spent));
    play(w, 1);
    assert(!has(w, one, spent) && isClose(damageDoneFactor(w.rules, *unit, physical), 1.04));
    unit.health = 1000;
    step(w, [use(one, release)]);
    assert(eventsOf!CastFailed(w)[0].reason == CastFailure.usedUp && !w.unit(one).queued.spell);
}

unittest // The support's Ghost under the Blood Vow costs 2% of its health once, for leaving and coming back. Release costs nothing, and is not what Glitch jams.
{
    auto w = sworn(blood, 12);
    const whole = w.unit(one).health, cost = whole / 50;
    const id = w.rules.tables.spells.find!(row => row.id.value && w.rules.zonesOf(row.id).any!(z => z.returns > 0))[0].id;
    step(w, [order(one, UseSpell(id, one))]);
    assert(w.unit(one).health == whole - cost && w.unit(one).lastUsed == id);
    play(w, 60);
    step(w, [order(one, UseSpell(id, one))]);
    assert(eventsOf!CastLaunched(w).length == 1 && w.unit(one).health == whole - cost);
    w.unit(one).health = 100_000;
    step(w, [use(one, release)]);
    assert(has(w, one, release) && w.unit(one).health == 100_000 && w.unit(one).lastUsed == id);
}

unittest // It does not free from a stun, cannot be pressed in one, and nobody can take it back.
{
    auto w = duel(ClassId(4));
    w.unit(one).health = 100_000;
    trigger(w, w.unit(two), SpellId(61), one);
    assert(whyNot(w, w.unit(one), release, one, false) == CastFailure.stunned);
    removeAuras(w, w.unit(one), AuraEnd.removed, (const ref a) => a.spell == SpellId(61));
    step(w, [use(one, release)]);
    trigger(w, w.unit(two), SpellId(61), one);
    assert(has(w, one, release) && hasAura(w, w.unit(one), AuraKind.stun));
    import engine.game.step : CancelAura;
    step(w, [order(one, CancelAura(release))]);
    assert(has(w, one, release));
}

unittest // Every class that is played has it but the three melees and the casters of the psychic, the curse user and the machine, which got fewer buttons on 22 and 23 December 2026.
{
    auto w = duel(ClassId(3));
    foreach (ref class_; w.rules.tables.classes)
        assert(class_.id.value < 3 || w.rules.tables.creatures.canFind!(row => row.class_ == class_.id) || ![ClassId(3), ClassId(5), ClassId(7), ClassId(8), ClassId(9), ClassId(10)].canFind(class_.id) == w.rules.tables.classSpells.canFind!(row => row.class_ == class_.id && row.spell == release), text(class_.id.value));
}

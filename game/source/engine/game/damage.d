/// From an amount to lost health.
module engine.game.damage;

import engine.core.time : fromMs, Ticks, toMs;
import engine.game.auras : breakAuras, removeAura, removeAuras;
import engine.game.bareness : feelBare;
import engine.game.candle : burnsOn, relight;
import engine.game.cast_ : stopCast;
import engine.game.combat : enterCombat, leaveCombat;
import engine.game.defs;
import engine.game.events;
import engine.game.hit : isImmune;
import engine.game.powers : gainFromLoss;
import engine.game.lessons : learn, through, whole;
import engine.game.modifiers : damageTakenFactor, modified;
import engine.game.unit;
import engine.game.wards : answerHit, fendsOff, payLeech, saved, sheltered, store, thornsOf;
import engine.game.world : World;
import std.algorithm : canFind, max, min;

struct Hit
{
    UnitId source, target;
    SpellId spell;          /// none for an auto attack
    Schools schools;
    Defense defense;
    Outcome outcome;
    bool periodic;
    bool ignoresArmour;
    double amount = 0;      /// with everything that the source adds
    double critBonus = 1;   /// times what a critical hit normally adds
    Hand hand;              /// for an auto attack
    bool measured;          /// worked out of a blow that has landed, where the distance has counted already
}

/// What the target's defences leave of it. Changes nothing.
int resolve(const World world, const ref Hit hit) @safe
{
    const rules = world.rules.combat;
    const target = world.unit(hit.target);
    import engine.game.nearness : nearnessFactor;
    double amount = hit.amount * (hit.measured ? 1 : nearnessFactor(world, hit.source, target)) * damageTakenFactor(world.rules, target, hit.schools);
    if (hit.schools == Schools(School.physical) && !hit.ignoresArmour)
    {
        const armour = target.stat(Stat.armour);
        amount *= 1 - min(rules.armourMax, armour / (armour + rules.armourConstant));
    }
    const resilience = target.stat(Stat.resilience);
    if (hit.outcome == Outcome.critical)
    {
        const own = hit.spell ? world.rules.spell(hit.spell).openFactor : 0;
        const factor = own ? own : rules.earnedCritFactor ? rules.earnedCritFactor : hit.defense == Defense.magic ? rules.spellCritFactor : rules.meleeCritFactor;
        amount *= 1 + (factor - 1) * hit.critBonus;
        amount *= 1 - min(rules.resilienceCritDamageMax, resilience * rules.resilienceCritDamage) / 100;
    }
    amount *= 1 - min(100, resilience * rules.resilienceDamage) / 100;
    amount *= 1 - sheltered(world, hit.source, target);
    amount = amount * through(world, target, hit) / whole;
    return cast(int) max(0, amount);
}

struct DamageResult
{
    bool landed;
    int lost, absorbed;
}

DamageResult apply(World world, Hit hit) @safe
{
    auto target = &world.unit(hit.target);
    if (!target.alive)
        return DamageResult.init;
    enterCombat(world, hit.source, hit.target);
    if (isImmune(world, *target, hit.schools))
    {
        world.emit(Damaged(hit.source, hit.target, hit.spell, hit.schools, Outcome.immune, hit.periodic, 0, 0, 0, hit.hand));
        return DamageResult.init;
    }

    import engine.game.sharing : shareFate, shareOut;
    const full = resolve(world, hit);
    SpellId[] back = thornsOf(world, *target, hit);     // before this blow can break what they grow from
    const fended = full > 0 && fendsOff(world, *target, full);
    const absorbed = fended ? full : absorb(world, *target, hit, full, back);
    const shared_ = shareOut(world, *target, hit, full - absorbed);        // after the shields, as WoW splits damage
    const lost = min(full - absorbed - shared_, target.health);
    feelBare(world, *target, hit, lost, back);
    target.health -= lost;
    world.emit(Damaged(hit.source, hit.target, hit.spell, hit.schools, hit.outcome, hit.periodic, lost, absorbed,
        full - absorbed - shared_ - lost, hit.hand));
    if (lost + absorbed > 0 && hit.source)          // also from what somebody has left behind
        gainFromLoss(world, world.unit(hit.source), *target, lost, absorbed, hit.spell);
    scope (success)
        strikeBack(world, *target, hit, back);
    if (lost > 0)
        shareFate(world, *target, hit, lost);
    if (lost > 0 && !hit.periodic)
        payLeech(world, *target, hit, lost);
    if (lost > 0 && !hit.periodic && hit.spell && world.exists(hit.source))
    {
        import engine.game.burning : feed;
        feed(world, world.unit(hit.source), hit.spell);
    }
    if (target.health == 0 && !saved(world, *target) && !burnsOn(world, *target, hit.source))
    {
        fall(world, *target, hit.source);
        return DamageResult(true, lost, absorbed);
    }
    if (full > 0)
        breakAuras(world, *target, AuraBreak.damage);
    if (lost + absorbed > 0)
    {
        import engine.game.kindstops : strike;
        strike(world, *target, hit);
        learn(world, *target, hit);
    }
    if (lost + absorbed > 0 && !hit.periodic && world.exists(hit.source) && world.unit(hit.source).side != target.side)
    {
        import engine.game.procs : runStruckProcs;
        runStruckProcs(world, *target);
    }
    if (lost > 0 && !hit.periodic)
    {
        import engine.game.snapping : snap;
        snap(world, *target, lost);
    }
    if (lost > 0 && !hit.periodic)
        answerHit(world, *target, hit, lost);
    if (lost > 0)
    {
        wearOutAuras(world, *target, lost);
        if (!hit.periodic)
            pushBack(world, *target, hit.source);
    }
    return DamageResult(true, lost, absorbed);
}

/// What ticks is on the unit already, so no side counts for it.
private bool comesFromFront(const World world, const ref Unit target, const ref Hit hit) @safe
{
    import engine.game.space : faces;
    return !hit.periodic && world.exists(hit.source) && faces(target, world.unit(hit.source), world.rules.combat.castArc);
}

/// The oldest shield goes first.
private int absorb(World world, ref Unit target, const ref Hit hit, int amount, ref SpellId[] back) @safe
{
    const schools = hit.schools, inFront = comesFromFront(world, target, hit);
    static struct Taken { UnitId caster; SpellId shield; int amount; }
    int absorbed;
    Taken[] taken;
    uint[] empty;
    foreach (ref aura; target.auras)
        foreach (ref effect; aura.effects)
        {
            const def = world.rules.effect(effect.def);
            if (def.aura != AuraKind.absorb || !def.schools.hasAny(schools) || absorbed == amount || def.frontOnly && !inFront)
                continue;
            const part = min(amount - absorbed, cast(int) effect.amount);
            absorbed += part;
            if (part)
                taken ~= Taken(aura.caster, aura.spell, part);
            if (part && def.triggerSpell)
                back ~= def.triggerSpell;
            if (part && !hit.periodic && world.now - (aura.ends - aura.length) <= fromMs(def.catchMs) && def.catchMs)
                readyAgain(world, aura.caster, aura.spell);
            effect.amount -= part;
            if (effect.amount < 1)
                empty ~= aura.id;
        }
    foreach (ref one; taken)            // what stores it may be the shield itself
        store(world, target, one.caster, one.shield, one.amount);
    foreach (id; empty)
        removeAura(world, target, id, AuraEnd.broken);
    return absorbed;
}

/// Put up in the last moment, a shield costs no time.
private void readyAgain(World world, UnitId caster, SpellId shield) @safe
{
    import engine.game.forms : cooldownKey;
    if (!world.exists(caster))
        return;
    foreach (ref entry; world.unit(caster).cooldowns)
        if (entry.spell == cooldownKey(world.rules.spell(shield)))
            entry.ends = world.now;
}

/// A shield answers each direct hit, but never the answer of another shield, or two of them would go on for ever.
private void strikeBack(World world, ref Unit unit, const ref Hit hit, const SpellId[] back) @safe
{
    import engine.game.launch : trigger;
    if (!back.length || !unit.alive || hit.periodic || !world.exists(hit.source) || !world.unit(hit.source).alive
        || world.rules.tables.effects.canFind!((ref row) => (row.aura == AuraKind.absorb || row.aura == AuraKind.strikesBack) && row.triggerSpell && row.triggerSpell == hit.spell))
        return;
    foreach (spell; back)
        trigger(world, unit, spell, hit.source);
}

private void wearOutAuras(World world, ref Unit target, int lost) @safe
{
    uint[] broken;
    foreach (ref aura; target.auras)
    {
        if (aura.breakDamage == 0)
            continue;
        aura.breakDamage -= lost;
        if (aura.breakDamage <= 0)
            broken ~= aura.id;
    }
    foreach (id; broken)
        removeAura(world, target, id, AuraEnd.broken);
}

private void pushBack(World world, ref Unit target, UnitId source) @safe
{
    if (!target.isCasting)
        return;
    const spell = world.rules.spell(target.cast_.spell);
    if (spell.castBreaks.has(CastBreak.damage))
        return stopCast(world, target, source);
    const rules = world.rules.combat;
    if (!spell.castBreaks.has(CastBreak.damageDelays) || target.cast_.delays >= rules.pushbackTimes)
        return;
    const full = fromMs(cast(uint) max(0, modified(world.rules, target, spell, SpellProperty.pushback, rules.pushbackMs)));
    const room = world.now + target.cast_.length - target.cast_.ends;       // it never takes longer than from its beginning
    const delay = min(full.count, room.count);
    if (full.count == 0)
        return;
    target.cast_.delays++;
    if (delay <= 0)
        return;
    target.cast_.ends = target.cast_.ends + Ticks(delay);
    world.emit(CastDelayed(target.id, spell.id, toMs(Ticks(delay))));
}

/// Out of the fight, dead or not: whoever still has health has yielded, and where one yields that is everybody.
package void fall(World world, ref Unit unit, UnitId killer) @safe
{
    import engine.game.rounds : modeOf;
    import engine.game.spread : spread;
    unit.alive = false;
    if (!unit.health && modeOf(world).yields)
    {
        unit.health = 1;
        unit.yielded = Yielded.beaten;
    }
    unit.pendingForce = PendingForce.init;
    unit.thrown = Thrown.init;
    unit.forgetJump();
    if (auto row = world.rules.secondary(unit.class_))
        unit.powers[row.power] = PowerPool.init;
    if (unit.body_.travel.remaining)
    {
        import engine.game.travel : endTravel;
        endTravel(unit.body_);
    }
    spread(world, unit);
    if (unit.isCasting)
        stopCast(world, unit, killer);
    removeAuras(world, unit, AuraEnd.died, (const ref aura) => !world.rules.isPassive(aura.spell));
    leaveCombat(world, unit);
    unit.waitingStop = WaitingStop.init;
    unit.queued = Cast.init;
    unit.attacking = UnitId.init;
    unit.comboPoints = 0;
    unit.body_.direction = typeof(unit.body_.direction).init;
    foreach (ref other; world.units)
    {
        if (other.attacking == unit.id)
            other.attacking = UnitId.init;
        if (other.comboTarget == unit.id)
        {
            other.comboTarget = UnitId.init;
            other.comboPoints = 0;
        }
    }
    relight(world, unit);
    world.emit(UnitDied(unit.id, killer));
}

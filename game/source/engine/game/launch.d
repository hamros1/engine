/// From leaving the caster to reaching the targets.
module engine.game.launch;

import engine.core.random : Random;
import engine.core.time : fromMs, Tick, Ticks, ticksPerSecond;
import engine.game.auras : applyAura, durationMs, stateOf, useCharges;
import engine.game.combat : enterCombat;
import engine.game.defs;
import engine.game.effects : run;
import engine.game.events;
import engine.game.hit : isImmune, rollSpell;
import engine.game.modifiers : criticalDamageFactor, damageDoneFactor, modified;
import engine.game.powers : costOf, gain, spend;
import engine.game.procs : runHandProcs, runSpellProcs;
import engine.game.rules : Rules;
import engine.game.space : distance, isClear, mayAttack;
import engine.game.unit;
import engine.game.world : Impact, Projectile, World;
import std.algorithm : filter, max;
import std.array : array;
import std.math : ceil, floor;

/// Also updates the client's attack selection once a launch is confirmed.
void attackOnLaunch(ref Unit caster, const ref SpellDef spell, UnitId target) @safe
{
    if (spell.flags.has(SpellFlag.stopsAttack))
        caster.attacking = UnitId.init;
    else if (spell.flags.has(SpellFlag.startsAttack) && !caster.attacking)
        caster.attacking = target;
}

/// The caster pays, and the spell goes off.
void launch(World world, ref Unit caster, SpellId id, UnitId target, uint request = 0, const uint[] bonuses = null) @safe
{
    const spell = world.rules.spell(id);
    const cost = costOf(world, caster, spell);
    const points = spell.flags.has(SpellFlag.finisher) ? caster.comboPoints : ubyte(0);
    spend(world, caster, spell.power, cost);
    import engine.game.uses : spendUse;
    spendUse(world, caster, spell);
    startCooldown(world, caster, spell);
    attackOnLaunch(caster, spell, target);
    world.emit(CastLaunched(caster.id, id, target, request));

    auto shots = aim(world, caster, spell, target, points);
    useCharges(world, caster, spell);
    if (bonuses.length)
    {
        import engine.game.auras : removeAuras;
        import std.algorithm : canFind;
        removeAuras(world, caster, AuraEnd.removed, (const ref aura) => bonuses.canFind(aura.series));
    }
    bool anyLanded;
    foreach (ref shot; shots)
        anyLanded |= shot.impact.outcome.landed;
    if (anyLanded && points)
        clearComboPoints(world, caster);
    if (!anyLanded && spell.flags.has(SpellFlag.refundOnMiss))
        gain(world, caster, spell.power, cast(int)(cost * world.rules.combat.refundShare));
    send(world, spell, shots, false);
}

/// A spell that something else sets off: no cost, no cooldown.
void trigger(World world, ref Unit caster, SpellId id, UnitId target) @safe
{
    const spell = world.rules.spell(id);
    send(world, spell, aim(world, caster, spell, target, 0), true);
}

void updateProjectiles(World world) @safe
{
    const now = world.now;
    auto arrived = world.projectiles.filter!(p => p.arrives <= now).array;
    world.projectiles = world.projectiles.filter!(p => p.arrives > now).array;
    foreach (ref shot; arrived)
        land(world, shot, false);
}

private void startCooldown(World world, ref Unit caster, const ref SpellDef spell) @safe
{
    const now = world.now;
    caster.cooldowns = caster.cooldowns.filter!(entry => entry.ends > now).array;
    const own = cast(uint) max(0, modified(world.rules, caster, spell, SpellProperty.cooldown, spell.cooldownMs));
    if (own)
        caster.cooldowns ~= Cooldown(spell.id, now + fromMs(own));
}

private void clearComboPoints(World world, ref Unit caster) @safe
{
    caster.comboPoints = 0;
    world.emit(ComboPointsChanged(caster.id, caster.comboTarget, 0));
}

/// One shot for each unit that the spell touches, with the dice already rolled.
private Projectile[] aim(World world, const ref Unit caster, const ref SpellDef spell, UnitId target,
    ubyte points) @safe
{
    Projectile[] shots;
    foreach (ref unit; world.units)
    {
        if (!touches(world, caster, spell, target, unit))
            continue;
        Impact impact = {comboPoints: points};
        if (unit.id != caster.id)
            impact.outcome = rollSpell(world, caster, unit, spell);
        const state = stateOf(world, caster, unit, spell);
        impact.critBonus = modified(world.rules, caster, spell, SpellProperty.critBonus, 100) / 100;
        foreach (ref effect; world.rules.effectsOf(spell.id))
        {
            auto amount = amountOf(world, caster, spell, effect, points, state);
            // Snapshot at launch. A critical hit does not change a bleed or a slow that it applies.
            if (impact.outcome == Outcome.critical && (effect.kind == EffectKind.schoolDamage || effect.kind == EffectKind.weaponDamage))
                amount *= criticalDamageFactor(world.rules, caster, spell.schools);
            impact.amounts ~= amount;
        }
        shots ~= Projectile(caster.id, unit.id, spell.id, impact);
    }
    return shots;
}

private bool touches(const World world, const ref Unit caster, const ref SpellDef spell, UnitId target,
    const ref Unit unit) @safe
{
    foreach (ref effect; world.rules.effectsOf(spell.id))
        if (reaches(world, effect, caster, target, unit))
            return true;
    return false;
}

private bool reaches(const World world, const ref SpellEffectDef effect, const ref Unit caster, UnitId target,
    const ref Unit unit) @safe
{
    final switch (effect.targets.shape)
    {
        case Shape.caster:
            return unit.id == caster.id;
        case Shape.target:
            return unit.id == target && mayAttack(caster, unit);
        case Shape.circle:
            return mayAttack(caster, unit) && distance(caster, unit) <= effect.targets.radius
                && isClear(world, caster, unit);
    }
}

/// Time for a projectile between distinct units, measured at launch.
Ticks flightTime(const World world, const ref SpellDef spell, UnitId caster, UnitId target) @safe
{
    const yards = max(distance(world.unit(caster), world.unit(target)), world.rules.combat.projectileDistanceMin);
    return Ticks(cast(long) ceil(yards / spell.projectileSpeed * ticksPerSecond));
}

private void send(World world, const ref SpellDef spell, Projectile[] shots, bool triggered) @safe
{
    foreach (ref shot; shots)
    {
        if (spell.projectileSpeed == 0 || shot.caster == shot.target)
        {
            land(world, shot, triggered);
            continue;
        }
        shot.arrives = world.now + flightTime(world, spell, shot.caster, shot.target);
        world.projectiles ~= shot;
    }
}

private void land(World world, ref Projectile shot, bool triggered) @safe
{
    auto caster = &world.units[shot.caster.value - 1];
    auto target = &world.units[shot.target.value - 1];
    if (!target.alive)
        return;
    const spell = world.rules.spell(shot.spell);
    const hostile = caster.side != target.side;
    if (hostile && shot.impact.outcome.landed && isImmune(world, *target, spell.schools))
        shot.impact.outcome = Outcome.immune;
    if (hostile)
        enterCombat(world, caster.id, target.id);
    world.emit(SpellLanded(caster.id, target.id, spell.id, shot.impact.outcome, shot.impact.comboPoints, triggered));
    if (!shot.impact.outcome.landed)
        return;

    if (hostile)
        runSpellProcs(world, *caster, target.id, spell, shot.impact.comboPoints, triggered, true);
    AuraEffect[] auraEffects;
    foreach (i, ref effect; world.rules.effectsOf(spell.id))
    {
        const own = effect.targets.shape == Shape.caster;
        if (own != (caster.id == target.id) || !target.alive)
            continue;
        if (effect.kind == EffectKind.restoreUse || effect.kind == EffectKind.resetCooldown && effect.atMaxStacks)
            continue; // dispatched by a tick or a change of stack count
        if (effect.kind == EffectKind.applyAura)
            auraEffects ~= AuraEffect(effect.id, shot.impact.amounts[i]);
        else
            run(world, *caster, *target, spell, effect, shot.impact, shot.impact.amounts[i]);
    }
    if (auraEffects.length && target.alive)
        applyAura(world, caster.id, *target, spell, auraEffects, shot.impact.comboPoints);
    runSpellProcs(world, *caster, target.id, spell, shot.impact.comboPoints, triggered);
    if (!triggered && hostile && spell.defense == Defense.melee)
        runHandProcs(world, *caster, target.id, Hand.main);
}

/// The amount with everything that the caster adds. What the target takes off comes later.
private double amountOf(World world, const ref Unit caster, const ref SpellDef spell, const ref SpellEffectDef effect,
    ubyte points, TargetState state) @safe
{
    const rules = world.rules;
    const levels = max(0, (spell.maxLevel && caster.level > spell.maxLevel ? spell.maxLevel : caster.level) - spell.baseLevel);
    const attackPower = caster.stat(Stat.attackPower);
    const periods = effect.periodMs ? durationMs(spell, points) / effect.periodMs : 1;
    const spread = effect.spreadsAttackPower ? periods : 1;
    const fixed = floor(effect.perLevel * levels) + effect.perComboPoint * points
        + spellPowerShare(rules, caster, spell, effect) * caster.stat(Stat.spellPower)
        + effect.attackPowerShare * attackPower;
    double amount = fixed + between(world.random,
        effect.min + attackPower * points * effect.attackPowerPerComboMin / spread,
        effect.max + attackPower * points * effect.attackPowerPerComboMax / spread);

    const periodic = effect.aura == AuraKind.periodicDamage;
    if (effect.kind == EffectKind.weaponDamage)
        amount += weaponDamage(world, caster, Hand.main, true);
    else if (effect.kind != EffectKind.schoolDamage && !periodic)
        return amount;
    amount *= damageDoneFactor(rules, caster, spell.schools);
    return modified(rules, caster, spell, periodic ? SpellProperty.periodicDamage : SpellProperty.damage, amount, state);
}

private double spellPowerShare(const Rules rules, const ref Unit caster, const ref SpellDef spell,
    const ref SpellEffectDef effect) @safe
{
    if (effect.kind != EffectKind.schoolDamage || effect.spellPowerShare == 0)
        return effect.spellPowerShare;
    return modified(rules, caster, spell, SpellProperty.spellPowerShare, effect.spellPowerShare);
}

double weaponDamage(World world, const ref Unit unit, Hand hand, bool normalized) @safe
{
    const weapon = world.rules.weapon(unit.class_, hand);
    if (weapon.length == 0)
        return 0;
    const speedMs = normalized ? weapon[0].normalizedSpeedMs : weapon[0].speedMs;
    const rules = world.rules.combat;
    return between(world.random, weapon[0].damageMin, weapon[0].damageMax)
        + unit.stat(Stat.attackPower) / rules.attackPowerPerDps * speedMs / 1000;
}

/// Between whole numbers, every whole number from low to high is equally likely.
private double between(ref Random random, double low, double high) @safe
{
    if (high <= low)
        return low;
    const share = random.next() / 4_294_967_296.0;
    return low + floor((high - low + 1) * share);
}

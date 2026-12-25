/// From leaving the caster to reaching the targets.
module engine.game.launch;

import engine.game.amounts : amountOf, cooldownMs, hasAmount;
public import engine.game.amounts : weaponDamage;
import engine.core.math : length, Vec3;
import engine.core.time : fromMs, Tick, Ticks, ticksPerSecond;
import engine.game.auras : applyAura, hasAura, removeAuras, stateOf, useCharges;
import engine.game.combat : enterCombat;
import engine.game.burning : leavesCost;
import engine.game.channel : letGo;
import engine.game.control : MoveInput;
import engine.game.defs;
import engine.game.effects : run;
import engine.game.events;
import engine.game.forms : cooldownKey, isLit;
import engine.game.habits : comeBackSoon, habitOf, rob, robs;
import engine.game.hit : isImmune, isSure, rollHelp, rollSpell;
import engine.game.marks : pointsFor, spendMarks;
import engine.game.modifiers : criticalDamageFactor, isGone, modified, modifiedRow;
import engine.game.places : goBack, leavesPlace, placeOf, stepsBehind;
import engine.game.powers : costOf, gain, spend;
import engine.game.procs : runHandProcs, runSpellProcs;
import engine.game.rules : Rules;
import engine.game.sight : sightOf;
import engine.game.space : distance, faces, isClear, mayAttack, mayHelp, mayRaise, rangeOf, stretchOf;
import engine.game.travel : wayOf;
import engine.game.unit;
import engine.game.verdicts : acted, gather;
import engine.game.wards : counterOf;
import engine.game.zones : layDown, light, usedInside;
import engine.game.world : Impact, Projectile, World;
import std.algorithm : any, count, filter, max, min;
import std.array : array;
import std.math : ceil;

/// Also updates the client's attack selection once a launch is confirmed.
void attackOnLaunch(ref Unit caster, const ref SpellDef spell, UnitId target) @safe
{
    if (spell.flags.has(SpellFlag.stopsAttack))
        caster.attacking = UnitId.init;
    else if (spell.flags.has(SpellFlag.startsAttack) && !caster.attacking)
        caster.attacking = target;
}

/// The caster pays, and the spell goes off.
void launch(World world, ref Unit caster, SpellId id, UnitId target, uint request = 0, const uint[] bonuses = null,
    MoveInput travelInput = MoveInput.init, Tick began = forever) @safe
{
    const spell = world.rules.spell(id);
    const whole = costOf(world, caster, spell), cost = leavesCost(world, caster, spell) ? 0 : spell.flags.has(SpellFlag.usesAllPower) ? min(whole, caster.powers[spell.power].whole) : whole;
    const points = pointsFor(world, caster, spell, target);
    caster.lit = isLit(world, caster, id);
    scope (exit)
        caster.lit = false;
    acted(world, caster);
    if (hasAura(world, caster, AuraKind.stun))      // it was allowed to, so this may end it
        caster.hurried = habitOf(world.rules, caster, AuraKind.wakes, spell).amount;
    scope (exit)
        caster.hurried = 0;
    if (caster.hurried)
        removeAuras(world, caster, AuraEnd.removed, (const ref aura) => aura.effects.any!(e => world.rules.effect(e.def).aura == AuraKind.stun));
    const displaced = wayOf(world, caster, id, target);
    if (spell.globalCooldownMs || spell.flags.has(SpellFlag.stopsAttack))   // as in WoW: whoever does something else lets go
        letGo(world, caster.id);
    if (!spell.flags.has(SpellFlag.tooEarly))      // that is no ability, and would hide the one before
        caster.lastUsed = id;
    // Before paying: an amount can depend on what there is to pay with.
    bool leaps;
    const stands = caster.body_.position;
    if (spell.leapsFrom)                // what it hits it hits where the leap ends
    {
        import engine.game.force : landingOf, leapIn;
        leapIn(world, caster, world.unit(target));
        leaps = caster.pendingForce.distance > 0 && caster.pendingForce.by == caster.id;
        caster.body_.position = landingOf(caster);
    }
    auto shots = displaced ? null : volley(world, caster, spell, target, points);
    caster.body_.position = stands;
    const had = caster.powers;
    spend(world, caster, spell.power, cost);
    const place = placeOf(world, caster.id, id);
    if (!place)                         // coming back belongs to the same use
        payHealth(world, caster, spell);
    import std.algorithm : canFind;
    if (!caster.fresh.canFind(id))
        caster.fresh ~= id;
    if (spell.gains && !robs(world, caster, spell, spell.power))
        gain(world, caster, spell.power, spell.gains);
    import engine.game.uses : spendUse;
    spendUse(world, caster, spell);
    if (place || !leavesPlace(world.rules, id))
        startCooldown(world, caster, spell);
    attackOnLaunch(caster, spell, target);
    world.emit(CastLaunched(caster.id, id, target, request));

    import engine.game.wounds : openWounds;
    if (displaced)
    {
        import engine.game.travel : displace;
        const started = displace(world, caster.body_, *displaced, target, request, travelInput);
        assert(started); // checked by whyNot at this same position
        caster.recordStart();
        if (world.rules.pathOf(id))
            caster.rush = Rush(id, caster.body_.travel, caster.body_.position, caster.body_.position);
        AuraEffect[] own;               // what it does to its caster holds from the first moment
        foreach (ref effect; world.rules.effectsOf(id))
            if (effect.kind == EffectKind.applyAura && effect.targets.shape == Shape.caster && !isGone(world.rules, caster, spell, effect))
                own ~= AuraEffect(effect.id, modifiedRow(world.rules, caster, spell, effect, effect.min));
        if (own.length)
            applyAura(world, caster.id, caster, spell, own, 0);
        else if (target && world.rules.effectsOf(id).length > 1)
            caster.reaching = Reaching(id, target, caster.body_.travel.serial);
        usedInside(world, caster, spell, cost);
        openWounds(world, caster);
        return;
    }
    if (place)
        goBack(world, caster, place.id);
    else
        layDown(world, caster, id, target, had);
    const sure = isSure(world, caster, spell);
    useCharges(world, caster, spell, began);
    if (bonuses.length)
    {
        removeAuras(world, caster, AuraEnd.removed, (const ref aura) => bonuses.canFind(aura.series));
    }
    bool anyLanded, hitTarget;      // what a spell also does to its own caster always lands
    foreach (ref shot; shots)
    {
        anyLanded |= shot.impact.outcome.landed;
        hitTarget |= shot.target == target && shot.impact.outcome.landed && !isImmune(world, world.unit(target), spell.schools);
    }
    if (hitTarget && !spell.projectileSpeed && !sure && counterOf(world, world.unit(target), true, distance(caster, world.unit(target))).aura)
        hitTarget = false;      // it is about to be countered, and then it does nothing here either
    if (target && !hitTarget && mayAttack(caster, world.unit(target)))
        comeBackSoon(world, caster, spell);
    if (hitTarget && points && spell.marks && !spell.flags.has(SpellFlag.keepsMarks))
        spendMarks(world, caster, world.unit(target), spell, points);
    if (anyLanded && points && spell.flags.has(SpellFlag.finisher))
        clearComboPoints(world, caster);
    if (!anyLanded && spell.flags.has(SpellFlag.refundOnMiss))
        gain(world, caster, spell.power, cast(int)(cost * world.rules.combat.refundShare));
    send(world, spell, shots, false);
    import engine.game.echoes : echo;
    echo(world, caster, spell, target);
    if (hitTarget)
        light(world, caster, spell, target);
    usedInside(world, caster, spell, cost);
    if (leaps)
        openWounds(world, caster);
}

/// A spell that something else sets off: no cost, no cooldown. It counts the stacks or points of that, unless it counts marks. Did it land on the target? Whoever has left sets nothing off any more.
bool trigger(World world, ref Unit caster, SpellId id, UnitId target, ubyte carried = 0) @safe
{
    import engine.game.force : landingOf;
    if (caster.gone)
        return false;
    const spell = world.rules.spell(id), stands = caster.body_.position;
    caster.body_.position = landingOf(caster);     // the blow at the end of a leap happens where the leap ends
    const points = spell.marks || spell.flags.has(SpellFlag.finisher) ? pointsFor(world, caster, spell, target) : carried;
    auto shots = volley(world, caster, spell, target, points);
    caster.body_.position = stands;
    send(world, spell, shots, true);
    foreach (ref shot; shots)
        if (shot.target == target)
            return shot.impact.outcome.landed;
    return false;
}

/// The same around the caster, but nobody twice and nobody whom it could not move.
void triggerOnce(World world, ref Unit caster, SpellId id, ref UnitId[] touched) @safe
{
    import engine.game.force : canBeForced;
    import std.algorithm : canFind;
    const spell = world.rules.spell(id);
    const before = touched;
    auto shots = aim(world, caster, spell, UnitId.init, 0).filter!(shot => !before.canFind(shot.target)
        && canBeForced(world, world.unit(shot.target))).array;
    foreach (ref shot; shots)
        touched ~= shot.target;
    send(world, spell, shots, true);
}

/// The other effects of a path's spell arrive when its wait is over, and end with the path.
void reach(World world, ref Unit caster) @safe
{
    auto on = &caster.reaching;
    if (!on.spell)
        return;
    const path = caster.body_.travel;
    const goes = caster.alive && path.remaining && path.serial == on.serial;
    if (goes && (on.arrived || path.wait))
        return;
    if (goes)
    {
        on.arrived = true;
        const spell = world.rules.spell(on.spell);
        if (mayAttack(caster, world.unit(on.target)))
            send(world, spell, aim(world, caster, spell, on.target, 0).filter!(shot => shot.target != caster.id).array, false);
        return;
    }
    endReach(world, caster);
}

/// The path is over, or its unit is taken off it.
package void endReach(World world, ref Unit caster) @safe
{
    const on = caster.reaching, from = caster.id;
    caster.reaching = Reaching.init;
    if (on.spell)
        removeAuras(world, world.unit(on.target), AuraEnd.removed, (const ref aura) => aura.spell == on.spell && aura.caster == from);
}

void updateProjectiles(World world) @safe
{
    import engine.game.hunting : hunt;
    foreach (ref shot; world.projectiles)
        hunt(world, shot);
    const now = world.now;
    auto arrived = world.projectiles.filter!(p => p.arrives <= now).array;
    world.projectiles = world.projectiles.filter!(p => p.arrives > now).array;
    foreach (ref shot; arrived)
    {
        const up = Vec3(0, 0, world.rules.movement.bodyHeight);
        if (world.rules.spell(shot.spell).missiles && !world.map.isClear(shot.from + up, world.unit(shot.target).body_.position + up))
            shot.impact.outcome = Outcome.miss;
        land(world, shot, shot.triggered);
    }
}

package void startCooldown(World world, ref Unit caster, const ref SpellDef spell) @safe
{
    startCooldown(world, caster, spell, cooldownMs(world.rules, caster, spell));
}

/// Also after a feint, which costs less time.
package void startCooldown(const World world, ref Unit caster, const ref SpellDef spell, uint own) @safe
{
    const now = world.now;
    caster.cooldowns = caster.cooldowns.filter!(entry => entry.ends > now).array;
    if (own)
        caster.cooldowns ~= Cooldown(cooldownKey(spell), now + fromMs(own));
}

/// The price of a spell that does nothing.
package void forfeit(World world, ref Unit caster, const ref SpellDef spell) @safe
{
    import engine.game.uses : spendUse;
    spend(world, caster, spell.power, min(costOf(world, caster, spell), caster.powers[spell.power].whole));
    spendUse(world, caster, spell);
    startCooldown(world, caster, spell);
}

/// Not damage: nothing takes it off, and nobody gains power from it. What does nothing that could be more costs nothing.
private void payHealth(const World world, ref Unit caster, const ref SpellDef spell) @safe
{
    import engine.game.auras : strongest;
    const share = caster.lit && hasAmount(world.rules, spell.id) ? strongest(world, caster, AuraKind.paysHealth) : 0;
    if (share)
        caster.health = max(1, caster.health - cast(int)(caster.stat(Stat.maxHealth) * share / 100));
}

private void clearComboPoints(World world, ref Unit caster) @safe
{
    caster.comboPoints = 0;
    world.emit(ComboPointsChanged(caster.id, caster.comboTarget, 0));
}

/// Of several missiles each goes to the next of those whom the spell reaches, and has dice of its own.
private Projectile[] volley(World world, const ref Unit caster, const ref SpellDef spell, UnitId target, ubyte points) @safe
{
    if (!spell.missiles)
        return aim(world, caster, spell, target, points);
    Projectile[] all;
    foreach (i; 0 .. spell.missiles)
    {
        auto shots = aim(world, caster, spell, target, points);
        if (!shots.length)
            break;
        auto shot = shots[i % $];
        shot.waits = fromMs(spell.missileGapMs * cast(uint) i);
        shot.from = caster.body_.position;
        all ~= shot;
    }
    return all;
}

/// Would it find anybody but its caster now?
package bool reachesSomebody(const World world, const ref Unit caster, const ref SpellDef spell) @safe
{
    return reachedBy(world, caster, spell).length > 0;
}

/// Whom a spell without a target finds from here, besides its caster. Several missiles go to them in this order.
UnitId[] reachedBy(const World world, const ref Unit caster, const ref SpellDef spell) @safe
{
    UnitId[] found;
    foreach (ref unit; world.units)
        foreach (ref effect; world.rules.effectsOf(spell.id))
            if (unit.id != caster.id && reaches(world, effect, caster, UnitId.init, unit))
            {
                found ~= unit.id;
                break;
            }
    return found;
}

/// One shot for each unit that the spell touches, with the dice already rolled.
private Projectile[] aim(World world, const ref Unit caster, const ref SpellDef spell, UnitId target,
    ubyte points) @safe
{
    Projectile[] shots;
    bool hastened;          // a power comes sooner once for each blow, not for each enemy
    const effects = world.rules.effectsOf(spell.id);
    const sure = isSure(world, caster, spell);
    foreach (ref unit; world.units)
    {
        Impact impact = {comboPoints: points, sure: sure, aimed: unit.id == target};
        bool touches, helps;
        foreach (ref effect; effects)
        {
            const reached = (effect.aura == AuraKind.overrides || caster.powers[spell.power].whole >= effect.needsPower)
                && reaches(world, effect, caster, target, unit) && !isGone(world.rules, caster, spell, effect);
            impact.reached ~= reached;
            touches |= reached;
            helps |= reached && (effect.targets.shape == Shape.ally || effect.targets.shape == Shape.allies);
        }
        if (!touches)
            continue;
        if (helps)
            impact.outcome = rollHelp(world, caster, unit, spell);
        else if (unit.id != caster.id)
            impact.outcome = rollSpell(world, caster, unit, spell);
        foreach (i, ref effect; effects)
            if (effect.kind == EffectKind.hastenPower && impact.reached[i])
            {
                impact.reached[i] = !hastened;
                hastened |= impact.outcome.landed;
            }
        const state = stateOf(world, caster, unit, spell);
        impact.critBonus = modified(world.rules, caster, spell, SpellProperty.critBonus, 100) / 100;
        foreach (ref effect; effects)
        {
            auto amount = amountOf(world, caster, spell, effect, points, state);
            if (effect.divided)
                amount /= max(1, world.units.count!(other => reaches(world, effect, caster, target, other)));
            // Snapshot at launch. A critical hit does not change a bleed or a slow that it applies.
            if (impact.outcome == Outcome.critical && (effect.kind == EffectKind.schoolDamage || effect.kind == EffectKind.weaponDamage))
                amount *= criticalDamageFactor(world.rules, caster, spell.schools);
            impact.amounts ~= amount;
        }
        Projectile shot = {caster: caster.id, target: unit.id, spell: spell.id, impact: impact, lit: caster.lit};
        shots ~= shot;
    }
    return shots;
}

private bool reaches(const World world, const ref SpellEffectDef effect, const ref Unit caster, UnitId target,
    const ref Unit unit) @safe
{
    const spell = &world.rules.spell(effect.spell);
    const further = effect.targets.shape == Shape.line ? rangeOf(world, caster, *spell) - spell.range : 0;      // a line is as long as its spell reaches
    const radius = effect.targets.radius + further + world.rules.moreReach(unit.class_);      // whoever is wide is reached from further away
    final switch (effect.targets.shape)
    {
        case Shape.caster:
            return unit.id == caster.id;
        case Shape.target:
            return unit.id == target && mayAttack(caster, unit);
        case Shape.line:
            return mayAttack(caster, unit) && isOnWay(world, effect, caster, target, unit) && distance(caster, unit) <= min(radius, sightOf(world, caster))
                && isClear(world, caster, unit);
        case Shape.ally:
            return unit.id == target && (effect.kind == EffectKind.raise ? mayRaise(caster, unit) : mayHelp(caster, unit));
        case Shape.allies:
            return mayHelp(caster, unit) && distance(caster, unit) <= min(effect.targets.radius, sightOf(world, caster)) && isClear(world, caster, unit)
                && !(effect.divided && unit.health >= cast(int) unit.stat(Stat.maxHealth));
        case Shape.zone:
            import engine.game.zones : inZoneOf, isAloft;
            return mayAttack(caster, unit) && inZoneOf(world, caster.id, effect.spell, unit) && !isAloft(world, unit) && isClear(world, caster, unit);
        case Shape.ahead:
            return mayAttack(caster, unit) && distance(caster, unit) <= min(radius, sightOf(world, caster))
                && faces(caster, unit, world.rules.combat.castArc) && isClear(world, caster, unit);
        case Shape.circle:
            import engine.game.force : landingOf;
            const gap = length(landingOf(unit) - caster.body_.position);      // whoever leaps in strikes from there, and is hit there
            return mayAttack(caster, unit) && (!effect.targets.looking || faces(unit, caster, world.rules.combat.castArc))
                && gap <= min(radius, sightOf(world, caster)) && gap >= effect.targets.innerRadius
                && isClear(world, caster, unit);
    }
}

/// Straight from the caster through the target, and on for the whole length. Seen from above, on the slope between them.
private bool isOnWay(const World world, const ref SpellEffectDef effect, const ref Unit caster, UnitId target, const ref Unit unit) @safe
{
    import engine.game.zones : beside;
    if (!world.exists(target))
        return false;
    const way = world.unit(target).body_.position - caster.body_.position;
    const flat = length(Vec3(way.x, way.y, 0));
    return unit.id == target || flat > 0 && beside(caster.body_.position, caster.body_.position + way / flat * (effect.targets.radius + stretchOf(world, caster, world.rules.spell(effect.spell))), unit.body_.position) <= effect.targets.width / 2;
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
        shot.arrives = spell.huntsMs ? world.now + fromMs(spell.huntsMs) : world.now + shot.waits + flightTime(world, spell, shot.caster, shot.target);
        if (spell.huntsMs)
            shot.from = world.unit(shot.caster).body_.position;
        shot.triggered = triggered;
        world.projectiles ~= shot;
    }
}

private void land(World world, ref Projectile shot, bool triggered) @safe
{
    auto caster = &world.unit(shot.caster);
    auto target = &world.unit(shot.target);
    if (target.alive == (caster.id != target.id && world.rules.raises(shot.spell)))
        return;
    const spell = world.rules.spell(shot.spell);
    const before = caster.lit;
    caster.lit = shot.lit;
    scope (exit)
        caster.lit = before;
    const hostile = caster.side != target.side;
    if (hostile && shot.impact.outcome.landed && isImmune(world, *target, spell.schools))
        shot.impact.outcome = Outcome.immune;
    import engine.game.wards : Counter, takeCounter;
    const rolled = shot.impact.outcome;
    const answer = hostile && !triggered && rolled.landed && !shot.impact.sure && !stepsBehind(world.rules, spell.id)
        ? takeCounter(world, *target, shot.impact.aimed, distance(*caster, *target)) : Counter.init;
    if (answer.taken)
        shot.impact.outcome = Outcome.countered;
    if (answer.locksMs)
        caster.cooldowns ~= Cooldown(cooldownKey(spell), world.now + fromMs(answer.locksMs));
    if (hostile)
        enterCombat(world, caster.id, target.id);
    world.emit(SpellLanded(caster.id, target.id, spell.id, shot.impact.outcome, shot.impact.comboPoints, triggered));
    if (answer.gives)
        trigger(world, *target, answer.gives, target.id);
    // As it was rolled. It counts as set off by something else, so two counters cannot throw it to and fro. A hold is only stopped, and so is a
    // change of places, which would be the same one from the other side, and what ends with the path that the caster is on.
    if (answer.sendsBack && !spell.flags.has(SpellFlag.channelled) && caster.reaching.spell != spell.id
        && !world.rules.effectsOf(spell.id).any!(e => e.kind == EffectKind.swapPlaces))
    {
        auto back = Projectile(target.id, caster.id, spell.id, shot.impact);
        back.impact.outcome = rolled;
        land(world, back, true);
    }
    if (!shot.impact.outcome.landed)
        return;
    if (!triggered)
        rob(world, *caster, *target, spell);

    import engine.game.force : canBeForced;
    const free = canBeForced(world, *target);       // before damage can break what holds it
    if (hostile)
        runSpellProcs(world, *caster, target.id, spell, shot.impact.comboPoints, triggered, true);
    AuraEffect[] auraEffects;
    foreach (i, ref effect; world.rules.effectsOf(spell.id))
    {
        if (!shot.impact.reached[i] || !target.alive && effect.kind != EffectKind.raise)
            continue;
        if (effect.kind == EffectKind.restoreUse || effect.kind == EffectKind.resetCooldown && effect.atMaxStacks)
            continue; // dispatched by a tick or a change of stack count
        if (effect.aura == AuraKind.speedDown && shot.impact.amounts[i] <= 0)
            continue; // a talent took the slow away
        if ((effect.kind == EffectKind.pull || effect.kind == EffectKind.knockBack) && !free)
            continue;
        if (effect.kind == EffectKind.applyAura)
            auraEffects ~= AuraEffect(effect.id, shot.impact.amounts[i]);
        else
            run(world, *caster, *target, spell, effect, shot.impact, shot.impact.amounts[i]);
    }
    if (auraEffects.length && target.alive)
        applyAura(world, caster.id, *target, spell, auraEffects, shot.impact.comboPoints,
            auraEffects.any!(e => world.rules.effect(e.def).aura == AuraKind.gathers) ? max(1, shot.impact.comboPoints) : 1);
    if (hostile && target.alive)
        gather(world, caster.id, *target, spell);
    runSpellProcs(world, *caster, target.id, spell, shot.impact.comboPoints, triggered);
    if (!triggered && hostile && spell.defense == Defense.melee)
        runHandProcs(world, *caster, target.id, Hand.main);
}

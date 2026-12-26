/// What each kind of spell effect does. Auras are applied in launch.d, all of a spell's at once.
module engine.game.effects;

import engine.core.time : fromMs, Ticks;
import engine.game.auras : endsCast, hasAura, removeAura, removeAuras;
import engine.game.burning : isBurning;
import engine.game.cast_ : stopCast;
import engine.game.combat : leaveCombat;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.forms : cooldownKey;
import engine.game.habits : keepBack, robs, spreadOut, withCarried;
import engine.game.heal : heal, moveShield;
import engine.game.marks : lighten;
import engine.game.powers : gain, hasten, spend;
import engine.game.unit;
import engine.game.world : Impact, World;
import std.algorithm : canFind, filter, max, min;
import std.array : array;
import std.traits : EnumMembers;

void run(World world, ref Unit caster, ref Unit target, const ref SpellDef spell, const ref SpellEffectDef effect,
    const ref Impact impact, double amount) @safe
{
    final switch (effect.kind)
    {
        case EffectKind.openObject:
            break;
        case EffectKind.resetCooldown:
            resetCooldown(world, target, effect);
            break;
        case EffectKind.displace: // launch only
        case EffectKind.restoreUse: // a periodic proc
        case EffectKind.none:
        case EffectKind.applyAura:
            assert(false, "rules.d and launch.d keep these away");
        case EffectKind.schoolDamage:
        case EffectKind.weaponDamage:
            strike(world, caster, target, spell, effect, impact.outcome,
                keepBack(world, caster, target, spell, effect, impact.outcome, impact.critBonus, spreadOut(world, caster, target, spell, effect, impact, withCarried(world, caster, spell.id, amount))), impact.critBonus, true);
            break;
        case EffectKind.triggerSpell:
            import engine.game.launch : trigger;
            trigger(world, caster, effect.triggerSpell, target.id);
            break;
        case EffectKind.pull:
        case EffectKind.knockBack:
            import engine.game.force : offerForce, prepareForce;
            offerForce(world, target, prepareForce(world, caster, target, effect));
            break;
        case EffectKind.energize:
            // Less than nothing takes away, also from a power that is held where it is.
            if (amount > 0 && target.id == caster.id && robs(world, caster, spell, effect.power))
                break;
            if (amount < 0)
                spend(world, target, effect.power, min(cast(int) -amount, target.powers[effect.power].whole));
            else if (amount > 0 && !isBurning(world, target, effect.power))
                gain(world, target, effect.power, cast(int) amount);
            break;
        case EffectKind.healPercent:
            heal(world, caster.id, target, spell.id, target.stat(Stat.maxHealth) * amount / 100, Outcome.hit, false);
            break;
        case EffectKind.heal:
            const critical = impact.outcome == Outcome.critical ? world.rules.combat.spellCritFactor : 1;
            import engine.game.sharing : preparedFactor;
            const factor = preparedFactor(world, caster.id, target, effect);
            import engine.game.nearness : nearnessFactor;
            heal(world, caster.id, target, spell.id, keepBack(world, caster, target, spell, effect, impact.outcome, 1, amount * critical * factor * nearnessFactor(world, caster.id, target)), impact.outcome, false);
            break;
        case EffectKind.turnBack:
            import engine.game.past : lostSince;
            heal(world, caster.id, target, spell.id, min(lostSince(target, effect.backMs),
                effect.mostOnSelf && target.id == caster.id ? min(amount, effect.mostOnSelf) : amount), Outcome.hit, false);
            break;
        case EffectKind.moveShield:
            moveShield(world, caster, target, effect, amount);
            break;
        case EffectKind.hastenPower:
            if (!impact.sentBack)       // whoever pressed the button gains by it, and nobody else
                hasten(world, caster, effect.power, amount);
            break;
        case EffectKind.hastenCooldown:
            if (!impact.sentBack)
                hastenCooldown(world, caster, effect, cast(uint) amount);
            break;
        case EffectKind.dispel:
            import engine.game.wards : dispel;
            dispel(world, target, cast(int) amount);
            break;
        case EffectKind.jamLast:
            if (target.lastUsed)
            {
                const last = world.rules.spell(target.lastUsed);
                const until = world.now + fromMs(cast(uint) amount);
                target.cooldowns ~= Cooldown(cooldownKey(last), until);
                if (last.formOf && cooldownKey(last) != last.formOf)        // a form with a cooldown of its own: its button too
                    target.cooldowns ~= Cooldown(cooldownKey(world.rules.spell(last.formOf)), until);
            }
            break;
        case EffectKind.breakShields:
            removeAuras(world, target, AuraEnd.broken, (const ref aura) => aura.effects.canFind!((ref const e) => world.rules.effect(e.def).aura == AuraKind.absorb));
            break;
        case EffectKind.bleedOut:
            import engine.game.wounds : bleedOut;
            bleedOut(world, caster, target, spell, impact.outcome, amount);
            break;
        case EffectKind.stepBehind:
            import engine.game.places : stepBehind;
            stepBehind(world, caster, target, spell);
            break;
        case EffectKind.stepBack:
            import engine.game.places : stepBack;
            stepBack(world, target, effect.travelDistance);
            break;
        case EffectKind.swapPlaces:
            import engine.game.places : swapPlaces;
            import engine.game.force : showFirm, standsFirm, steady;
            if (standsFirm(world, target, caster.id))
                showFirm(world, target, caster.id);
            else if (!hasAura(world, target, AuraKind.unmoved))
            {
                swapPlaces(world, caster, target);
                steady(world, target, caster.id);
            }
            break;
        case EffectKind.raise:
            import engine.game.presence : raise;
            raise(world, target, caster, amount);
            break;
        case EffectKind.keepsOnly:
            target.health = min(target.health, max(1, cast(int)(target.stat(Stat.maxHealth) * amount / 100)));
            break;
        case EffectKind.spendAura:
            spendAura(world, caster, target, effect);
            break;
        case EffectKind.addComboPoints:
            addComboPoints(world, caster, target.id, cast(uint) amount);
            break;
        case EffectKind.interruptCast:
            interrupt(world, caster, target, spell);
            break;
        case EffectKind.sanctuary:
            escape(world, target);
            break;
        case EffectKind.removeMechanics:
            const mechanics = effect.mechanics;
            if (mechanics.has(Mechanic.snare))
                lighten(world, target);
            removeAuras(world, target, AuraEnd.removed,
                (const ref aura) => mechanics.has(world.rules.spell(aura.spell).mechanic)
                    // what somebody holds on you slows as well, and has no mechanic, since no stat makes it shorter
                    || mechanics.has(Mechanic.snare) && aura.caster != target.id && aura.effects.canFind!((ref const e) => world.rules.effect(e.def).aura == AuraKind.speedDown));
            break;
    }
}

/// A direct blow, whole or the part that comes later. Only the first part throws.
package void strike(World world, ref Unit caster, ref Unit target, const ref SpellDef spell, const ref SpellEffectDef effect, Outcome outcome, double amount, double critBonus,
    bool first) @safe
{
    Hit hit = {
        source: caster.id, target: target.id, spell: spell.id, schools: spell.schools, defense: spell.defense, outcome: outcome, amount: amount,
        critBonus: critBonus, ignoresArmour: spell.mechanic == Mechanic.bleed,
    };
    import engine.game.force : offerForce, prepareForce;
    PendingForce force;
    if (first && effect.direction == DisplaceDirection.awayFromCaster)
        force = prepareForce(world, caster, target, effect);
    const result = apply(world, hit);
    if (result.landed && force.distance && target.alive)
        offerForce(world, target, force);
    if (effect.healsFriends && result.lost)
    {
        import engine.game.sharing : healFriends;
        healFriends(world, caster, spell, effect, result.lost * effect.healsFriends / 100);
    }
    if (effect.healsBack && result.lost)
        heal(world, caster.id, caster, spell.id, result.lost * effect.healsBack / 100, Outcome.hit, false);
}

/// Whether this unit has an aura from there that the spell would use up.
bool hasWhatIsSpent(const World world, UnitId from, const ref Unit target, SpellId spell) @safe
{
    import engine.game.verdicts : isFresh;
    import engine.game.modifiers : shareTag;
    foreach (ref effect; world.rules.effectsOf(spell))
        if (effect.kind == EffectKind.spendAura)
            foreach (ref aura; target.auras)
                if (aura.caster == from && shareTag(effect.affects, world.rules.spell(aura.spell).tags) && !isFresh(world, aura))
                    return true;
    return false;
}

private void spendAura(World world, ref Unit caster, ref Unit target, const ref SpellEffectDef effect) @safe
{
    import engine.game.launch : trigger;
    import engine.game.modifiers : shareTag;
    const from = caster.id;
    foreach (ref aura; target.auras)
        if (aura.caster == from && shareTag(effect.affects, world.rules.spell(aura.spell).tags))
        {
            const stacks = aura.stacks;
            removeAura(world, target, aura.id, AuraEnd.removed);
            if (effect.triggerSpell)
                trigger(world, caster, effect.triggerSpell, target.id, stacks);
            return;
        }
}

private void addComboPoints(World world, ref Unit caster, UnitId target, uint amount) @safe
{
    if (!world.unit(target).alive)
        return;
    if (caster.comboTarget != target)
    {
        caster.comboTarget = target;
        caster.comboPoints = 0;
    }
    caster.comboPoints = cast(ubyte) min(caster.comboPoints + amount, world.rules.combat.comboPointsMax);
    world.emit(ComboPointsChanged(caster.id, target, caster.comboPoints));
}

/// Stops a cast and locks its schools for as long as the interrupting spell lasts.
private void interrupt(World world, ref Unit caster, ref Unit target, const ref SpellDef by) @safe
{
    import engine.game.channel : heldBy, letGo;
    const running = target.isCasting ? target.cast_.spell : heldBy(world, target.id).spell;
    if (!running)
        return;
    const stopped = world.rules.spell(running);
    if (!stopped.flags.has(SpellFlag.silenceable))
        return;
    if (uninterrupted(world, target))
    {
        world.emit(AuraBlocked(target.id, caster.id, by.id));
        return;
    }
    if (target.isCasting)
        stopCast(world, target, caster.id);
    else
        letGo(world, target.id);
    target.lockedBy = by.id;
    foreach (school; EnumMembers!School)
        if (stopped.schools.has(school))
            target.lockedUntil[school] = max(target.lockedUntil[school], world.now + fromMs(by.durationMs));
}

/// Would this spell stop what the unit casts or holds now?
bool stops(const World world, const ref SpellDef by, const ref Unit target) @safe
{
    import engine.game.channel : heldBy;
    const running = target.isCasting ? target.cast_.spell : heldBy(world, target.id).spell;
    if (!running)
        return false;
    const what = world.rules.spell(running);
    const open = !isShielded(world, target, running);
    foreach (ref row; world.rules.effectsOf(by.id))
        if (row.targets.shape == Shape.target && (row.aura && endsCast(row.aura, what) || open && (row.kind == EffectKind.interruptCast || row.aura == AuraKind.eats)))
            return true;
    return false;
}

/// WoW's shield on a cast bar: no interrupt stops this spell of the unit, because of the spell itself or because of something that the unit has.
bool isShielded(const World world, const ref Unit unit, SpellId spell) @safe
{
    return !world.rules.spell(spell).flags.has(SpellFlag.silenceable) || uninterrupted(world, unit);
}

/// Does whoever watches see that shield? As in WoW, not an enemy with a silence of their own: it ends the cast all the same, unless the spell itself keeps it away.
bool showsShield(const World world, const ref Unit unit, SpellId spell, const ref Unit watcher) @safe
{
    import engine.game.forms : buttonsOf, current, hasButton;
    import engine.game.space : mayAttack;
    if (!isShielded(world, unit, spell))
        return false;
    if (!world.rules.spell(spell).flags.has(SpellFlag.silenceable) || !mayAttack(watcher, unit))
        return true;
    foreach (base; buttonsOf(world.rules, watcher.class_, watcher.level))
        if (hasButton(world, watcher, base) && world.rules.effectsOf(current(world, watcher, base)).canFind!((ref row) => row.aura == AuraKind.silence && row.targets.shape == Shape.target))
            return false;
    return true;
}

/// Does something keep interrupts away from this unit now?
bool uninterrupted(const World world, const ref Unit unit) @safe
{
    import engine.game.modifiers : shareTag;
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            const def = world.rules.effect(effect.def);
            if (def.aura == AuraKind.uninterrupted && unit.auras.canFind!((ref other) => shareTag(def.affects, world.rules.spell(other.spell).tags)))
                return true;
        }
    return false;
}

/// Everyone loses track of the unit.
private void escape(World world, ref Unit unit) @safe
{
    leaveCombat(world, unit);
    const id = unit.id;
    world.projectiles = world.projectiles.filter!(p => p.target != id).array;
    foreach (ref other; world.units)
    {
        if (other.attacking == id)
            other.attacking = UnitId.init;
        if (other.waitingStop.target == id)
            other.waitingStop = WaitingStop.init;
        if (other.queued.target == id)
            other.queued = Cast.init;
        if (other.isCasting && other.cast_.target == id)
            stopCast(world, other, id);
    }
}

void resetCooldown(World world, ref Unit unit, const ref SpellEffectDef effect) @safe
{
    import engine.game.modifiers : shareTag;
    foreach (ref cd; unit.cooldowns)
        if (shareTag(effect.affects, world.rules.spell(cd.spell).tags))
            cd.ends = world.now;
}

/// So much sooner, and never before now.
private void hastenCooldown(World world, ref Unit unit, const ref SpellEffectDef effect, uint ms) @safe
{
    import engine.game.modifiers : shareTag;
    const sooner = fromMs(ms);
    foreach (ref cd; unit.cooldowns)
        if (cd.ends > world.now && shareTag(effect.affects, world.rules.spell(cd.spell).tags))
            cd.ends = world.now + max(Ticks(0), cd.ends - world.now - sooner);
}

/// Everything that lasts on a unit: slows, shields, poisons, talents.
module engine.game.auras;

import engine.core.flags : Flags;
import engine.core.time : fromMs, Tick, Ticks;
import engine.game.buttons : isAny;
import engine.game.cast_ : stopCast;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.helpless : isHelpless, isShutOut;
import engine.game.modifiers : damageDoneFactor, healingTakenFactor, shareTag;
import engine.game.paces : beatOf, lastingOf;
import engine.game.rules : Rules;
import engine.game.stats : refreshStats;
import engine.game.unit;
import engine.game.world : World;
import engine.game.zones : dropPieces;
import std.algorithm : any, canFind, countUntil, map, max, min, remove;
import std.array : array;

bool hasAura(const World world, const ref Unit unit, AuraKind kind) @safe
{
    return unit.auras.any!((ref aura) => aura.effects.any!((ref e) => world.rules.effect(e.def).aura == kind));
}

/// 0 when there is none.
double strongest(const World world, const ref Unit unit, AuraKind kind) @safe
{
    double best = 0;
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
            if (world.rules.effect(effect.def).aura == kind)
                best = max(best, effect.amount);
    return best;
}

/// What a spell of the caster finds. The caster can see a target as frozen that is not.
Flags!TargetState stateOf(const World world, const ref Unit caster, const ref Unit target, const ref SpellDef spell) @safe
{
    Flags!TargetState states;
    foreach (ref aura; target.auras)
        states.add(world.rules.spell(aura.spell).state);
    if (caster.auras.any!((ref aura) => treatsFrozen(world, aura, spell)))
        states.add(TargetState.frozen);
    return states;
}

/// A spell that went off uses up one charge of every aura that changed it. What came after its cast began has not made it faster.
void useCharges(World world, ref Unit caster, const ref SpellDef spell, Tick began = forever) @safe
{
    import engine.game.forms : isLit;
    const wasLit = isLit(world, caster, spell.id);
    uint[] empty;
    foreach (ref aura; caster.auras)
        if (aura.charges && usesUp(world, caster, aura, spell, began) && --aura.charges == 0)
            empty ~= aura.id;
    foreach (id; empty)
        removeAura(world, caster, id, AuraEnd.expired);
    import engine.game.procs : runUsedProcs;
    if (wasLit)
        runUsedProcs(world, caster);
}

private bool usesUp(const World world, const ref Unit unit, const ref Aura aura, const ref SpellDef spell, Tick began) @safe
{
    foreach (ref effect; aura.effects)
    {
        const def = world.rules.effect(effect.def);
        if (def.property == SpellProperty.damage && def.affects.length && isAny(world.rules, unit.class_, spell, def.affects) || def.aura == AuraKind.overrides && def.triggerSpell == spell.id)
            return true;
        if (def.property == SpellProperty.castTime && shareTag(def.affects, spell.tags) && !(aura.length.count && aura.ends - aura.length > began))
            return true;
    }
    return treatsFrozen(world, aura, spell);
}

private bool treatsFrozen(const World world, const ref Aura aura, const ref SpellDef spell) @safe
{
    foreach (ref effect; aura.effects)
    {
        const def = world.rules.effect(effect.def);
        if (def.aura == AuraKind.treatsFrozen && shareTag(def.affects, spell.tags))
            return true;
    }
    return false;
}

/// Record the stack series, not the current aura id. A refresh at the cap is still the same bonus.
uint[] castBonuses(const World world, const ref Unit unit, const ref SpellDef spell) @safe
{
    uint[] bonuses;
    foreach (ref aura; unit.auras)
        if (aura.series)
            foreach (ref effect; aura.effects)
            {
                const def = world.rules.effect(effect.def);
                if (def.atMaxStacks && def.property == SpellProperty.castTime && shareTag(def.affects, spell.tags))
                {
                    bonuses ~= aura.series;
                    break;
                }
            }
    return bonuses;
}

double stackAmount(const ref SpellDef spell, const ref SpellEffectDef effect, double amount, ubyte stacks) @safe
{
    if (effect.atMaxStacks)
        return stacks == spell.maxStacks ? amount : 0;
    return amount * stacks;
}

/// What the stat holdResist makes shorter.
private bool holds(Mechanic mechanic) pure nothrow @nogc @safe
{
    return mechanic == Mechanic.stun || mechanic == Mechanic.root || mechanic == Mechanic.snare || mechanic == Mechanic.silence || mechanic == Mechanic.lost;
}

void applyAura(World world, UnitId caster, ref Unit target, const ref SpellDef spell, AuraEffect[] effects,
    ubyte comboPoints, uint adds = 1, bool moved = false, double lasts = 0) @safe    // moved: a shield that somebody had before. lasts: that share of its time, where that is settled
{
    import engine.game.answers : answer;
    import engine.game.chains : heldOtherwise, isStun;
    const hostile = world.unit(caster).side != target.side, stuns = hostile && isStun(world, effects);
    if (stuns && !lasts && heldOtherwise(world, caster, target, spell, effects, comboPoints))
        return;
    import engine.game.lessons : takesHold;
    if (caster != target.id && isShutOut(world, target) || hostile && !takesHold(world, target, spell, effects))
    {
        world.emit(AuraBlocked(target.id, caster, spell.id));
        return;
    }
    Ticks duration = lastingOf(world.rules, world.unit(caster), spell, comboPoints);
    if (lasts)
        duration = Ticks(cast(long)(duration.count * lasts));
    if (spell.diminishing && hostile)
    {
        const share = diminishedShare(world, target, spell.diminishing);
        if (share == 0)
        {
            world.emit(AuraBlocked(target.id, caster, spell.id));
            return;
        }
        const limit = fromMs(world.rules.diminishing(spell.diminishing).limitMs);
        duration = Ticks(cast(long)(min(duration.count, limit.count) * share));
    }
    if (hostile && holds(spell.mechanic))
        duration = Ticks(cast(long)(duration.count * (1 - target.stat(Stat.holdResist) / 100)));

    const spellId = spell.id;
    const stacking = spell.maxStacks > 1, ownStacks = spell.flags.has(SpellFlag.ownStacks);
    auto stacks = cast(ubyte) min(adds, spell.maxStacks);
    uint series;
    Tick[] due;             // a mark that is added does not put off when the others hurt. TrinityCore keeps the timer of a stack, too
    foreach (ref aura; target.auras)
        if (stacking && aura.spell == spellId && (!ownStacks || aura.caster == caster))
        {
            stacks = cast(ubyte) min(aura.stacks + adds, spell.maxStacks);
            series = aura.series;
            if (ownStacks)
                due = aura.effects.map!(effect => effect.nextPeriod).array;
        }
    // Ours. What strikes again and again around its own unit goes on when it is used once more, and nothing of the first is lost.
    if (!stacking && target.id == caster && effects.any!((ref const e) => world.rules.effect(e.def).aura == AuraKind.periodicTrigger))
        foreach (ref aura; target.auras)
            if (aura.spell == spellId && aura.ends > world.now)
            {
                duration = duration + (aura.ends - world.now);
                due = aura.effects.map!(effect => effect.nextPeriod).array;
            }
    import engine.game.heal : helpFactor;
    foreach (ref effect; effects)
    {
        const def = world.rules.effect(effect.def);
        effect.amount = stackAmount(spell, def, effect.amount, stacks) * (def.aura == AuraKind.absorb && !moved ? healingTakenFactor(world.rules, target) * helpFactor(world, caster, target) : 1);
    }
    removeAuras(world, target, AuraEnd.replaced,
        (const ref aura) => aura.spell == spellId && (stacking && !ownStacks || aura.caster == caster));
    if (spell.flags.has(SpellFlag.onePatient))
        foreach (ref other; world.units)
            if (other.id != target.id && !other.gone)
                removeAuras(world, other, AuraEnd.removed, (const ref aura) => aura.spell == spellId && aura.caster == caster);
    if (spell.flags.has(SpellFlag.clearsImmune))
        clearImmune(world, target, effects);

    Aura aura = {
        id: ++world.lastAuraId,
        spell: spell.id,
        caster: caster,
        breakDamage: spell.breakDamageShare * target.stat(Stat.maxHealth),
        stacks: stacks,
        charges: spell.charges,
        effects: effects,
    };
    if (stacking && stacks == spell.maxStacks)
    {
        import engine.game.effects : resetCooldown;
        aura.series = series ? series : aura.id;
        if (!series)
            foreach (ref effect; world.rules.effectsOf(spellId))
                if (effect.atMaxStacks && effect.kind == EffectKind.resetCooldown)
                    resetCooldown(world, target, effect);
    }
    if (duration.count > 0)
    {
        aura.ends = world.now + duration;
        aura.length = duration;
    }
    foreach (i, ref effect; aura.effects)
        effect.nextPeriod = i < due.length ? due[i] : world.now + beatOf(world.rules, world.unit(caster), spell, world.rules.effect(effect.def));
    // WoW removes the other shapes in HandleAuraModShapeshift.
    if (aura.effects.any!((ref const e) => world.rules.effect(e.def).aura == AuraKind.shape))
        removeAuras(world, target, AuraEnd.replaced, (const ref other) => other.effects.any!((ref const e) => world.rules.effect(e.def).aura == AuraKind.shape));
    target.auras ~= aura;
    if (spell.diminishing && hostile)
        countUse(target, spell.diminishing);
    refreshStats(world.rules, target);
    world.emit(AuraApplied(target.id, caster, spell.id));
    if (stuns)
        answer(world, world.unit(caster), Moment.stuns, spell, target.id);
    if ((target.body_.travel.remaining || target.pendingForce.distance)
        && (isHelpless(world, target) || hasAura(world, target, AuraKind.root)))
    {
        import engine.game.travel : endTravel;
        target.pendingForce = PendingForce.init;
        if (target.body_.travel.remaining)
            endTravel(target.body_);
    }
    if (aura.effects.any!((ref const e) => isHelpless(world.rules.effect(e.def).aura) || world.rules.effect(e.def).aura == AuraKind.pacifySilence))
        breakAuras(world, target, AuraBreak.helpless);
    if (target.isCasting)
        foreach (kind; [AuraKind.stun, AuraKind.lost, AuraKind.pacifySilence, AuraKind.silence])
            if (hasAura(world, target, kind) && endsCast(kind, world.rules.spell(target.cast_.spell)))
                return stopCast(world, target, caster);
}

/// Does an aura of this kind stop its unit while that casts this?
bool endsCast(AuraKind kind, const ref SpellDef running) pure @safe
{
    return isHelpless(kind) || kind == AuraKind.pacifySilence || kind == AuraKind.silence && running.flags.has(SpellFlag.silenceable);
}

/// What the class always has. It is there from the start, so nobody is told.
void addPassives(World world, ref Unit unit) @safe
{
    addPassives(world.rules, unit, world.lastAuraId);
}

package void addPassives(const Rules rules, ref Unit unit, ref uint lastAuraId) @safe
{
    foreach (ref row; rules.tables.classSpells)
    {
        if (row.class_ != unit.class_ || row.level > unit.level || !rules.isPassive(row.spell))
            continue;
        addPassive(rules, unit, row.spell, lastAuraId);
    }
}

void addPassive(const Rules rules, ref Unit unit, SpellId spell, ref uint lastAuraId) @safe
{
    Aura aura = {id: ++lastAuraId, spell: spell, caster: unit.id};
    foreach (ref effect; rules.effectsOf(spell))
        aura.effects ~= AuraEffect(effect.id, effect.min);
    unit.auras ~= aura;
}

/// fed: it ends because it has eaten.
void removeAura(World world, ref Unit unit, uint id, AuraEnd reason, bool fed = false) @safe
{
    const index = unit.auras.countUntil!(aura => aura.id == id);
    if (index < 0)
        return;
    const aura = unit.auras[index];
    unit.auras = unit.auras.remove(index);
    const group = world.rules.spell(aura.spell).diminishing;
    if (group && world.unit(aura.caster).side != unit.side)
        endUse(world, unit, group);
    refreshStats(world.rules, unit);
    world.emit(AuraRemoved(unit.id, aura.caster, aura.spell, reason));
    if (!fed)
    {
        import engine.game.bite : goHungry;
        goHungry(world, aura);
    }
    import engine.game.answers : answer, isControl, isEscape;
    if (isEscape(reason) && unit.alive && world.unit(aura.caster).side != unit.side && aura.effects.any!((ref const e) => isControl(world.rules.effect(e.def).aura)))
        answer(world, world.unit(aura.caster), Moment.escapes, world.rules.spell(aura.spell), unit.id);
    if (reason == AuraEnd.expired)
    {
        import engine.game.candle : goesOut;
        goesOut(world, unit, aura);
        import engine.game.procs : runExpiredProcs;
        runExpiredProcs(world, unit, aura.spell, aura.caster, aura.stacks);
    }
    if (reason == AuraEnd.broken)
    {
        import engine.game.procs : runBrokenProcs;
        dropPieces(world, unit, aura.spell);
        runBrokenProcs(world, unit, aura.spell);
    }
}

void removeAuras(World world, ref Unit unit, AuraEnd reason, scope bool delegate(const ref Aura) @safe which) @safe
{
    uint[] ids;
    foreach (ref aura; unit.auras)
        if (which(aura))
            ids ~= aura.id;
    foreach (id; ids)
        removeAura(world, unit, id, reason);
}

void breakAuras(World world, ref Unit unit, AuraBreak by) @safe
{
    removeAuras(world, unit, AuraEnd.broken, (const ref aura) => world.rules.spell(aura.spell).auraBreaks.has(by));
}

/// Periods that are due, then the end. The last period of an aura falls on its last tick and still counts.
void updateAuras(World world, ref Unit unit) @safe
{
    import engine.game.habits : keepBack, withCarried;
    foreach (id; unit.auras.map!(aura => aura.id).array)
    {
        ptrdiff_t index() => unit.auras.countUntil!(aura => aura.id == id);
        if (index < 0)
            continue;
        foreach (i; 0 .. unit.auras[index].effects.length)
        {
            if (index < 0)
                break;
            auto effect = &unit.auras[index].effects[i];
            const def = world.rules.effect(effect.def);
            const triggers = def.aura == AuraKind.periodicTrigger;
            const heals = def.aura == AuraKind.periodicHeal;
            if (!triggers && !heals && def.aura != AuraKind.periodicDamage || effect.nextPeriod > world.now)
                continue;
            effect.nextPeriod = effect.nextPeriod + beatOf(world.rules, world.unit(unit.auras[index].caster), world.rules.spell(unit.auras[index].spell), def);
            if (triggers)
            {
                triggerPeriod(world, unit, id, def);
                continue;
            }
            const aura = unit.auras[index];
            const now_ = withCarried(world, world.unit(aura.caster), aura.spell, effect.amount);
            if (def.grows)
                effect.amount += def.grows * damageDoneFactor(world.rules, world.unit(aura.caster), world.rules.spell(aura.spell).schools);
            if (heals)
            {
                import engine.game.heal : heal;
                import engine.game.nearness : nearnessFactor;
                heal(world, aura.caster, unit, aura.spell, keepBack(world, world.unit(aura.caster), unit, world.rules.spell(aura.spell), def, Outcome.hit, 1, now_ * nearnessFactor(world, aura.caster, unit)), Outcome.hit, true);
                import engine.game.procs : runPeriodicProcs;
                runPeriodicProcs(world, aura.caster, aura.spell, true);
                continue;
            }
            const spell = world.rules.spell(aura.spell);
            Hit hit = {
                source: aura.caster, target: unit.id, spell: spell.id, schools: spell.schools,
                defense: spell.defense, periodic: true, ignoresArmour: spell.mechanic == Mechanic.bleed,
                amount: keepBack(world, world.unit(aura.caster), unit, spell, def, Outcome.hit, 1, now_),
            };
            const done = apply(world, hit);
            import engine.game.procs : runPeriodicProcs;
            runPeriodicProcs(world, aura.caster, aura.spell, done.lost + done.absorbed > 0);
        }
        if (index >= 0 && unit.auras[index].ends <= world.now)
            removeAura(world, unit, id, AuraEnd.expired);
    }
}

private void triggerPeriod(World world, ref Unit unit, uint id, const ref SpellEffectDef effect) @safe
{
    import engine.game.launch : trigger, triggerOnce;
    if (!effect.onceEach)
    {
        trigger(world, unit, effect.triggerSpell, UnitId.init);
        return;
    }
    const index = unit.auras.countUntil!(aura => aura.id == id);
    auto touched = unit.auras[index].touched.dup;       // what it sets off can change the auras
    triggerOnce(world, unit, effect.triggerSpell, touched);
    foreach (ref aura; unit.auras)
        if (aura.id == id)
            aura.touched = touched;
}

uint durationMs(const ref SpellDef spell, ubyte comboPoints) pure nothrow @nogc @safe
{
    if (spell.durationMaxMs <= spell.durationMs)
        return spell.durationMs;
    return spell.durationMs + (spell.durationMaxMs - spell.durationMs) * comboPoints / 5;
}

/// An immunity also takes away what it would have stopped.
private void clearImmune(World world, ref Unit unit, const AuraEffect[] effects) @safe
{
    foreach (ref effect; effects)
    {
        const def = world.rules.effect(effect.def);
        if (def.aura != AuraKind.schoolImmunity)
            continue;
        const schools = def.schools;
        const side = unit.side;
        removeAuras(world, unit, AuraEnd.removed, (const ref aura) =>
            world.unit(aura.caster).side != side && schools.hasAll(world.rules.spell(aura.spell).schools));
    }
}

private double diminishedShare(World world, ref Unit target, DiminishingId group) @safe
{
    const def = world.rules.diminishing(group);
    foreach (ref entry; target.diminishing)
        if (entry.group == group)
        {
            if (entry.active == 0 && entry.resets <= world.now)
                entry.uses = 0;
            return entry.uses < def.shares.length ? def.shares[entry.uses] : 0;
        }
    return def.shares.length ? def.shares[0] : 1;
}

private void countUse(ref Unit target, DiminishingId group) @safe
{
    foreach (ref entry; target.diminishing)
        if (entry.group == group)
        {
            entry.uses++;
            entry.active++;
            return;
        }
    target.diminishing ~= Diminishing(group, 1, 1);
}

private void endUse(World world, ref Unit target, DiminishingId group) @safe
{
    foreach (ref entry; target.diminishing)
        if (entry.group == group && --entry.active == 0)
            entry.resets = world.now + fromMs(world.rules.diminishing(group).resetMs);
}

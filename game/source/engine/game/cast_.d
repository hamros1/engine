/// From pressing a button to the spell leaving the caster.
module engine.game.cast_;

import engine.core.time : fromMs, Tick;
import engine.game.auras : breakAuras, hasAura;
import engine.game.control : MoveInput, travels;
import engine.game.defs;
import engine.game.events;
import engine.game.force : canBeForced;
import engine.game.forms : baseOf, cooldownKey, current, hasButton;
import engine.game.habits : feintOf, habitOf;
import engine.game.helpless : isHelpless, worksHelpless;
import engine.game.launch : launch, reachesSomebody, startCooldown;
import engine.game.marks : marksOn;
import engine.game.modifiers : modified;
import engine.game.places : leavesPlace, placeOf, whyNoPlace;
import engine.game.powers : costOf;
import engine.game.space;
import engine.game.travel : displace, wayOf;
import engine.game.unit;
import engine.game.world : World;
import engine.game.zones : clearCastZones, inZoneOf, zoneOf;
import std.algorithm : any, max, min;

/// Only defer checks that this step's movement can change. Casting and
/// cooldowns still go straight to the ordinary queue decision.
bool needsMovementDecision(const World world, const ref Unit caster, SpellId id,
    CastFailure reason, bool pendingJump) @safe
{
    import engine.game.movement : canTakeOff;
    if (caster.body_.medium != Medium.air && !pendingJump)
        return false;
    switch (reason)
    {
        case CastFailure.none:
        case CastFailure.cannotSee:
        case CastFailure.outOfRange:
        case CastFailure.notFacing:
        case CastFailure.notInSight:
        case CastFailure.moving:
        case CastFailure.notEnoughPower: // movement is tested before cost
            break;
        default:
            return false;
    }
    const spell = world.rules.spell(id);
    return breaksByMoving(world, caster, spell) &&
        (caster.body_.medium == Medium.air || canTakeOff(world.map, world.rules.movement,
            caster.body_, limitsOf(world, caster)));
}

/// Apply the check made at admission. True if the request took the queue slot.
package bool requestCast(World world, ref Unit caster, SpellId spell, UnitId target, uint request, CastFailure reason,
    MoveInput travelInput = MoveInput.init) @safe
{
    if (reason == CastFailure.none)
    {
        caster.waitingStop = WaitingStop.init;
        begin(world, caster, spell, target, request, travelInput);
        return false;
    }
    if (mayQueue(world, caster, spell, reason))
    {
        Cast waiting = {spell: spell, target: target, request: request, travelInput: travelInput};
        caster.waitingStop = WaitingStop.init;
        caster.queued = waiting;
        return true;
    }
    world.emit(CastFailed(caster.id, spell, reason, request));
    return false;
}

/// Only a queued launch after movement can pay and be replaced before its first step.
/// Look at actions still due in this pass. A possible hit never rolls here.
private bool competingHit(const World world, UnitId target) @safe
{
    foreach (ref other; world.units)
    {
        if (other.isCasting && other.cast_.ends <= world.now && world.rules.forcesTarget(other.cast_.spell)
            && (world.rules.zonesOf(other.cast_.spell).length ? inZoneOf(world, other.id, other.cast_.spell, world.unit(target))
                : other.cast_.target == target))
            return true;
        // Ready to start a wind-up is not due to hit. Apply the same cast
        // modifiers as begin without consuming a bonus or rolling an outcome.
        const queued = other.queued;
        if (queued.spell && queued.target == target && world.rules.forcesTarget(queued.spell)
            && readyAt(world, other, queued.spell) <= world.now
            && !timesOf(world, other, world.rules.spell(queued.spell)).castMs)
            return true;
    }
    return false;
}

/// Returns a contested voluntary start for revalidation at the end of the cast pass.
Cast updateCast(World world, ref Unit caster) @safe
{
    if (caster.isCasting)
    {
        lockOn(world, caster);
        const cast_ = caster.cast_;
        if ((caster.tookOff || caster.travelled || isCarried(caster)) && world.rules.spell(cast_.spell).castBreaks.has(CastBreak.move)
            || isMoving(world, caster) && standsNow(world, caster))
            stopCast(world, caster, caster.id);
        else if (cast_.ends <= world.now || cast_.letGo && cast_.ripe <= world.now)
        {
            const reason = whyNot(world, caster, cast_.spell, cast_.target, true);
            const spell = world.rules.spell(cast_.spell);
            if (cast_.feint)
            {
                stopCast(world, caster, caster.id);
                startCooldown(world, caster, spell, feintOf(world.rules, caster, spell));
            }
            else if (reason == CastFailure.none)
            {
                caster.cast_ = Cast.init;
                const over = cast_.ends - cast_.ripe;
                caster.held = cast_.ripe.number && over.count ? min(1f, cast(float)(world.now - cast_.ripe).count / over.count) : 0;
                launch(world, caster, cast_.spell, cast_.target, cast_.request, cast_.bonuses, MoveInput.init, cast_.begins);
                caster.held = 0;
                clearCastZones(world, caster.id);
            }
            else
            {
                stopCast(world, caster, caster.id);
                if (spell.flags.has(SpellFlag.spentWhenEvaded) && isEvaded(reason))
                    startCooldown(world, caster, spell);
                else if (feintOf(world.rules, caster, spell) && isEvaded(reason))
                    startCooldown(world, caster, spell, feintOf(world.rules, caster, spell));
                world.emit(CastFailed(caster.id, cast_.spell, reason, cast_.request));
            }
        }
    }
    if (caster.queued.spell)
        caster.queued.spell = current(world, caster, caster.queued.spell);
    if (caster.queued.spell && readyAt(world, caster, caster.queued.spell) <= world.now)
    {
        auto queued = caster.queued;
        caster.queued = Cast.init;
        const reason = whyNot(world, caster, queued.spell, queued.target, false, true, queued.travelInput);
        if (reason == CastFailure.none && world.rules.displacement(queued.spell) && competingHit(world, caster.id))
            return queued;
        requestCast(world, caster, queued.spell, queued.target, queued.request, reason, queued.travelInput);
    }
    return Cast.init;
}

/// Is it the target's place that ended the cast, and not the caster's own state?
private bool isEvaded(CastFailure reason) pure nothrow @nogc @safe
{
    return reason == CastFailure.outOfRange || reason == CastFailure.notFacing || reason == CastFailure.notInSight || reason == CastFailure.cannotSee;
}

/// A press of the button whose spell is held lets it go, as soon as its wind-up is over. One in the cast of a spell with a feint makes it one,
/// and nobody else is told before the end. Is that what this press was?
/// A held cast takes no second press in its first moments. A feint is only a press that says it is one: on the way to the server presses bunch up,
/// so only the player's own client knows a hammered key from a second thought. Any other press during the cast does nothing.
package bool letsGo(const World world, ref Unit caster, SpellId pressed, bool again) @safe
{
    enum uint early = 300;                  // ours, ms
    if (!world.rules.exists(pressed))
        return false;
    // a second thought about something that never began, or is over, is no first one
    if (again && feintOf(world.rules, caster, world.rules.spell(pressed)) && (!caster.isCasting || baseOf(world.rules.spell(pressed)) != baseOf(world.rules.spell(caster.cast_.spell))))
        return true;
    if (!caster.isCasting)
        return false;
    const feints = feintOf(world.rules, caster, world.rules.spell(caster.cast_.spell)) > 0;
    if (!caster.cast_.ripe.number && !feints
        || baseOf(world.rules.spell(pressed)) != baseOf(world.rules.spell(caster.cast_.spell)))
        return false;
    if (feints)
        caster.cast_.feint |= again;
    else if (world.now >= caster.cast_.begins + fromMs(early))
        caster.cast_.letGo = true;
    return true;
}

/// Late enough in its cast, and with the target in sight: from then on the target cannot hide behind a wall.
/// A cast that lays down a place has its own moment for that.
private void lockOn(const World world, ref Unit caster) @safe
{
    auto on = &caster.cast_;
    if (world.rules.zonesOf(on.spell).any!(def => def.start == ZoneStart.beforeLaunch))
        return;
    const left = on.ends - world.now;
    if (!on.locked && left.count * 100 <= on.length.count * (100 - world.rules.tuning.lockPercent) && world.exists(on.target))
        on.locked = isClear(world, caster, world.unit(on.target));
}

/// Also ends the global cooldown that the cast started.
void stopCast(World world, ref Unit caster, UnitId by) @safe
{
    const spell = caster.cast_.spell;
    caster.cast_ = Cast.init;
    if (world.rules.spell(spell).globalCooldownMs)
        caster.globalCooldownEnds = world.now;
    clearCastZones(world, caster.id);
    world.emit(CastStopped(caster.id, spell, by));
}

/// Finishing: the cast time is over, so what was asked at the start is not asked again.
CastFailure whyNot(const World world, const ref Unit caster, SpellId id, UnitId targetId, bool finishing,
    bool afterMovement = false, MoveInput travelInput = MoveInput.init) @safe
{
    if (const reason = whyHelpless(world, caster, id, finishing))
        return reason;
    const spell = world.rules.spell(id);
    // A missing direction cannot reserve a queue slot, even on cooldown.
    if (auto effect = world.rules.displacement(id))
        if (effect.direction == DisplaceDirection.fromInput && !travels(travelInput.buttons))
            return CastFailure.cannotMove;
    if (!finishing)
    {
        if (caster.isCasting)
            return CastFailure.casting;
        if (spell.globalCooldownMs && caster.globalCooldownEnds > world.now)
            return CastFailure.globalCooldown;
        if (cooldownEnds(caster, spell) > world.now)
            return CastFailure.cooldown;
    }
    if (const reason = whyUnfit(world, caster, spell, finishing))
        return reason;

    // Once its place lies still, a cast no longer asks for the target, and whoever is anchored needs none.
    auto way = wayOf(world, caster, id, targetId);
    if (world.rules.needsTarget(id) && way is world.rules.displacement(id) && !(finishing && zoneOf(world, caster.id, id)))
    {
        if (!world.exists(targetId))
            return CastFailure.noTarget;
        const target = world.unit(targetId);
        const helps = world.rules.helps(id);
        if ((target.side == caster.side) != helps || targetId == caster.id && spell.flags.has(SpellFlag.othersOnly))
            return CastFailure.badTarget;
        if (target.alive == world.rules.raises(id))
            return target.alive ? CastFailure.badTarget : CastFailure.targetDead;
        if (!canSee(world, caster, target))
            return CastFailure.cannotSee;
        if (helps && pulls(world, id) && !canBeForced(world, target))
            return CastFailure.cannotMove;
        if (!inRange(world, caster, target, spell))
            return CastFailure.outOfRange;
        if (spell.flags.has(SpellFlag.facesTarget) && !faces(caster, target, world.rules.combat.castArc))
            return CastFailure.notFacing;
        if (!(finishing && caster.cast_.locked) && !spell.flags.has(SpellFlag.throughWalls) && !isClear(world, caster, target))
            return CastFailure.notInSight;
        if (spell.flags.has(SpellFlag.finisher) && caster.comboTarget != targetId)
            return CastFailure.needsComboPoints;
        if (spell.marks && !marksOn(world, caster.id, target))
            return CastFailure.needsMarks;
        import engine.game.effects : hasWhatIsSpent;
        import engine.game.wounds : bleedsFrom;
        if (spell.flags.has(SpellFlag.needsBleeding) && !bleedsFrom(world, caster.id, target))
            return CastFailure.needsBleeding;
        if (spell.flags.has(SpellFlag.needsWhatItSpends) && !hasWhatIsSpent(world, caster.id, target, id))
            return CastFailure.nothingToSpend;
        import engine.game.places : whyNoStep;
        if (const reason = whyNoStep(world, caster, target, spell))
            return reason;
    }
    if (!finishing && spell.flags.has(SpellFlag.needsSomebody) && !reachesSomebody(world, caster, spell))
        return CastFailure.noTarget;
    Body trial = caster.body_;
    if (way && !displace(world, trial, *way, targetId, 0, travelInput))
        return CastFailure.cannotMove;
    if (finishing ? isMoving(world, caster) && standsNow(world, caster)
        : isMoving(world, caster) && mustStand(world, caster, spell)
            || (isCarried(caster) || jumpsNow(world, caster) || afterMovement && (caster.tookOff || caster.travelled)) && breaksByMoving(world, caster, spell))
        return CastFailure.moving;
    return whyTooDear(world, caster, spell, finishing);
}

/// Does this spell have a wind-up that one must stand still for from its first moment?
bool mustStand(const World world, const ref Unit caster, const ref SpellDef spell) @safe
{
    return movingShare(world, caster, spell) <= 0 && breaksByMoving(world, caster, spell);
}

/// A step may be free for a while, but never a jump, a dash or being thrown.
private bool breaksByMoving(const World world, const ref Unit caster, const ref SpellDef spell) @safe
{
    return spell.castBreaks.has(CastBreak.move)
        && (spell.flags.has(SpellFlag.channelled) || timesOf(world, caster, spell).castMs);
}

private bool isCarried(const ref Unit unit) pure nothrow @nogc @safe
{
    return unit.body_.medium == Medium.air || unit.body_.travel.remaining > 0;
}

private bool jumpsNow(const World world, const ref Unit caster) @safe
{
    import engine.game.movement : canTakeOff;
    return caster.body_.jump && canTakeOff(world.map, world.rules.movement, caster.body_, limitsOf(world, caster));
}

/// How much of the cast allows steps, in percent.
double movingShare(const World world, const ref Unit caster, const ref SpellDef spell) @safe
{
    return hasAura(world, caster, AuraKind.castsMoving) ? 100 : modified(world.rules, caster, spell, SpellProperty.movingShare, spell.movingShare);
}

/// Has the running cast come to the part that a step breaks?
bool standsNow(const World world, const ref Unit caster) @safe
{
    const spell = world.rules.spell(caster.cast_.spell);
    if (!spell.castBreaks.has(CastBreak.move))
        return false;
    const left = caster.cast_.ends - world.now, share = movingShare(world, caster, spell);
    return share < 100 && left.count * 100 <= caster.cast_.length.count * (100 - share);
}

/// What the caster alone stands in the way with, whatever the target, the cooldowns and a cast that still runs. For the look of a button.
CastFailure whyUnusable(const World world, const ref Unit caster, SpellId id) @safe
{
    if (const reason = whyHelpless(world, caster, id))
        return reason;
    const spell = world.rules.spell(id);
    if (const reason = whyUnfit(world, caster, spell, false))
        return reason;
    return whyTooDear(world, caster, spell);
}

/// A cast that has begun may finish as what it was, though its button is something else by now.
private CastFailure whyHelpless(const World world, const ref Unit caster, SpellId id, bool finishing = false) @safe
{
    if (!world.rules.exists(id) || !hasButton(world, caster, baseOf(world.rules.spell(id))) || !finishing && current(world, caster, id) != id)
        return CastFailure.unknownSpell;
    if (!caster.alive)
        return CastFailure.dead;
    // Out of a stun a place only brings back. Leaving one takes a free moment.
    const lost = hasAura(world, caster, AuraKind.lost), wakes = !lost && habitOf(world.rules, caster, AuraKind.wakes, world.rules.spell(id)).there;
    if (!wakes && (!worksHelpless(world, caster, world.rules.spell(id)) || isHelpless(world, caster) && leavesPlace(world.rules, id) && !placeOf(world, caster.id, id)))
        return lost ? CastFailure.lost : CastFailure.stunned;
    const spell = world.rules.spell(id);
    return isForbidden(world, caster, spell) ? CastFailure.forbidden : CastFailure.none;
}

/// By an aura of its own, as a vow does.
bool isForbidden(const World world, const ref Unit caster, const ref SpellDef spell) @safe
{
    // whatever the button is now
    return habitOf(world.rules, caster, AuraKind.forbids, spell).there || habitOf(world.rules, caster, AuraKind.forbids, world.rules.spell(baseOf(spell))).there;
}

/// A friend who is held would not move, and the press would be wasted. An enemy is hit all the same.
private bool pulls(const World world, SpellId id) @safe
{
    foreach (ref effect; world.rules.effectsOf(id))
        if (effect.kind == EffectKind.pull)
            return true;
    return false;
}

private CastFailure whyUnfit(const World world, const ref Unit caster, const ref SpellDef spell, bool finishing) @safe
{
    if (const path = world.rules.displacement(spell.id))
        if (caster.pendingForce.distance || caster.body_.travel.remaining || limitsOf(world, caster).held || hasAura(world, caster, AuraKind.grounded)
            || caster.body_.medium != Medium.ground && !(path.fromAir && caster.body_.medium == Medium.air))
            return CastFailure.cannotMove;
    if (hasAura(world, caster, AuraKind.pacifySilence)
        || spell.flags.has(SpellFlag.silenceable) && (lockEnds(caster, spell.schools) > world.now || hasAura(world, caster, AuraKind.silence)))
        return CastFailure.lockedOut;
    if (const reason = whyNoPlace(world, caster, spell.id))
        return reason;
    if (hasNothingToGive(world, caster, spell))
        return CastFailure.needsShield;
    if (spell.flags.has(SpellFlag.outOfCombat) && caster.inCombat)
        return CastFailure.inCombat;
    if (!finishing && spell.flags.has(SpellFlag.needsStealth) && !hasAura(world, caster, AuraKind.stealth))
        return CastFailure.needsStealth;
    return CastFailure.none;
}

/// A shield to give away, if the spell does that.
private bool hasNothingToGive(const World world, const ref Unit caster, const ref SpellDef spell) @safe
{
    import engine.game.heal : hasShield;
    foreach (ref effect; world.rules.effectsOf(spell.id))
        if (effect.kind == EffectKind.moveShield)
            return !hasShield(world, caster, effect.affects);
    return false;
}

private CastFailure whyTooDear(const World world, const ref Unit caster, const ref SpellDef spell, bool finishing = false) @safe
{
    // What takes everything asks for its least only at the start. Heat cools during the cast.
    const paid = finishing && spell.flags.has(SpellFlag.usesAllPower);
    if (!paid && caster.powers[spell.power].whole < costOf(world, caster, spell))
        return CastFailure.notEnoughPower;
    return spell.flags.has(SpellFlag.finisher) && caster.comboPoints == 0 ? CastFailure.needsComboPoints : CastFailure.none;
}

bool mayQueue(const World world, const ref Unit caster, SpellId spell, CastFailure reason) @safe
{
    const waits = reason == CastFailure.casting || reason == CastFailure.globalCooldown || reason == CastFailure.cooldown;
    return waits && readyAt(world, caster, spell) <= world.now + fromMs(world.rules.tuning.queueMs);
}

struct CastTimes
{
    uint castMs, globalMs;
}

private double speedOf(const ref Unit caster, const ref SpellDef spell) @safe
{
    return spell.defense == Defense.magic ? caster.stat(Stat.castSpeed) / 100 : 1;
}

/// What the client expects before an answer.
CastTimes timesOf(const World world, const ref Unit caster, const ref SpellDef spell) @safe
{
    return timesOf(world, caster, spell, speedOf(caster, spell));
}

private CastTimes timesOf(const World world, const ref Unit caster, const ref SpellDef spell, double speed) @safe
{
    // Nothing makes it shorter than the floor. Whose row is shorter keeps its row, as Spell::TriggerGlobalCooldown in TrinityCore.
    const floor = min(world.rules.combat.globalCooldownMinMs, spell.globalCooldownMs);
    const blows = spell.defense == Defense.melee ? 1 - caster.stat(Stat.blowHaste) / 100 : 1;
    const globalMs = spell.globalCooldownMs
        ? cast(uint) max(modified(world.rules, caster, spell, SpellProperty.globalCooldown, spell.globalCooldownMs) / speed * blows, floor) : 0;
    const castMs = cast(uint) max(0, modified(world.rules, caster, spell, SpellProperty.castTime, spell.castMs) / speed * (1 - caster.stat(Stat.castHaste) / 100));
    return CastTimes(castMs ? castMs + spell.holdMs : 0, globalMs);
}

private void begin(World world, ref Unit caster, SpellId id, UnitId target, uint request, MoveInput travelInput) @safe
{
    const spell = world.rules.spell(id);
    const speed = speedOf(caster, spell);
    if (!spell.flags.has(SpellFlag.keepsStealth))
        breakAuras(world, caster, AuraBreak.casting);
    const times = timesOf(world, caster, spell, speed);
    if (times.globalMs)
        caster.globalCooldownEnds = world.now + fromMs(times.globalMs);
    import engine.game.bite : eat;
    if (const by = eat(world, caster, spell))
    {
        world.emit(CastStopped(caster.id, id, by));
        world.emit(CastFailed(caster.id, id, CastFailure.eaten, request));
        return;
    }
    import engine.game.auras : castBonuses;
    auto bonuses = castBonuses(world, caster, spell);
    const castMs = times.castMs;
    if (castMs == 0)
    {
        launch(world, caster, id, target, request, bonuses, travelInput);
        return;
    }
    caster.cast_ = Cast(id, target, world.now + fromMs(castMs), 0, fromMs(castMs), request, false, bonuses, MoveInput.init, world.now);
    import engine.game.verdicts : acted;
    acted(world, caster);
    if (spell.holdMs)
        caster.cast_.ripe = world.now + fromMs(castMs - spell.holdMs);
    world.emit(CastStarted(caster.id, id, target, castMs, request));
}

private Tick readyAt(const World world, const ref Unit caster, SpellId id) @safe
{
    const spell = world.rules.spell(id);
    Tick ready = cooldownEnds(caster, spell);
    if (caster.isCasting)
        ready = max(ready, caster.cast_.ends);
    if (spell.globalCooldownMs)
        ready = max(ready, caster.globalCooldownEnds);
    return ready;
}

/// Without the global cooldown.
Tick cooldownEnds(const ref Unit caster, const ref SpellDef spell) @safe
{
    import engine.game.uses : stored;
    const left = stored(caster, spell);
    const missing = spell.maxUses ? spell.takesUses - left.count : 0;
    Tick ends = missing > 0 ? left.next + fromMs(baseOf(spell) in caster.together ? 0 : spell.rechargeMs * (missing - 1)) : Tick.init;
    foreach (ref entry; caster.cooldowns)
        if (entry.spell == cooldownKey(spell))
            ends = max(ends, entry.ends);
    return ends;
}

/// From when on neither its cooldown nor a locked school is in the way.
Tick freeFrom(const World world, const ref Unit caster, SpellId id) @safe
{
    const spell = world.rules.spell(id);
    const locked = spell.flags.has(SpellFlag.silenceable) ? lockEnds(caster, spell.schools) : Tick.init;
    return max(cooldownEnds(caster, spell), locked);
}

private Tick lockEnds(const ref Unit caster, Schools schools) @safe
{
    Tick ends;
    foreach (school, until; caster.lockedUntil)
        if (schools.has(cast(School) school))
            ends = max(ends, until);
    return ends;
}

/// A landed hit reserves one victim. The path begins after this step's ordinary movement.
module engine.game.force;

import engine.core.math : length, normalized, Vec3;
import engine.game.auras : hasAura;
import engine.game.defs : AuraKind, DisplaceDirection, SpellEffectDef;
import engine.game.launch : trigger;
import engine.game.movement : capsuleAt;
import engine.game.space : limitsOf;
import engine.game.travel : beginTravel, endTravel;
import engine.game.unit : Body, PendingForce, Thrown, Unit;
import engine.game.world : World;
import std.algorithm : min;

@safe:

/// It can be moved by others at all, and is free to go.
bool canBeForced(const World world, const ref Unit victim)
{
    return isFree(world, victim) && !hasAura(world, victim, AuraKind.unmoved);
}

/// Nothing holds the unit, and nobody has thrown it already. Its own leap, which begins at the end of this step, is no throw.
private bool isFree(const World world, const ref Unit victim)
{
    return (!victim.pendingForce.distance || victim.pendingForce.by == victim.id) && !victim.forcedStep && !victim.body_.travel.forced && !victim.thrown.onWall
        && !limitsOf(world, victim).held;
}

/// Capture eligibility before damage can remove a root or break a shield.
PendingForce prepareForce(const World world, const ref Unit source, const ref Unit victim,
    const ref SpellEffectDef effect)
{
    if (!canBeForced(world, victim))
        return PendingForce.init;
    auto delta = victim.body_.position - source.body_.position;
    delta.z = 0;
    const distance = length(delta);
    if (!distance)
        return PendingForce.init;
    const away = delta / distance * effect.travelSpeed;
    if (effect.direction == DisplaceDirection.towardCaster)
    {
        const way = distance - world.rules.combat.combatReach;
        return way > 0 ? PendingForce(away * -1, effect.travelDistance ? min(way, effect.travelDistance) : way, effect.travelSpeed, source.id) : PendingForce.init;
    }
    return PendingForce(away, effect.travelDistance, effect.travelSpeed, source.id, effect.triggerSpell);
}

/// Try the replacement on a copy. A blocked shove never stops an existing path.
private bool eligible(const World world, const ref Unit victim, PendingForce force, out Body trial)
{
    import engine.game.puppets : isLedBy;
    if (!victim.alive || victim.body_.travel.forced || limitsOf(world, victim).held && !isLedBy(world, victim, force.by))
        return false;
    trial = victim.body_;
    if (trial.travel.remaining)
        endTravel(trial);
    return beginTravel(world.map, world.rules.movement, trial, force.velocity, force.distance, 0, force.speed, true);
}

void offerForce(const World world, ref Unit victim, PendingForce force)
{
    Body trial;
    if (victim.pendingForce.distance && (victim.pendingForce.by != victim.id || force.by == victim.id))
        return;
    if (eligible(world, victim, force, trial))
        victim.pendingForce = force;
    else if (force.onWall && canBeForced(world, victim) && atWall(world, victim, force.velocity))
        victim.thrown = Thrown(force.onWall, force.by, force.velocity, true);
}

/// Does it touch something solid in that direction, too high to walk over? A steep slope begins further away up there, so it is no wall.
bool atWall(const World world, const ref Unit unit, Vec3 direction)
{
    return atWall(world, unit.body_.position, direction);
}

bool atWall(const World world, Vec3 feet, Vec3 direction)
{
    enum float near = 0.05f, touching = 1e-4f;      // ours, yards
    const rules = world.rules.movement;
    const there = feet + normalized(direction) * near + Vec3(0, 0, rules.stepHeight);
    const contact = world.map.deepest(capsuleAt(rules, there));
    return contact.depth > touching && contact.normal.z < rules.slopeCosine;
}

/// Right after the unit has moved: a throw that a wall has stopped. A ledge, a stun or the end of the way are none.
void strikeWall(World world, ref Unit unit)
{
    const thrown = unit.thrown;
    if (!thrown.onWall || !thrown.atWall && unit.body_.travel.forced && unit.body_.travel.remaining > 0)
        return;
    unit.thrown = Thrown.init;
    if (unit.alive && (thrown.atWall || unit.forcedStep) && atWall(world, unit, thrown.direction))
        trigger(world, world.unit(thrown.by), thrown.onWall, unit.id);
}

/// Ours. A blow from further away carries its caster there. Whoever is held cannot leap, and reaches only their neighbour, see inRange.
void leapIn(const World world, ref Unit unit, const ref Unit target)
{
    enum float beside = 3, speed = 40;      // ours, yards from middle to middle, and yards a second
    Vec3 way = target.body_.position - unit.body_.position;
    way.z = 0;
    const gap = length(way), near = beside + world.rules.moreReach(target.class_);
    if (gap > near && !unit.body_.travel.remaining && isFree(world, unit))       // nobody else does it to them
        offerForce(world, unit, PendingForce(way / gap * speed, gap - near, speed, unit.id));
}

/// Where a leap that begins at the end of this step will end, or where the unit stands.
Vec3 landingOf(const ref Unit unit)
{
    const leap = unit.pendingForce;
    return leap.distance && leap.by == unit.id ? unit.body_.position + leap.velocity / leap.speed * leap.distance : unit.body_.position;
}

void settleForces(World world)
{
    foreach (ref unit; world.units)
    {
        const force = unit.pendingForce;
        if (!force.distance)
            continue;
        unit.pendingForce = PendingForce.init;
        Body trial;
        if (!world.ended && eligible(world, unit, force, trial))
        {
            unit.body_ = trial;
            unit.thrown = Thrown(force.onWall, force.by, force.velocity);
            unit.recordStart();
        }
    }
}

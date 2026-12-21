/// A landed hit reserves one victim. The path begins after this step's ordinary movement.
module engine.game.force;

import engine.core.math : length, Vec3;
import engine.game.defs : SpellEffectDef;
import engine.game.space : limitsOf;
import engine.game.travel : beginTravel, endTravel;
import engine.game.unit : Body, PendingForce, Unit;
import engine.game.world : World;

@safe:

/// Capture eligibility before damage can remove a root or break a shield.
PendingForce prepareForce(const World world, const ref Unit source, const ref Unit victim,
    const ref SpellEffectDef effect)
{
    if (victim.pendingForce.distance || victim.forcedStep || victim.body_.travel.forced
        || limitsOf(world, victim).held)
        return PendingForce.init;
    auto delta = victim.body_.position - source.body_.position;
    delta.z = 0;
    const distance = length(delta);
    if (!distance)
        return PendingForce.init;
    return PendingForce(delta / distance * effect.travelSpeed, effect.travelDistance, effect.travelSpeed);
}

/// Try the replacement on a copy. A blocked shove never stops an existing path.
private bool eligible(const World world, const ref Unit victim, PendingForce force, out Body trial)
{
    if (!victim.alive || victim.body_.travel.forced || limitsOf(world, victim).held)
        return false;
    trial = victim.body_;
    if (trial.travel.remaining)
        endTravel(trial);
    return beginTravel(world.map, world.rules.movement, trial, force.velocity, force.distance, 0, force.speed, true);
}

void offerForce(const World world, ref Unit victim, PendingForce force)
{
    Body trial;
    if (!victim.pendingForce.distance && eligible(world, victim, force, trial))
        victim.pendingForce = force;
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
            unit.recordStart();
        }
    }
}

/// Ours. Somebody walks as another walks. The server carries them in short paths, as with a throw, so that no client has to guess.
module engine.game.puppets;

import engine.core.math : length, Vec3;
import engine.core.time : ticksPerSecond;
import engine.game.auras : hasAura;
import engine.game.defs : AuraKind;
import engine.game.unit : PendingForce, Unit, UnitId;
import engine.game.world : World;
import std.algorithm : canFind;

@safe:

/// Is this unit's body in the hands of that one?
bool isLedBy(const World world, const ref Unit unit, UnitId who)
{
    return leaderOf(world, unit) == who && who;
}

/// The oldest wins, if there are two.
private UnitId leaderOf(const World world, const ref Unit unit)
{
    foreach (ref aura; unit.auras)
        if (aura.effects.canFind!((ref const effect) => world.rules.effect(effect.def).aura == AuraKind.puppet))
            return aura.caster;
    return UnitId.init;
}

/// After everybody has walked. A short path the way its leader came in this step, on foot or carried by a spell. The next begins one step after it is over, since a
/// step tells of one path only, so each is as much faster as makes up for that step.
void lead(World world, ref Unit unit)
{
    enum float steps = 8, least = 0.5f;     // ours, the length of a path in steps, and yards a second
    const who = leaderOf(world, unit);
    if (!who || !unit.alive || unit.body_.travel.remaining || unit.forcedStep || unit.pendingForce.distance || hasAura(world, unit, AuraKind.unmoved) || hasAura(world, unit, AuraKind.shutOut)
        || !world.exists(who) || !world.unit(who).alive)
        return;
    auto way = world.unit(who).came * ticksPerSecond;       // not its velocity, which it also has against a wall
    way.z = 0;
    const speed = length(way);
    if (speed >= least)
        unit.pendingForce = PendingForce(way * ((steps + 1) / steps), speed * (steps + 1) / ticksPerSecond, speed * (steps + 1) / steps, who);
}

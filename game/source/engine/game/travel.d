/// A fixed horizontal path, shared by admission, simulation and replay.
module engine.game.travel;

import engine.core.math : length, Vec3;
import engine.core.time : ticksPerSecond;
import engine.game.collision : CollisionMap;
import engine.game.defs : DisplaceDirection, MovementDef, SpellEffectDef;
import engine.game.world : World;
import engine.game.sweep : sweep;
import engine.game.unit : Body, Medium, Travel, UnitId;
import std.algorithm : min;

/// Only the selected enemy supplies the direction. The caster receives the effect.
bool displace(const World world, ref Body body_, const ref SpellEffectDef effect, UnitId anchor, uint request) @safe
{
    const delta = world.unit(anchor).body_.position - body_.position;
    const flat = Vec3(delta.x, delta.y, 0);
    const gap = length(flat);
    if (!gap)
        return false;
    const away = effect.direction == DisplaceDirection.awayFromTarget;
    const distance = away ? effect.travelDistance : gap - world.rules.combat.combatReach;
    const velocity = (flat / gap) * (away ? -effect.travelSpeed : effect.travelSpeed);
    return beginTravel(world.map, world.rules.movement, body_, velocity, distance, request, effect.travelSpeed);
}

pure nothrow @nogc @safe:

void endTravel(ref Body body_)
{
    body_.travel = Travel(Vec3.init, 0, body_.travel.serial, body_.travel.request);
    body_.velocity = Vec3.init;
}

void advanceTravel(const CollisionMap map, const ref MovementDef rules, ref Body body_)
{
    auto path = &body_.travel;
    // Subtract whole ticks, so an exact multiple cannot leave a phantom step.
    const fraction = min(path.remaining, 1f);
    const goal = body_.position + path.velocity / ticksPerSecond * fraction;
    body_.velocity = path.velocity;
    path.remaining -= fraction;
    if (!sweep(map, rules, body_.position, goal) || path.remaining <= 0)
        endTravel(body_);
}

/// Try the first tick on a copy. A refusal must leave even a pending jump untouched.
bool beginTravel(const CollisionMap map, const ref MovementDef rules, ref Body body_,
    Vec3 velocity, float distance, uint request, float speed = 0)
{
    if (body_.medium != Medium.ground || body_.travel.remaining || distance <= 0
        || !length(velocity) || map.waterAbove(body_.position) > rules.swimDepth)
        return false;
    Body test = body_;
    if (!speed)
        speed = length(velocity);
    const ticks = cast(float)(cast(double) distance * ticksPerSecond / speed);
    const path = Travel(velocity, ticks, body_.travel.serial + 1, request);
    test.travel = path;
    advanceTravel(map, rules, test);
    if (test.position.x == body_.position.x && test.position.y == body_.position.y)
        return false;
    body_.travel = path;
    return true;
}

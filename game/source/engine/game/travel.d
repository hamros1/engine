/// A fixed horizontal path, shared by admission, simulation and replay.
module engine.game.travel;

import engine.core.math : length, Vec3;
import engine.core.time : fromMs, ticksPerSecond;
import engine.game.collision : CollisionMap;
import engine.game.control : MoveInput, moveOf;
import engine.game.defs : DisplaceDirection, MovementDef, SpellEffectDef;
import engine.game.world : World;
import engine.game.sweep : sweep;
import engine.game.unit : Body, Medium, Travel, Unit, UnitId;
import std.algorithm : min;

/// Direction comes from the press or a validated anchor. Always move the caster.
bool displace(const World world, ref Body body_, const ref SpellEffectDef effect, UnitId anchor,
    uint request, MoveInput travelInput = MoveInput.init) @safe
{
    Vec3 velocity;
    float distance;
    if (!resolveTravel(world, body_, effect, anchor, travelInput, velocity, distance))
        return false;
    return beginTravel(world.map, world.rules.movement, body_, velocity, distance, request, effect.travelSpeed, false,
        cast(ubyte) fromMs(effect.travelWaitMs).count, effect.travelStart);
}

/// How far the path of this spell leads from here, in yards. For its picture.
float pathLength(const World world, const ref Unit unit, const ref SpellEffectDef effect, UnitId anchor) @safe
{
    Vec3 velocity;
    float distance = effect.travelDistance;
    if (effect.direction != DisplaceDirection.fromInput && world.exists(anchor))
        resolveTravel(world, unit.body_, effect, anchor, MoveInput.init, velocity, distance);
    return distance;
}

private bool resolveTravel(const World world, const ref Body body_, const ref SpellEffectDef effect,
    UnitId anchor, MoveInput input, out Vec3 velocity, out float distance) @safe
{
    if (effect.direction == DisplaceDirection.fromInput)
    {
        const direction = moveOf(input).direction;
        const size = length(direction);
        if (!(size > 0) || direction.z)
            return false;
        velocity = (direction / size) * effect.travelSpeed;
        distance = effect.travelDistance;
        return true;
    }
    const delta = world.unit(anchor).body_.position - body_.position;
    const flat = Vec3(delta.x, delta.y, 0);
    const gap = length(flat);
    if (!gap)
        return false;
    const away = effect.direction == DisplaceDirection.awayFromTarget;
    distance = away ? effect.travelDistance : gap - world.rules.combat.combatReach;
    velocity = (flat / gap) * (away ? -effect.travelSpeed : effect.travelSpeed);
    return true;
}

pure nothrow @nogc @safe:

void endTravel(ref Body body_)
{
    const falling = body_.travel.forced && body_.medium == Medium.air;
    body_.travel = Travel(Vec3.init, 0, body_.travel.serial, body_.travel.request);
    body_.velocity = Vec3(0, 0, falling ? body_.velocity.z : 0);
}

void advanceTravel(const CollisionMap map, const ref MovementDef rules, ref Body body_)
{
    auto path = &body_.travel;
    if (path.wait)
    {
        --path.wait;
        body_.velocity = Vec3.init;
        return;
    }
    // Subtract whole ticks, so an exact multiple cannot leave a phantom step.
    const fraction = min(path.remaining, 1f);
    const speed = path.velocity * paceOf(*path, fraction);
    const goal = body_.position + speed / ticksPerSecond * fraction;
    body_.velocity = speed;
    path.remaining -= fraction;
    const result = sweep(map, rules, body_.position, goal);
    body_.position = result.end;
    if (!result.reached || (path.forced && result.contact) || path.remaining <= 0)
        endTravel(body_);
}

/// Of the average speed, during the next ticks of the path. The whole always takes the same time and covers the same way.
private float paceOf(const Travel path, float ticks)
{
    if (path.start == 1)
        return 1;
    const from = path.length - path.remaining;
    return path.start + (1 - path.start) * (2 * from + ticks) / path.length;
}

/// Try the first tick on a copy. A refusal must leave even a pending jump untouched.
bool beginTravel(const CollisionMap map, const ref MovementDef rules, ref Body body_,
    Vec3 velocity, float distance, uint request, float speed = 0, bool forced = false,
    ubyte wait = 0, float start = 1)
{
    if ((body_.medium != Medium.ground && !(forced && body_.medium == Medium.air))
        || body_.travel.remaining || distance <= 0
        || !length(velocity) || map.waterAbove(body_.position) > rules.swimDepth)
        return false;
    Body test = body_;
    if (!speed)
        speed = length(velocity);
    const ticks = cast(float)(cast(double) distance * ticksPerSecond / speed);
    auto path = Travel(velocity, ticks, body_.travel.serial + 1, request, forced, 0, ticks, start);
    test.travel = path;
    import engine.game.movement : stepBody, MoveLimits;
    stepBody(map, rules, test, MoveLimits.init);
    if (test.position.x == body_.position.x && test.position.y == body_.position.y)
        return false;
    path.wait = wait;
    body_.travel = path;
    return true;
}

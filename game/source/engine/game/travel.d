/// A fixed horizontal path, shared by admission, simulation and replay.
module engine.game.travel;

import engine.core.math : length, Vec3;
import engine.core.time : ticksPerSecond;
import engine.game.collision : CollisionMap;
import engine.game.defs : MovementDef;
import engine.game.sweep : sweep;
import engine.game.unit : Body, Medium, Travel;
import std.algorithm : min;

pure nothrow @nogc @safe:

void endTravel(ref Body body_)
{
    body_.travel = Travel(Vec3.init, 0, body_.travel.serial);
    body_.velocity = Vec3.init;
}

void advanceTravel(const CollisionMap map, const ref MovementDef rules, ref Body body_)
{
    auto path = &body_.travel;
    const speed = length(path.velocity);
    const distance = min(path.remaining, speed / ticksPerSecond);
    const goal = body_.position + (path.velocity / speed) * distance;
    body_.velocity = path.velocity;
    path.remaining -= distance;
    if (!sweep(map, rules, body_.position, goal) || path.remaining <= 0)
        endTravel(body_);
}

/// Try the first tick on a copy. A refusal must leave even a pending jump untouched.
bool beginTravel(const CollisionMap map, const ref MovementDef rules, ref Body body_,
    Vec3 velocity, float distance, uint request)
{
    if (body_.medium != Medium.ground || body_.travel.remaining || distance <= 0
        || !length(velocity) || map.waterAbove(body_.position) > rules.swimDepth)
        return false;
    Body test = body_;
    const path = Travel(velocity, distance, body_.travel.serial + 1, request);
    test.travel = path;
    advanceTravel(map, rules, test);
    if (test.position.x == body_.position.x && test.position.y == body_.position.y)
        return false;
    body_.travel = path;
    return true;
}

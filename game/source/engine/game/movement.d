/// How one body moves in one step. The client runs the same function to predict its own player.
module engine.game.movement;

import engine.core.math : dot, length, lengthSquared, normalized, Vec3;
import engine.core.time : fromMs, ticksPerSecond;
import engine.game.collision : Capsule, CollisionMap;
import engine.game.defs : MovementDef;
import engine.game.unit : Body, Medium, Takeoff;
import std.algorithm : max, min;
import std.math : ceil, cos, sin;

/// What a player wants the body to do, from now until the next one.
struct Move
{
    Vec3 direction;
    float facing = 0;
    bool jump;
    bool walks;             /// instead of running
    Takeoff takeoff;        /// of its jump
}

/// Only finite numbers may come in.
void steer(ref Body body_, const Move move, bool mayTurn) pure nothrow @nogc @safe
{
    const squared = lengthSquared(move.direction);
    body_.direction = squared > 1e-6f && squared < float.infinity ? normalized(move.direction) : Vec3.init;
    if (mayTurn)
        body_.facing = move.facing;
    if (move.jump)
        body_.takeoff = move.takeoff;
    body_.jump |= move.jump;
    body_.walks = move.walks;
}

/// What auras allow. 0 and 1 are the usual values.
struct MoveLimits
{
    bool held;              /// by a root or a stun
    float forward = 1;      /// factors on the speeds
    float backward = 1;
    bool grounded;          /// no spell carries it, and so no jump out of a path does
}

private enum float stepSeconds = 1.0f / ticksPerSecond;

/// Could a jump requested now take off? Resolve only the medium, on a copy.
bool canTakeOff(const CollisionMap map, const ref MovementDef rules, Body body_, MoveLimits limits)
    pure nothrow @nogc @safe
{
    return !body_.travel.remaining && canTakeOff(map, rules, body_, map.waterAbove(body_.position), !limits.held);
}

/// Resolve water entry and exit even on steps without a jump.
private bool canTakeOff(const CollisionMap map, const ref MovementDef rules, ref Body body_, float depth, bool jumps)
    pure nothrow @nogc @safe
{
    enum float atSurface = 0.2f;
    if (depth > rules.swimDepth)
        body_.medium = Medium.water;
    else if (body_.medium == Medium.water && !(jumps && depth > 0))
        land(map, rules, body_);
    return jumps && (body_.medium == Medium.ground ||
        (body_.medium == Medium.air && (body_.ledge || rules.airJumpSpeed > 0 && !body_.airJumped)) ||
        (body_.medium == Medium.water && depth < rules.swimDepth + atSurface));
}

/// True only if this step applied the impulse of a jump, even if it immediately collided.
bool stepBody(const CollisionMap map, const ref MovementDef rules, ref Body body_, MoveLimits limits)
    pure nothrow @nogc @safe
{
    scope (exit)
    {
        body_.airJumped &= body_.medium == Medium.air;
        body_.airTravelled &= body_.medium == Medium.air;
        body_.takeoff = Takeoff.init;
    }
    if (body_.travel.remaining)
    {
        import engine.game.travel : advanceTravel, braked, endTravel;
        if (leapsOut(rules, body_, limits))
        {
            fly(map, rules, body_, limits);
            return true;
        }
        if (braked(body_.direction, body_.travel))
            endTravel(body_);
        else if (limits.held)
        {
            endTravel(body_);
            if (body_.medium == Medium.air)
                fly(map, rules, body_, limits);
        }
        else if (body_.medium == Medium.air)
            advanceAirForce(map, rules, body_);
        else
            advanceTravel(map, rules, body_);
        return false;
    }
    const depth = map.waterAbove(body_.position);
    const jumps = canTakeOff(map, rules, body_, depth,
        (body_.jump || body_.remembers && depth <= rules.swimDepth) && !limits.held);       // water forgets it
    const fromLedge = body_.ledge > 0;
    remember(rules, body_, limits, jumps);

    final switch (body_.medium)
    {
        case Medium.water:
            return swim(map, rules, body_, limits, jumps, depth);
        case Medium.ground:
            if (jumps)
            {
                body_.airJumped = false;        // something may have put it on the ground since
                body_.medium = Medium.air;
                takeOff(body_, leaves(rules, body_, limits), rules.jumpSpeed);
                fly(map, rules, body_, limits);
                return true;
            }
            body_.velocity = wanted(rules, body_, limits, false);
            if (body_.velocity != Vec3.init)
                walk(map, rules, body_);
            if (body_.medium == Medium.air)
                body_.ledge = steps(rules.ledgeJumpMs);
            break;
        case Medium.air:
            if (jumps)          // where the keys point now, whatever threw it
            {
                takeOff(body_, leaves(rules, body_, limits), fromLedge ? rules.jumpSpeed : rules.airJumpSpeed);
                body_.airJumped = !fromLedge;
            }
            fly(map, rules, body_, limits);
            return jumps;
    }
    return false;
}

private ubyte steps(ushort ms) pure nothrow @nogc @safe
{
    return cast(ubyte) min(fromMs(ms).count, ubyte.max);
}

/// A press in the air with no jump left waits a moment for the ground. A hold, a throw and water forget it, and only a new press begins it again.
private void remember(const ref MovementDef rules, ref Body body_, MoveLimits limits, bool jumps) pure nothrow @nogc @safe
{
    const waits = !jumps && !limits.held && body_.medium == Medium.air;
    keepPress(rules, body_, waits);
    body_.ledge = waits && body_.ledge ? cast(ubyte)(body_.ledge - 1) : 0;
}

private void keepPress(const ref MovementDef rules, ref Body body_, bool waits) pure nothrow @nogc @safe
{
    body_.remembers = !waits ? 0 : body_.jump ? steps(rules.jumpMemoryMs) : body_.remembers ? cast(ubyte)(body_.remembers - 1) : 0;
    body_.jump = false;
}

/// A jump out of one's own path, on the ground or with the second jump. It goes on the way of the path. From its second step on, so that a press
/// together with the spell does not lose the spell. A slow counts, and whoever runs faster than that goes as fast as they run.
private bool leapsOut(const ref MovementDef rules, ref Body body_, MoveLimits limits) pure nothrow @nogc @safe
{
    import engine.game.travel : endTravel;

    const path = body_.travel;
    const may = path.leap > 0 && !path.forced && !limits.held && !limits.grounded;
    const first = body_.medium == Medium.ground;
    const leaps = may && (body_.jump || body_.remembers) && path.remaining < path.length
        && (first || rules.airJumpSpeed > 0 && !body_.airJumped);
    keepPress(rules, body_, may && !leaps);
    body_.ledge = 0;
    if (!leaps)
        return false;
    endTravel(body_);
    body_.medium = Medium.air;
    body_.airJumped = !first;
    takeOff(body_, normalized(path.velocity) * max(path.leap * limits.backward, rules.runSpeed * limits.forward), first ? rules.jumpSpeed : rules.airJumpSpeed);
    return true;
}

private void takeOff(ref Body body_, Vec3 way, float up) pure nothrow @nogc @safe
{
    body_.velocity = Vec3(way.x, way.y, up);
}

Capsule capsuleAt(const ref MovementDef rules, Vec3 feet) pure nothrow @nogc @safe
{
    return Capsule(feet, rules.bodyRadius, rules.bodyHeight);
}

pure nothrow @nogc @safe:

/// Does this direction, of length 1, lead backwards?
bool leadsBack(Vec3 direction, float facing)
{
    return direction.x * cos(facing) + direction.y * sin(facing) < -0.35f;
}

/// The way of a jump: where the keys of its press pointed, at the speed that is allowed now.
private Vec3 leaves(const ref MovementDef rules, const ref Body body_, MoveLimits limits)
{
    return body_.takeoff.given ? wanted(rules, body_, limits, false, body_.takeoff.direction, body_.takeoff.facing)
        : wanted(rules, body_, limits, false);
}

private Vec3 wanted(const ref MovementDef rules, const ref Body body_, MoveLimits limits, bool swims)
{
    return wanted(rules, body_, limits, swims, body_.direction, body_.facing);
}

/// Backward is slower, and nothing speeds it up. Sideways counts as forward.
private Vec3 wanted(const ref MovementDef rules, const ref Body body_, MoveLimits limits, bool swims, Vec3 direction, float facing)
{
    if (!swims)
        direction.z = 0;
    if (limits.held || lengthSquared(direction) < 1e-6f)
        return Vec3.init;
    direction = normalized(direction);
    const back = leadsBack(direction, facing);
    const forwardSpeed = (swims ? rules.swimSpeed : body_.walks ? rules.walkSpeed : rules.runSpeed) * limits.forward;
    const backSpeed = (swims ? rules.swimBackSpeed : rules.backSpeed) * limits.backward;
    return direction * (back ? min(backSpeed, forwardSpeed) : forwardSpeed);
}

private void walk(const CollisionMap map, const ref MovementDef rules, ref Body body_)
{
    const start = body_.position;
    const delta = body_.velocity * stepSeconds;
    Slide slide = slideAlong(map, rules, start, delta, true);
    if (gone(start, slide.end) < length(delta) * 0.99f)
    {
        // something is in the way: would it be passed a step higher?
        const lifted = start + Vec3(0, 0, rules.stepHeight);
        if (map.deepest(capsuleAt(rules, lifted)).depth == 0)
        {
            Vec3 end = slide.end;
            bool stands(Vec3 way)
            {
                const above = slideAlong(map, rules, lifted, way, true);
                const ground = groundUnder(map, rules, above.end, rules.stepHeight);
                const below = way == delta ? slide.end : slideAlong(map, rules, start, way, true).end;
                if (!ground.found || ground.normal.z < rules.slopeCosine || gone(start, above.end) <= gone(start, below) + 1e-4f)
                    return false;
                const there = above.end - Vec3(0, 0, ground.drop);
                enum float rise = 0.02f;        // ours: less is no rim but a corner that two ways round of it differ at
                if (way != delta && there.z < below.z + rise)
                    return false;
                end = there;
                return true;
            }
            // The ball under the feet stands on an edge only once its middle is near it, and a small step does not get there. So whoever is slower than a run asks as
            // a run does, and goes only as far as it takes to stand: WoW's client looks ahead as far at every speed too (AttemptStepUp)
            const run = rules.runSpeed * stepSeconds, small = length(delta);
            if (!stands(delta) && small < run * 0.999f && stands(delta * (run / small)))
                foreach (quarter; 1 .. 4)
                    if (run * quarter / 4 > small && stands(delta * (run * quarter / 4 / small)))
                        break;
            slide.end = end;
        }
    }
    body_.position = slide.end;
    land(map, rules, body_);
}

/// Somebody comes to be here from somewhere else, at rest: on the ground just below, or falling.
void arrive(const CollisionMap map, const ref MovementDef rules, ref Body body_, Vec3 place)
{
    import engine.game.travel : endTravel;

    endTravel(body_);
    body_.position = place;
    body_.velocity = Vec3.init;
    land(map, rules, body_);
}

/// Puts the body on the ground just below it, or lets it fall.
package void land(const CollisionMap map, const ref MovementDef rules, ref Body body_)
{
    const ground = groundUnder(map, rules, body_.position, rules.stepHeight);
    if (ground.found && ground.normal.z >= rules.slopeCosine)
    {
        body_.position.z -= ground.drop;
        body_.medium = Medium.ground;
    }
    else
        body_.medium = Medium.air;
}

private auto groundUnder(const CollisionMap map, const ref MovementDef rules, Vec3 feet, float distance)
{
    enum float margin = 0.05f;      // start a little higher, so that rounding cannot put the start below the ground
    auto ground = map.below(feet + Vec3(0, 0, rules.bodyRadius + margin), rules.bodyRadius, distance + margin);
    ground.drop -= margin;
    return ground;
}

/// Zero horizontal speed permits a direction choice, even after a collision.
private void airVelocity(const ref MovementDef rules, ref Body body_, MoveLimits limits)
{
    if (limits.held)
        body_.velocity.x = body_.velocity.y = 0;
    else if (body_.velocity.x == 0 && body_.velocity.y == 0)
    {
        const start = wanted(rules, body_, limits, false);
        body_.velocity.x = start.x;
        body_.velocity.y = start.y;
    }
}

private float afterGravity(const ref MovementDef rules, float before)
{
    return max(before - rules.gravity * stepSeconds, -rules.fallSpeedMax);
}

/// Only a possible end to flight. Actual contact still belongs to stepBody.
bool canLand(const CollisionMap map, const ref MovementDef rules, const ref Body body_)
{
    return afterGravity(rules, body_.velocity.z) <= 0 || map.waterAbove(body_.position) > rules.swimDepth;
}

private void fly(const CollisionMap map, const ref MovementDef rules, ref Body body_, MoveLimits limits)
{
    airVelocity(rules, body_, limits);
    const before = body_.velocity.z;
    body_.velocity.z = afterGravity(rules, before);
    const delta = Vec3(body_.velocity.x, body_.velocity.y, (before + body_.velocity.z) / 2) * stepSeconds;
    flightContact(map, rules, body_, delta);
}

private void flightContact(const CollisionMap map, const ref MovementDef rules, ref Body body_, Vec3 delta)
{
    const slide = slideAlong(map, rules, body_.position, delta, false);
    body_.position = slide.end;
    if (slide.floor && body_.velocity.z <= 0)
    {
        body_.medium = Medium.ground;
        body_.velocity = Vec3.init;
        return;
    }
    foreach (normal; slide.normals[0 .. slide.count])
    {
        const into = dot(body_.velocity, normal);
        if (into < 0)
            body_.velocity -= normal * into;
    }
}

private bool swim(const CollisionMap map, const ref MovementDef rules, ref Body body_, MoveLimits limits, bool jumps,
    float depth)
{
    if (jumps)
    {
        body_.velocity = leaves(rules, body_, limits);
        body_.velocity.z = rules.waterJumpSpeed;
        body_.medium = Medium.air;
        fly(map, rules, body_, limits);
        return true;
    }
    body_.velocity = wanted(rules, body_, limits, true);
    Vec3 delta = body_.velocity * stepSeconds;
    delta.z = min(delta.z, max(0, depth - rules.swimDepth - 0.01f));   // the surface holds it
    body_.position = slideAlong(map, rules, body_.position, delta, false).end;
    return false;
}

private float gone(Vec3 from, Vec3 to)
{
    Vec3 way = to - from;
    way.z = 0;
    return length(way);
}

private struct Slide
{
    Vec3 end;
    bool floor;             /// touched ground that can be stood on
    Vec3[4] normals;        /// of what else it touched
    size_t count;
}

/// Moves in steps shorter than the radius and gets pushed out of whatever it enters, which makes it slide along walls.
/// Walking, it is pushed straight up by ground and only sideways by everything steep, so that nobody climbs by pushing.
private Slide slideAlong(const CollisionMap map, const ref MovementDef rules, Vec3 from, Vec3 delta, bool walking)
{
    enum float touching = 1e-4f;
    Slide slide = {end: from};
    const steps = cast(int) ceil(length(delta) / (rules.bodyRadius / 2));
    foreach (_; 0 .. steps)
    {
        const before = slide.end;
        slide.end += delta * (1.0f / steps);
        bool free;
        foreach (attempt; 0 .. 8)
        {
            const contact = map.deepest(capsuleAt(rules, slide.end));
            if (contact.depth <= touching)
            {
                free = true;
                break;
            }
            const n = contact.normal;
            const isFloor = n.z >= rules.slopeCosine;
            slide.floor |= isFloor;
            if (!isFloor && slide.count < slide.normals.length)
                slide.normals[slide.count++] = n;
            if (!walking)
                slide.end += n * contact.depth;
            else if (isFloor)
                slide.end.z += contact.depth / n.z;
            else
            {
                const side = Vec3(n.x, n.y, 0);
                const share = length(side);
                if (share < 0.2f)
                    break;          // a low ceiling
                slide.end += side * (contact.depth / (share * share));
            }
        }
        if (!free)
        {
            slide.end = before;     // a corner too narrow to get out of
            return slide;
        }
    }
    return slide;
}

/// Replace XY only. The vertical chord and end speed are the same as in fly.
private void advanceAirForce(const CollisionMap map, const ref MovementDef rules, ref Body body_)
{
    import engine.game.sweep : firstContact, sweep;
    import engine.game.travel : endTravel;

    const before = body_.velocity.z;
    const after = afterGravity(rules, before);
    const dz = (before + after) / 2 * stepSeconds;
    const horizontal = body_.travel.velocity / ticksPerSecond;
    const budget = min(body_.travel.remaining, 1f);
    const chord = Vec3(horizontal.x, horizontal.y, dz) * budget;
    const hit = firstContact(map, rules, capsuleAt(rules, body_.position), chord);
    const used = budget * hit.fraction;
    body_.position += chord * hit.fraction;
    body_.travel.remaining -= budget;
    if (hit.floor)
    {
        body_.position.z -= hit.drop;
        body_.medium = Medium.ground;
        body_.velocity = body_.travel.velocity;
        if (hit.blocked)
            return endTravel(body_);
        const goal = body_.position + horizontal * (budget - used);
        const result = sweep(map, rules, body_.position, goal);
        body_.position = result.end;
        if (!result.reached || result.contact || body_.travel.remaining <= 0)
            endTravel(body_);
        return;
    }
    body_.velocity.z = after;
    if (!hit.blocked && body_.travel.remaining > 0)
        return;

    const carry = Vec3(body_.velocity.x, body_.velocity.y, 0);
    endTravel(body_);
    // No second steering decision. A side stops the shove, not the fall.
    auto residual = Vec3(0, 0, dz * (1 - used));
    const atContact = before + (after - before) * used;
    if (atContact * hit.normal.z < 0)
    {
        const time = (1 - used) * stepSeconds;
        auto tangent = Vec3(0, 0, atContact) - hit.normal * (atContact * hit.normal.z);
        body_.velocity = tangent;
        body_.velocity.z = max(tangent.z - rules.gravity * time, -rules.fallSpeedMax);
        tangent.z = (tangent.z + body_.velocity.z) / 2;
        residual = tangent * time;
    }
    if (used < 1)
        flightContact(map, rules, body_, residual);
    if (!hit.blocked && body_.medium == Medium.air && carry != Vec3.init)
    {
        const nextZ = (body_.velocity.z + afterGravity(rules, body_.velocity.z)) / 2;
        const next = Vec3(carry.x, carry.y, nextZ) * stepSeconds;
        if (!firstContact(map, rules, capsuleAt(rules, body_.position), next).blocked)
            body_.velocity += carry;
    }
}

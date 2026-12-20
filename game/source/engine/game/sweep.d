/// The connected, supported part of a horizontal movement.
module engine.game.sweep;

import engine.core.math : dot, length, Vec3;
import engine.game.collision : Capsule, CollisionMap, fromTriangle, Ground, Near, restOnTriangle, Triangle;
import engine.game.defs : MovementDef;
import std.algorithm : max, min;
import std.math : sqrt;

pure nothrow @nogc @safe:

// Ours. Precision of geometric comparisons in yards, never a minimum move distance.
private enum float precision = 1e-5f;

/// A separating plane at the closest pair bounds how far the whole axis may
/// advance. Recompute at the bound when the closest feature changes.
private bool clear(const ref Triangle t, Capsule body_, Vec3 delta, float slope)
{
    float at = 0;
    for (;;)
    {
        const shift = delta * at;
        const away = fromTriangle(body_.bottom + shift, body_.top + shift, t);
        const gap = length(away);
        if (gap < body_.radius - precision)
            return false;
        const closing = -dot(away, delta) / gap;
        if (gap <= body_.radius + precision && closing > precision * length(delta)
            && away.z < slope * gap)
            return false;
        if (closing <= 0 || closing * (1 - at) <= gap - body_.radius + precision)
            return true;
        const next = at + (gap - body_.radius) / closing;
        if (next <= at)
            return false;
        at = next;
    }
}

private bool supports(const ref Triangle t, Vec3 point, float radius, float slope)
{
    Ground floor;
    floor.drop = 2 * precision;
    restOnTriangle(point + Vec3(0, 0, radius + precision), radius, t, floor);
    return floor.found && floor.normal.z >= slope;
}

/// Intersect the interval of the chord with each deep part of a water box.
private bool dry(const CollisionMap map, Vec3 start, Vec3 delta, float depth)
{
    foreach (ref water; map.waterBoxes)
    {
        float first = 0, last = 1;
        bool inside(float p, float d, float low, float high)
        {
            if (!d)
                return p >= low && p <= high;
            const a = (low - p) / d, b = (high - p) / d;
            first = max(first, min(a, b));
            last = min(last, max(a, b));
            return first <= last;
        }
        const top = water.high.z - depth;
        if (top > water.low.z && inside(start.x, delta.x, water.low.x, water.high.x)
            && inside(start.y, delta.y, water.low.y, water.high.y)
            && inside(start.z, delta.z, water.low.z, top)
            && start.z + min(delta.z * first, delta.z * last) < top)
            return false;
    }
    return true;
}

/// For one triangle, interpolate the two support points on that triangle.
/// At every intermediate point the interpolated witness is within the ball,
/// with a normal inside the walkable cone. The sweep checks for penetration.
private bool connected(const CollisionMap map, const ref MovementDef rules, Vec3 start, Vec3 end)
{
    const r = rules.bodyRadius;
    const low = Vec3(min(start.x, end.x), min(start.y, end.y), min(start.z, end.z)) - Vec3(r, r, precision);
    const high = Vec3(max(start.x, end.x), max(start.y, end.y), max(start.z, end.z)) + Vec3(r, r, rules.bodyHeight);
    bool supported;
    foreach (ref t; Near(map, low, high))
    {
        if (!clear(t, Capsule(start, r, rules.bodyHeight), end - start, rules.slopeCosine))
            return false;
        if (!supported && supports(t, start, r, rules.slopeCosine) && supports(t, end, r, rules.slopeCosine))
            supported = true;
    }
    return supported && dry(map, start, end - start, rules.swimDepth);
}

/// Follow a slope, round a convex edge or cross a seam. Narrow the interval
/// left first so a later valid endpoint cannot hide a prior unsupported gap.
bool sweep(const CollisionMap map, const ref MovementDef rules, ref Vec3 feet, Vec3 goal)
{
    const flat = Vec3(goal.x - feet.x, goal.y - feet.y, 0);
    const distance = length(flat);
    if (!distance)
        return true;
    const slope = rules.slopeCosine;
    const rise = distance * sqrt(1 - slope * slope) / slope + precision;
    const r = rules.bodyRadius;
    const above = feet + flat + Vec3(0, 0, r + rise);
    // Walking may prefer a slightly lower, flatter triangle. A sweep needs
    // the actual upper surface where two different gradients meet.
    Ground ground;
    const spread = Vec3(r, r, r);
    foreach (ref t; Near(map, above - spread - Vec3(0, 0, rise * 2), above + spread))
    {
        Ground candidate;
        candidate.drop = rise * 2;
        restOnTriangle(above, r, t, candidate);
        if (candidate.found && (!ground.found || candidate.drop < ground.drop ||
            candidate.drop == ground.drop && candidate.normal.z > ground.normal.z))
            ground = candidate;
    }
    if (ground.found && ground.normal.z >= slope)
    {
        const end = Vec3(goal.x, goal.y, feet.z + (rise - ground.drop));
        if (connected(map, rules, feet, end))
        {
            feet = end;
            return true;
        }
    }
    const half = feet + flat * 0.5f;
    if (distance <= precision || half == feet || (half.x == goal.x && half.y == goal.y))
        return false;
    return sweep(map, rules, feet, half) && sweep(map, rules, feet, goal);
}

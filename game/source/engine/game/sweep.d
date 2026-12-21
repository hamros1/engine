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

private enum Chord { blocked, clear, contact }

/// A separating plane at the closest pair bounds how far the whole axis may
/// advance. Recompute at the bound when the closest feature changes.
private Chord clear(const ref Triangle t, Capsule body_, Vec3 delta, float slope)
{
    float at = 0;
    for (;;)
    {
        const shift = delta * at;
        const away = fromTriangle(body_.bottom + shift, body_.top + shift, t);
        const gap = length(away);
        if (gap < body_.radius - precision)
            return Chord.blocked;
        const closing = -dot(away, delta) / gap;
        if (gap <= body_.radius + precision && closing > precision * length(delta)
            && away.z < slope * gap)
            return at < 1 ? Chord.blocked : Chord.contact;
        if (closing <= 0)
            return Chord.clear;
        const advance = closing * (1 - at);
        if (advance <= gap - body_.radius + precision)
        {
            // A separating plane can just touch at the end of the chord.
            // Verify contact with the actual triangle at that endpoint.
            if (at == 1 || advance < gap - body_.radius - precision)
                return Chord.clear;
            at = 1;
            continue;
        }
        const next = at + (gap - body_.radius) / closing;
        if (next <= at)
            return Chord.blocked;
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
private float waterEntry(const CollisionMap map, Vec3 start, Vec3 delta, float depth)
{
    float entry = float.infinity;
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
            entry = min(entry, first);
    }
    return entry;
}

/// For one triangle, interpolate the two support points on that triangle.
/// At every intermediate point the interpolated witness is within the ball,
/// with a normal inside the walkable cone. The sweep checks for penetration.
private Chord connected(const CollisionMap map, const ref MovementDef rules, Vec3 start, Vec3 end)
{
    const r = rules.bodyRadius;
    const width = r + precision;
    const low = Vec3(min(start.x, end.x), min(start.y, end.y), min(start.z, end.z)) - Vec3(width, width, precision);
    const high = Vec3(max(start.x, end.x), max(start.y, end.y), max(start.z, end.z)) + Vec3(width, width, rules.bodyHeight);
    bool supported;
    auto result = Chord.clear;
    foreach (ref t; Near(map, low, high))
    {
        const part = clear(t, Capsule(start, r, rules.bodyHeight), end - start, rules.slopeCosine);
        if (part == Chord.blocked)
            return part;
        if (part == Chord.contact)
            result = part;
        if (!supported && supports(t, start, r, rules.slopeCosine) && supports(t, end, r, rules.slopeCosine))
            supported = true;
    }
    return supported && waterEntry(map, start, end - start, rules.swimDepth) > 1 ? result : Chord.blocked;
}

struct SweepResult
{
    Vec3 end;      /// Last supported point, including partial progress.
    bool reached;  /// The requested horizontal goal was reached.
    bool contact;  /// Closing contact confirmed at the end of a supported chord.
}

/// Follow a slope, round a convex edge or cross a seam. Narrow the interval
/// left first so a later valid endpoint cannot hide a prior unsupported gap.
SweepResult sweep(const CollisionMap map, const ref MovementDef rules, Vec3 feet, Vec3 goal)
{
    const flat = Vec3(goal.x - feet.x, goal.y - feet.y, 0);
    const distance = length(flat);
    if (!distance)
        return SweepResult(feet, true);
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
        const chord = connected(map, rules, feet, end);
        if (chord != Chord.blocked)
            return SweepResult(end, true, chord == Chord.contact);
    }
    const half = feet + flat * 0.5f;
    if (distance <= precision || half == feet || (half.x == goal.x && half.y == goal.y))
        return SweepResult(feet);
    const first = sweep(map, rules, feet, half);
    if (!first.reached || first.contact)
        return SweepResult(first.end, false, first.contact);
    return sweep(map, rules, first.end, goal);
}

/// Fraction of the proposed chord. A side can coincide with support.
package struct AirContact
{
    float fraction = 1;
    bool floor, blocked, unresolved;
    float drop = 0;
    Vec3 normal;
}

/// Like clear, but retain the first closing contact, including the floor.
/// Check the separating plane before advancing even around an edge.
private float approach(const ref Triangle t, Capsule body_, Vec3 delta, out Vec3 normal)
{
    enum attempts = 16; // ours, exhaustion ends the force at the last safe point
    float at = 0;
    foreach (_; 0 .. attempts)
    {
        const bottom = body_.bottom + delta * at;
        const top = body_.top + delta * at;
        const away = fromTriangle(bottom, top, t);
        const d = length(away);
        if (!(d >= body_.radius - 0.0001f)) // slideAlong's inherited contact tolerance
            break;
        const n = away / d;
        const closing = -dot(n, delta);
        const gap = min(0f, dot(n, top - bottom))
            - max(dot(n, t.a - bottom), dot(n, t.b - bottom), dot(n, t.c - bottom)) - body_.radius;
        if (d <= body_.radius + precision)
        {
            if (closing <= precision * length(delta))
                return float.infinity;
            normal = n;
            return at;
        }
        if (gap <= 0)
            break;
        if (closing <= 0 || closing * (1 - at) + precision < gap)
            return float.infinity;
        const next = min(1f, at + gap / closing);
        if (next <= at)
            break;
        at = next;
    }
    // Zero normal distinguishes an unresolved stop from free travel.
    return at;
}

package AirContact firstContact(const CollisionMap map, const ref MovementDef rules, Capsule body_, Vec3 delta)
{
    const r = body_.radius + precision;
    const low = body_.feet + Vec3(min(delta.x, 0f) - r, min(delta.y, 0f) - r, min(delta.z, 0f) - precision);
    const high = body_.feet + Vec3(max(delta.x, 0f) + r, max(delta.y, 0f) + r,
        max(delta.z, 0f) + body_.height + precision);
    const water = waterEntry(map, body_.feet, delta, rules.swimDepth);
    float first = water;
    Vec3 n;
    foreach (ref t; Near(map, low, high))
        first = min(first, approach(t, body_, delta, n));

    AirContact hit;
    if (first > 1)
        return hit;
    hit.fraction = first;
    const size = length(delta);
    hit.blocked = water <= 1 && (water - first) * size <= precision;
    // Compare every tie with the same minimum, independent of triangle order.
    foreach (ref t; Near(map, low, high))
    {
        const at = approach(t, body_, delta, n);
        if (at > 1 || (at - first) * size > precision)
            continue;
        if (n == Vec3.init)
        {
            hit.unresolved = hit.blocked = true;
            continue;
        }
        if (n.z >= rules.slopeCosine && delta.z <= 0)
        {
            enum margin = 0.0001f; // same contact tolerance as slideAlong
            Ground support;
            support.drop = 2 * margin;
            restOnTriangle(body_.bottom + delta * first + Vec3(0, 0, margin), body_.radius, t, support);
            if (support.found && support.normal.z >= rules.slopeCosine)
            {
                const drop = support.drop - margin;
                if (!hit.floor || drop < hit.drop)
                    hit.drop = drop;
                hit.floor = true;
                continue;
            }
        }
        hit.blocked = true;
        // Only a surface opposing vertical travel can redirect the residual fall.
        if (n.z * delta.z < hit.normal.z * delta.z)
            hit.normal = n;
    }
    return hit;
}

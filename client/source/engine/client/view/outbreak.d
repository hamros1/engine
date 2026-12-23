/// Light that breaks out of a body, and what breaks out of the ground when a place takes hold. Only pictures: every shape and factor is ours, and each
/// piece is a pure function of its number and its age.
module engine.client.view.outbreak;

import engine.client.view.kits : KitEffectDef;
import engine.client.view.shapes : crystal;
import engine.client.view.states : State;
import engine.core.math : cross, length, normalized, Vec3, Vec4;
import engine.scene.effects : EffectVertex;
import engine.scene.frame : Camera;
import std.algorithm : clamp, max, min;
import std.math : cos, PI, sin, sqrt;

private enum float golden = 2.39996f;       /// this angle from one to the next leaves no rows

/// Cones of light that turn slowly, each with a bright heart.
void shine(ref EffectVertex[] vertices, const ref State s, Vec3 from, const ref Camera camera)
{
    const row = s.row;
    const seconds = s.age / 1000;
    const core = row.colour * (s.light / 255), edge = row.edgeColour * (s.light / 255);
    foreach (i; 0 .. row.count)
    {
        const high = 1 - 2 * (i + 0.5f) / row.count, flat = sqrt(1 - high * high);
        const angle = i * golden + seconds * row.speed * (i % 2 ? 1 : -0.7f);
        const way = Vec3(cos(angle) * flat, sin(angle) * flat, high);
        const far = row.length * s.growth * (0.65f + 0.35f * sin(i * 5.1f)) * (0.85f + 0.15f * sin(seconds * 23 + i * 1.7f));
        const side = normalized(cross(way, normalized(camera.position - from)), camera.right);
        foreach (inner; 0 .. 2)
        {
            const wide = row.width * (inner ? 0.3f : 1) / 2, narrow = wide * 0.12f;
            const near = inner ? core : edge;
            const a = EffectVertex(from - side * narrow, Vec4(near.x, near.y, near.z, s.fade * (inner ? 0.95f : 0.6f)));
            const b = EffectVertex(from + side * narrow, a.colour);
            const c = EffectVertex(from + way * far - side * wide, Vec4(edge.x, edge.y, edge.z, 0));
            const d = EffectVertex(from + way * far + side * wide, c.colour);
            vertices ~= [a, b, c, c, b, d];
        }
    }
}

/// Places all over a circle, or a ring, for so many pieces.
Vec3[] scattered(Vec3 middle, float inner, float radius, uint count)
{
    auto places = new Vec3[count];
    foreach (i, ref place; places)
    {
        const out_ = sqrt(inner * inner + (radius * radius - inner * inner) * (i + 0.5f) / count), angle = i * golden;
        place = middle + Vec3(cos(angle), sin(angle), 0) * out_;
    }
    return places;
}

/// Pieces that shoot up and sink again, the farthest last: travel is how many milliseconds a yard takes.
void breakOut(ref EffectVertex[] vertices, const ref KitEffectDef row, const Vec3[] places, Vec3 from, float ms)
{
    foreach (i, at; places)
    {
        const age = ms - row.travel * length(at - from);
        if (age <= 0 || age >= row.durationMs)
            continue;
        const up = min(1, age / max(1u, row.riseMs)), down = row.fallMs ? min(1, (row.durationMs - age) / row.fallMs) : 1;
        const lean = Vec3(sin(i * 3.1f), cos(i * 5.7f), 0) * (row.spread / 100);
        const size = 0.55f + 0.45f * sin(i * 7.3f) * sin(i * 7.3f);
        crystal(vertices, row, at, normalized(Vec3(0, 0, 1) + lean), up * down * size, 1, 1);
    }
}

/// How long the last piece is still there.
float lastsMs(const ref KitEffectDef row, float farthest) pure nothrow @nogc @safe
{
    return row.durationMs + row.travel * farthest;
}

unittest // Of 40 pieces between 8 and 30 yards none lies inside, and the outermost begins 22 x 10 ms after the innermost could
{
    const places = scattered(Vec3(1, 2, 0), 8, 30, 40);
    foreach (at; places)
        assert(length(at - Vec3(1, 2, 0)) > 8 && length(at - Vec3(1, 2, 0)) < 30);
    KitEffectDef row = {durationMs: 400, riseMs: 80, fallMs: 200, travel: 10, length: 1, width: 0.2f};
    assert(lastsMs(row, 30) == 700);
    EffectVertex[] none, all;
    breakOut(none, row, places, Vec3(1, 2, 0), 80);
    breakOut(all, row, places, Vec3(1, 2, 0), 350);
    assert(!none.length && all.length == places.length * 24);
}

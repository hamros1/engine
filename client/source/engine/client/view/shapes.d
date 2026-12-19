/// Faceted, untextured shapes, in the same transparent pass as flashes and trails.
module engine.client.view.shapes;

import engine.client.view.attachments : Points;
import engine.client.view.states : State;
import engine.client.view.visuals : Kind, KitEffectDef, Point, Visual;
import engine.core.math : cross, normalized, Vec3, Vec4;
import engine.scene.effects : EffectVertex;
import std.math : cos, sin, PI;

private EffectVertex vertex(Vec3 at, Vec3 colour, float alpha)
{
    return EffectVertex(at, Vec4(colour.x, colour.y, colour.z, alpha));
}

/// Two pyramids with a common square, eight triangles.
void crystal(ref EffectVertex[] vertices, const ref KitEffectDef row, Vec3 base, Vec3 axis,
    float scale, float light, float alpha)
{
    const x = normalized(cross(axis, Vec3(0, 0, 1)), Vec3(1, 0, 0)) * (row.width * scale / 2);
    const y = cross(axis, x);
    const end = base + axis * (row.length * scale);
    const centre = (base + end) / 2;
    const c = row.colour * (light / 255), e = row.edgeColour * (light / 255);
    const rim = [x, y, -x, -y, x];
    foreach (i; 0 .. 4)
    {
        const a = vertex(centre + rim[i], i % 2 ? e : c, alpha);
        const b = vertex(centre + rim[i + 1], e, alpha);
        vertices ~= [vertex(base, e, alpha), a, b, a, b, vertex(end, c, alpha)];
    }
}

private Vec3 radial(float turn)
{
    const angle = 2 * float(PI) * turn;
    return Vec3(cos(angle), sin(angle), 0);
}

void bodyShape(ref EffectVertex[] vertices, const ref State s, const Points points)
{
    const row = s.row;
    const scale = s.size * s.growth;
    const up = Vec3(0, 0, 1);
    if (row.kind == Kind.spikes)
    {
        const height = row.length * scale;
        crystal(vertices, *row, points.feet - up * (row.length - height), up, s.size, s.light, s.fade);
    }
    else if (row.kind == Kind.tendrils)
        bindLegs(vertices, s, points);
    else if (row.kind == Kind.plates)
        cover(vertices, s, points);
    else if (row.kind == Kind.crystal && row.point == Point.feet)
    {
        foreach (i; 0 .. row.count)
        {
            const way = radial(float(i) / row.count);
            crystal(vertices, *row, points.feet + way * row.length, normalized(up + way),
                scale, s.light, s.fade);
        }
    }
    else if (row.kind == Kind.crystal && s.place < 3)
    {
        const axis = normalized(points.chest - points.feet, Vec3(0, 0, 1));
        foreach (i; 0 .. row.count)
        {
            // Interleave up to three rings and keep the face clear.
            const way = radial((i + s.place / 3f) / row.count);
            const base = points.chest - axis * (s.place * row.width);
            crystal(vertices, *row, base, normalized(way + axis * (row.width / row.length)),
                s.size * s.growth, s.pulse > 0 ? s.light : s.light / 2, s.fade);
        }
    }
}

/// Fixed at the launch position. The centre line stays on the gameplay radius even on critical hits.
void ring(ref EffectVertex[] vertices, const ref Visual v)
{
    const row = v.row;
    const up = Vec3(0, 0, 1);
    const fall = v.age - row.riseMs - row.durationMs;
    const height = v.age < row.riseMs ? v.age / row.riseMs : fall > 0 ? 1 - fall / row.fallMs : 1;
    foreach (i; 0 .. row.count)
    {
        const at = v.origin + radial(float(i) / row.count) * v.radius;
        crystal(vertices, *row, at - up * (row.length * (1 - height)), up, 1, 1, 1);
    }
}

private void quad(ref EffectVertex[] vertices, Vec3 a, Vec3 b, Vec3 c, Vec3 d, const ref State s)
{
    const core = s.row.colour * (s.light / 255), edge = s.row.edgeColour * (s.light / 255);
    const x = vertex(a, core, s.fade), y = vertex(b, edge, s.fade);
    const z = vertex(c, core, s.fade), w = vertex(d, edge, s.fade);
    vertices ~= [x, y, z, z, y, w];
}

private void bindLegs(ref EffectVertex[] vertices, const ref State s, const Points points)
{
    enum segments = 8; // ours, tessellation of one turn
    const width = s.row.width * s.size;
    const span = Vec3(0, 0, width);
    foreach (i; 0 .. s.row.count)
    {
        Vec3 last;
        foreach (j; 0 .. segments + 1)
        {
            const t = float(j) / segments;
            const way = radial(float(i) / s.row.count + t);
            const at = points.feet + way * (width * (2 + t)) + (points.chest - points.feet) * (t / 2);
            if (j)
                quad(vertices, last, last + span, at, at + span, s);
            last = at;
        }
    }
}

private void cover(ref EffectVertex[] vertices, const ref State s, const Points points)
{
    const row = s.row;
    const axis = normalized(points.chest - points.feet, Vec3(0, 0, 1));
    const half = axis * (row.width / 2);
    foreach (i; 0 .. row.count)
    {
        // Stagger the two belts and leave gaps so the torso and other auras remain visible.
        const way = radial(float(i) / row.count);
        const across = normalized(cross(axis, way)) * (row.length / 2);
        const at = points.chest + way * (row.length * (2 - s.growth)) - axis * (i % 2 * row.length);
        quad(vertices, at - across + half, at - across - half, at + across + half, at + across - half, s);
    }
}

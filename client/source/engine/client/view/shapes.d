/// Faceted, untextured shapes, in the same transparent pass as flashes and trails.
module engine.client.view.shapes;

import engine.client.view.attachments : Points;
import engine.client.view.states : State;
import engine.client.view.visuals : Kind, KitEffectDef;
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
    if (row.kind == Kind.crystal && s.place < 3)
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

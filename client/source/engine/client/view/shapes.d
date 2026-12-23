/// Faceted, untextured shapes, in the same transparent pass as flashes and trails.
module engine.client.view.shapes;

import engine.client.view.attachments : Points;
import engine.client.view.states : State;
import engine.client.view.visuals : Kind, KitEffectDef, Point, Visual;
import engine.core.math : cross, lerp, normalized, Vec3, Vec4;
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
    else if (row.kind == Kind.crystal && row.point == Point.shoulders)
    {
        if (!points.shouldersFound)
            return;
        // One after the other on each side, so that a single one also shows.
        const across = normalized(points.leftShoulder - points.shoulder, Vec3(0, 1, 0));
        const each = (row.count + 1) / 2;
        foreach (i; 0 .. row.count)
        {
            const outward = across * (i % 2 ? 1f : -1f);
            const axis = normalized(outward * (i / 2 + 1) + up * (each - i / 2));
            crystal(vertices, *row, i % 2 ? points.leftShoulder : points.shoulder, axis, scale, s.light, s.fade);
        }
    }
    else if (row.kind == Kind.crystal && row.point == Point.head)
    {
        if (!points.shouldersFound)
            return;
        // Horns in pairs. Each goes outwards and back first, and then turns up and ahead.
        const across = normalized(points.leftShoulder - points.shoulder, Vec3(0, 1, 0));
        const ahead = normalized(points.place.transformPoint(Vec3(1, 0, 0)) - points.feet, Vec3(1, 0, 0));
        foreach (i; 0 .. row.count)
        {
            const outward = across * (i % 2 ? 1f : -1f), less = 1 - 0.3f * (i / 2);
            const first = normalized(outward + up * (0.35f + 0.5f * (i / 2)) - ahead * 0.35f), next = normalized(outward * 0.25f + up + ahead * 0.45f);
            const base = points.head + outward * (row.width * 0.3f) - up * (0.35f * row.length * (i / 2) * 0.4f);
            crystal(vertices, *row, base, first, scale * less, s.light, s.fade);
            crystal(vertices, *row, base + first * (row.length * 0.72f * scale * less), next, scale * less * 0.95f, s.light, s.fade);
        }
    }
    else if (row.kind == Kind.crystal && row.point == Point.forearms)
    {
        if (!points.shouldersFound)
            return;
        // Blades along the outside of the arm that lean back towards the elbow, one after the other on each side.
        const across = normalized(points.leftShoulder - points.shoulder, Vec3(0, 1, 0));
        foreach (i; 0 .. row.count)
        {
            const elbow = i % 2 ? points.leftElbow : points.elbow, hand = i % 2 ? points.leftHand : points.hand;
            const base = lerp(hand, elbow, (1 + i / 2) / 3f);
            const axis = normalized(normalized(elbow - hand, up) + across * (i % 2 ? 1f : -1f));
            crystal(vertices, *row, base, axis, scale, s.light, s.fade);
        }
    }
    else if (row.kind == Kind.crystal && row.point == Point.mainBlade)      // the blade itself grows
        crystal(vertices, *row, points.hand, normalized(points.tip - points.hand, up), s.growth * s.beat, s.light, s.fade);
    else if (row.kind == Kind.crystal && row.point == Point.lowerBack)
    {
        // Blades that burst out of the back and stand like wings.
        if (!points.backFound || !points.shouldersFound)
            return;
        const rear = normalized(points.feet - points.place.transformPoint(Vec3(1, 0, 0)), Vec3(-1, 0, 0));
        const across = normalized(points.leftShoulder - points.shoulder, Vec3(0, 1, 0));
        const high = (points.shoulder + points.leftShoulder) / 2;
        foreach (i; 0 .. row.count)
        {
            const step = float(i / 2) / ((row.count + 1) / 2);
            const axis = normalized(across * ((i % 2 ? 1f : -1f) * (1 - 0.3f * step)) + rear * 0.6f + up * (1 - 1.4f * step));
            crystal(vertices, *row, lerp(high, points.waist, step) + rear * 0.15f, axis, scale * s.beat, s.light, s.fade);
        }
    }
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
                scale * (s.pulse > 0 ? row.pulseSize : 1),
                s.light * (s.pulse > 0 ? row.pulseLight : 1), s.fade);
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

/// Faceted, untextured shapes, in the same transparent pass as flashes and trails.
module engine.client.view.shapes;

import engine.client.view.attachments : Points;
import engine.client.view.drawn : triangle;
import engine.client.view.states : State;
import engine.client.view.visuals : Kind, KitEffectDef, Point, Visual;
import engine.core.math : cross, dot, length, lerp, normalized, Vec3, Vec4;
import engine.scene.effects : EffectVertex, Triangles;
import engine.scene.frame : Camera;
import std.algorithm : clamp, max, min, sort;
import std.math : cos, sin, PI;

private EffectVertex vertex(Vec3 at, Vec3 colour, float alpha)
{
    return EffectVertex(at, Vec4(colour.x, colour.y, colour.z, alpha));
}

/// Two pyramids with a common square, eight triangles. cut relies on the order of the corners: whoever changes it here changes cut as well.
void crystal(ref Triangles vertices, const ref KitEffectDef row, Vec3 base, Vec3 axis,
    float scale, float light, float alpha)
{
    const x = normalized(cross(axis, Vec3(0, 0, 1)), Vec3(1, 0, 0)) * (row.width * scale / 2);
    const y = cross(axis, x);
    const end = base + axis * (row.length * scale);
    const centre = (base + end) / 2;
    const c = row.colour * (light / 255), e = row.edgeColour * (light / 255);
    const Vec3[5] rim = [centre + x, centre + y, centre + -x, centre + -y, centre + x];
    foreach (i; 0 .. 4)
    {
        const first = i % 2 ? &e : &c;
        auto corners = vertices.more(6);
        corners[0].set(base, e, alpha);
        corners[1].set(rim[i], *first, alpha);
        corners[2].set(rim[i + 1], e, alpha);
        corners[3].set(rim[i], *first, alpha);
        corners[4].set(rim[i + 1], e, alpha);
        corners[5].set(end, c, alpha);
    }
}

/// Crystals as they are drawn, the farthest first: a dark line round each, and every face that one sees in one flat colour, lighter the more it
/// looks up to the left. One that fades sinks into its base, and so does one within 4 yards of the camera, or it would hide too much. Every factor here is ours.
/// Takes only what crystal has made, in its order: of each six corners the first is the base, the last the end, and the others lie on the square between.
void cut(ref Triangles to, const ref Camera camera, const(EffectVertex)[] crystals)
in (crystals.length % each == 0)
{
    const lamp = normalized(Vec3(0, 0, 0.75f) - camera.right * 0.45f - camera.forward * 0.5f);
    static struct Far { float yards; uint first; }
    static Far[] order;                 // always in the same memory
    order.length = crystals.length / each;
    foreach (i, ref one; order)
        one = Far(length((crystals[i * each].position + crystals[i * each + 5].position) / 2 - camera.position), cast(uint) i * each);
    order.sort!((a, b) => a.yards > b.yards);
    foreach (place; order)
    {
        const one = crystals[place.first .. place.first + each];
        const base = one[0].position, end = one[5].position, size = min(1f, one[0].colour.w) * clamp((place.yards - 1) / 3, 0, 1);
        const middle = base + (end - base) * (size / 2), line = min(0.018f, 0.2f * length(one[1].position - (base + end) / 2));     // yards
        const dark = Vec3(one[0].colour.x, one[0].colour.y, one[0].colour.z), light = Vec3(one[5].colour.x, one[5].colour.y, one[5].colour.z);
        if (size <= 0.02f || base == end)
            continue;
        const along = normalized(end - base);
        foreach (inner; 0 .. 2)
        {
            void move(ref Vec3 place, const ref Vec3 there)      // into its place number by number, see normalized in core.math
            {
                const aside = there - (base + end) / 2, onAxis = there == base || there == end;
                const out_ = inner ? Vec3.init : (onAxis ? along * (there == end ? 2.5f : -2.5f) : normalized(aside)) * line;
                static foreach (n; 0 .. 3)
                    place.tupleof[n] = inner ? middle.tupleof[n] + aside.tupleof[n] * size : middle.tupleof[n] + aside.tupleof[n] * size + out_.tupleof[n];
            }
            // Eight triangles, but only six places
            Vec3 foot = void, tip = void;
            Vec3[each / 6 + 1] rim = void;
            move(foot, base);
            move(tip, end);
            foreach (i, ref at; rim)
                move(at, one[6 * (i % (each / 6)) + 1].position);
            foreach (start; 0 .. each / 3)
            {
                const i = start / 2, second = start % 2;
                const Vec3*[3] at = [second ? &rim[i] : &foot, second ? &rim[i + 1] : &rim[i], second ? &tip : &rim[i + 1]];
                Vec3 across = cross(*at[1] - *at[0], *at[2] - *at[0]);
                if (dot(across, (*at[0] + *at[1] + *at[2]) / 3 - middle) < 0)
                    across = -across;
                if ((dot(across, camera.position - *at[0]) > 0) != (inner == 1))
                    continue;               // of the line only the far side, or it would cover the crystal
                const lit = inner ? dot(normalized(across), lamp) : 0;
                const colour = !inner ? ink : lit > 0.6f ? light : lit > 0.05f ? lerp(dark, light, 0.5f) : dark * 0.8f;
                triangle(to, *at[0], *at[1], *at[2], colour);
            }
        }
    }
}

private enum each = 24;                     /// corners of one crystal
private enum ink = Vec3(0.02f, 0.01f, 0.04f);

private Vec3 radial(float turn)
{
    const angle = 2 * float(PI) * turn;
    return Vec3(cos(angle), sin(angle), 0);
}

void bodyShape(ref Triangles vertices, const ref State s, const Points points)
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
        crystal(vertices, *row, points.hand, normalized(points.tip - points.hand, up), scale * s.beat, s.light, s.fade);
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

/// A blade that shoots out of a body along the way in riseMs and is drawn back in fallMs. In the kit of a hit it sticks in whoever was hit.
void stab(ref Triangles vertices, const ref Visual v, Vec3 from, Vec3 way)
{
    const row = v.row;
    const left = row.durationMs - v.age;
    const grown = v.age < row.riseMs ? v.age / row.riseMs : left < row.fallMs ? max(0, left / row.fallMs) : 1;
    crystal(vertices, *row, from, normalized(way, Vec3(1, 0, 0)), grown * v.size, v.light, 1);
}

unittest // it is out after 50 ms, stays, and is halfway back 40 ms before the end
{
    import std.math : isClose;
    KitEffectDef row = {length: 2, width: 0.2f, durationMs: 300, riseMs: 50, fallMs: 80};
    float reach(float age)
    {
        Visual v = {row: &row, age: age};
        Triangles all;
        stab(all, v, Vec3(0, 0, 0), Vec3(4, 0, 0));
        float far = 0;
        foreach (ref one; all)
            far = max(far, one.position.x);
        return far;
    }
    const whole = reach(50);
    assert(whole > 1.9f && reach(200) == whole && isClose(reach(25), whole / 2, 0.05f) && isClose(reach(260), whole / 2, 0.05f));
}

/// Fixed at the launch position. The centre line stays on the gameplay radius even on critical hits.
void ring(ref Triangles vertices, const ref Visual v)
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

unittest // of a crystal one sees at most half the faces, all of them before their dark line, and nothing of one that has faded
{
    const camera = Camera(Vec3(-10, 0, 0));
    KitEffectDef row = {length: 1, width: 0.4f, colour: Vec3(255, 255, 255), edgeColour: Vec3(100, 100, 100)};
    Triangles near, gone, all, none;
    crystal(near, row, Vec3(0, 0, 0), Vec3(0, 0, 1), 1, 1, 1);
    crystal(gone, row, Vec3(0, 0, 0), Vec3(0, 0, 1), 1, 1, 0);
    cut(all, camera, near);
    cut(none, camera, gone);
    assert(all.length == each && !none.length);       // four faces of the line and four of the crystal
    foreach (i, ref one; all)
        assert((one.colour.x < 0.03f) == (i < each / 2));
}

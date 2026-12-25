/// What a foot finds in the air on a second jump: fire under both soles, a tendril that kicks the ground, a paper charm that burns up, and the ring of
/// air that every one of them pushes away. Pure functions of an age, like matter.d, and all the shapes and factors here are ours.
module engine.client.view.footing;

import engine.client.view.active : Visual;
import engine.client.view.attachments : Points;
import engine.client.view.kits : Kind, KitEffectDef;
import engine.client.view.limbs : LimbRing, limbRings, limbSides;
import engine.client.view.matter : around, chance;
import engine.core.math : cross, length, lerp, normalized, Vec3, Vec4;
import engine.scene.effects : EffectVertex, Triangles;
import engine.scene.frame : Camera;
import std.algorithm : clamp, max, min;
import std.math : cos, PI, sin, sqrt;

private enum up = Vec3(0, 0, 1);

/// Where the soles are, a little under the ankles.
private Vec3 sole(const ref Points body_, size_t i)
{
    return body_.lifted[i] - up * 0.08f;
}

/// Out of one foot down to the floor, and back up again when it lets go. It bulges as it takes the weight.
LimbRing[limbRings] stiltOf(const ref Visual v, const ref Points owner)
{
    const row = v.row;
    const down = min(1f, v.age / max(1u, row.riseMs)), left = clamp((row.durationMs - v.age) / max(1u, row.fallMs), 0f, 1f);
    const from = owner.lifted[0] + up * 0.1f;
    auto foot = Vec3(v.origin.x, v.origin.y, max(v.ground, v.origin.z - row.length));
    foot = lerp(from, foot, down * left * (2 - left));
    const line = foot - from, along = normalized(line, up * -1), x = normalized(cross(along, Vec3(0, 1, 0)), Vec3(1, 0, 0)), y = cross(along, x);
    LimbRing[limbRings] rings;
    foreach (j, ref ring; rings)
    {
        const t = float(j) / (limbRings - 1);
        const bow = sin(float(PI) * t);
        ring.middle = from + line * t + (x * sin(5 * t + v.age / 40) + y * cos(4 * t + v.age / 55)) * (0.26f * bow);
        // Thin at the sole, a swelling that runs down, knuckles of bone, and a splayed end.
        const wave = 0.25f * max(0f, sin(9 * t - v.age / 30)), knuckle = j % 4 == 2;
        const thick = row.width / 2 * (0.5f + 0.3f * t + wave + (knuckle ? 0.18f : 0) + 1.6f * max(0f, t - 0.8f) * 5 * down) * sqrt(left);
        foreach (k, ref point; ring.rim)
        {
            const turn = 2 * float(PI) * k / limbSides;
            const toe = t > 0.85f && k % 2 ? 0.45f : 1;
            point = ring.middle + (x * cos(turn) + y * sin(turn)) * (thick * toe);
            ring.shade[k] = knuckle ? 1 : 0.1f + 0.45f * max(0f, sin(turn));
        }
    }
    return rings;
}

struct Footing
{
    Camera camera;
    Triangles solid, loose;
    private Vec3 core, edge;

    void begin(const Camera camera)
    {
        this.camera = camera;
        solid.clear();
        loose.clear();
    }

    void draw(const ref Visual v, const ref Points owner)
    {
        core = v.row.colour * (v.light / 255);
        edge = v.row.edgeColour * (v.light / 255);
        const share = clamp(v.age / v.row.durationMs, 0f, 1f);
        if (v.row.kind == Kind.jet)
            jet(v, owner, share);
        else if (v.row.kind == Kind.charm)
            charms(v, share);
        else if (v.row.kind == Kind.gust)
            gust(v, share);
    }

    /// It stays under the soles while they rise.
    private void jet(const ref Visual v, const ref Points owner, float share)
    {
        const row = v.row;
        const push = sqrt(1 - share);
        foreach (foot; 0 .. owner.lifted.length)
            foreach (i; 0 .. row.count)
            {
                const n = cast(uint)(foot * row.count) + i;
                const out_ = around(2 * float(PI) * chance(n, 50)) * (i ? 0.35f * chance(n, 51) : 0);
                const flicker = 0.8f + 0.2f * sin(v.age * 0.09f + n * 2.1f);
                const far = row.length * push * flicker * (i ? 0.45f + 0.4f * chance(n, 52) : 1);
                const way = normalized(out_ - up);
                tongue(sole(owner, foot), way, far, row.width, edge, 0.75f);
                tongue(sole(owner, foot), way, far * 0.6f, row.width * 0.45f, core, 0.95f);
            }
    }

    /// Widest near its root, and gone at its end.
    private void tongue(Vec3 from, Vec3 way, float far, float width, Vec3 colour, float alpha)
    {
        enum slices = 6;
        const side = normalized(cross(way, camera.position - from), camera.right);
        EffectVertex spine, left, right;
        foreach (i; 0 .. slices + 1)
        {
            const t = float(i) / slices;
            const wide = side * (width / 2 * sqrt(max(0f, sin(float(PI) * (0.15f + 0.85f * t)))) * (1 - 0.4f * t));
            const at = from + way * (far * t);
            const s = vertex(at, colour, alpha * (1 - t * t)), l = vertex(at - wide, colour, 0), r = vertex(at + wide, colour, 0);
            if (i)
            {
                quad(loose, spine, left, s, l);
                quad(loose, spine, right, s, r);
            }
            spine = s;
            left = l;
            right = r;
        }
    }

    /// Marks of our own that say nothing. Twelve rows of six.
    private static immutable string[12] marks = ["......", ".####.", ".#..#.", ".####.", "..##..", "######", "..##..", ".#..#.", "######", "..##..", "..##..", "......"];

    /// The first lies under the foot, the others flutter around it. Each burns from one end to the other as it sinks.
    private void charms(const ref Visual v, float share)
    {
        const row = v.row;
        foreach (n; 0 .. row.count)
        {
            const turn = 2.4f * n + 0.6f, late = n ? 0.12f * n / row.count : 0;
            const middle = v.origin - up * (0.06f + row.travel * share * share * (n ? 0.5f + chance(n, 53) : 1))
                + around(turn) * (n ? row.spread * (0.5f + 0.6f * share) : 0);
            const tilt = n ? 0.7f + 2 * share * chance(n, 54) : 0.12f + 0.9f * share * share;
            const flat = around(turn), side = Vec3(-flat.y, flat.x, 0);
            const along = flat * cos(tilt) + up * sin(tilt), over = cross(along, side) * -1;
            const size = n ? 0.6f : 1, burnt = clamp((share - late) * 1.3f, 0f, 1.2f);
            Vec3 at(float across, float down) => middle + side * ((across - 0.5f) * row.width * size)
                + along * ((down - 0.5f) * row.length * size) + over * (0.07f * sin(down * 5 + share * 9 + n));
            foreach (j; 0 .. marks.length)
                foreach (i; 0 .. marks[0].length)
                {
                    const cell = cast(uint)(n * 72 + j * 6 + i);
                    const ahead = (j + 0.5f) / marks.length + 0.12f * chance(cell, 55) - burnt;
                    if (ahead < 0)
                        continue;
                    const paper = marks[j][i] == '#' ? Vec3(0.35f, 0.02f, 0.05f) : core;
                    const tint = ahead < 0.07f ? edge : ahead < 0.14f ? edge * 0.3f : paper;     // embers, a charred rim, paper
                    const a = i / 6f, b = (i + 1) / 6f, c = j / 12f, d = (j + 1) / 12f;
                    quad(solid, vertex(at(a, c), tint, 1), vertex(at(b, c), tint, 1), vertex(at(a, d), tint, 1), vertex(at(b, d), tint, 1));
                }
            if (burnt > 0 && burnt < 1)
                foreach (i; 0 .. 4)
                {
                    const from = at((i + 0.5f) / 4, burnt);
                    const high = 0.45f * size * (0.7f + 0.3f * sin(v.age * 0.05f + i * 2 + n));
                    tongue(from, up, high, 0.24f * size, edge, 0.8f);
                    tongue(from, up, high * 0.55f, 0.1f * size, Vec3(1, 0.9f, 0.6f), 0.9f);
                }
        }
    }

    /// A flat ring that widens where the foot struck, and streaks of air that it drives down.
    private void gust(const ref Visual v, float share)
    {
        enum sides = 40;
        const row = v.row;
        const eased = 1 - (1 - share) * (1 - share), strength = (1 - share) * (1 - share);
        const middle = v.origin - up * (row.travel * 0.25f * eased);
        const r = lerp(row.startSize, row.endSize, eased) / 2, w = row.width * (1 - 0.6f * share);
        foreach (i; 0 .. sides)
        {
            const a = around(2 * float(PI) * i / sides), b = around(2 * float(PI) * (i + 1) / sides);
            quad(loose, vertex(middle + a * r, core, 0.9f * strength), vertex(middle + b * r, core, 0.9f * strength),
                vertex(middle + a * (r + w * 0.3f), edge, 0), vertex(middle + b * (r + w * 0.3f), edge, 0));
            quad(loose, vertex(middle + a * r, core, 0.9f * strength), vertex(middle + b * r, core, 0.9f * strength),
                vertex(middle + a * max(0f, r - w), edge, 0), vertex(middle + b * max(0f, r - w), edge, 0));
        }
        foreach (i; 0 .. row.count)
        {
            const out_ = around(2 * float(PI) * (i + 0.5f * chance(i, 56)) / row.count);
            const from = v.origin + out_ * (0.2f + r * 0.5f) - up * (row.travel * eased * (0.3f + 0.5f * chance(i, 57)));
            tongue(from, normalized(out_ * 0.35f - up), row.length * (0.5f + 0.5f * chance(i, 58)) * (1 - 0.5f * share), 0.09f, core, 0.8f * strength);
        }
    }

    private static EffectVertex vertex(Vec3 at, Vec3 colour, float alpha)
    {
        return EffectVertex(at, Vec4(colour.x, colour.y, colour.z, alpha));
    }

    private static void quad(ref Triangles to, EffectVertex a, EffectVertex b, EffectVertex c, EffectVertex d)
    {
        to ~= [a, b, c, c, b, d];
    }
}

unittest // The tendril reaches the floor, but no further than its length, and is back under the soles at its end.
{
    import std.math : abs;

    KitEffectDef row = {kind: Kind.stilt, length: 3, width: 0.3f, riseMs: 50, fallMs: 100, durationMs: 300};
    Points body_ = {lifted: [Vec3(0, 0.2f, 1.62f), Vec3(0, -0.2f, 1.62f)]};
    Visual v = {row: &row, origin: Vec3(0, 0, 1.6f), ground: 0};
    foreach (age, z; [0f: 1.72f, 50: 0, 200: 0, 300: 1.72f])
    {
        v.age = age;
        assert(abs(stiltOf(v, body_)[$ - 1].middle.z - z) < 0.001f);
    }
    v.age = 100;
    v.ground = -10;
    assert(abs(stiltOf(v, body_)[$ - 1].middle.z + 1.4f) < 0.001f);
}

unittest // Nothing of a charm is left when it is over, and the fire hangs under the soles.
{
    KitEffectDef paper = {kind: Kind.charm, count: 3, length: 1.6f, width: 0.8f, durationMs: 600, colour: Vec3(240, 230, 200)};
    KitEffectDef fire = {kind: Kind.jet, count: 4, length: 1.5f, width: 0.4f, durationMs: 400, colour: Vec3(255, 240, 200)};
    Points body_ = {lifted: [Vec3(0, 0.2f, 2), Vec3(0, -0.2f, 2)]};
    Visual v = {row: &paper, origin: Vec3(0, 0, 2)};
    Footing fresh = {camera: Camera(Vec3(-10, 0, 3))}, over = fresh, burning = fresh;
    fresh.draw(v, body_);
    assert(fresh.solid.length == 3 * 72 * 6);
    v.age = 600;
    over.draw(v, body_);
    assert(!over.solid.length);
    v = Visual(&fire);
    burning.draw(v, body_);
    foreach (ref corner; burning.loose)
        assert(corner.position.z < 2.1f && corner.position.z > 0.4f);
}

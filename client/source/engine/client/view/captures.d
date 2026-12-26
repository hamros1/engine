/// What closes round somebody who is lost: sleep, a monster that has swallowed them, a screen that has gone dark, and a ball of rubble. Each is there for as long
/// as its aura and opens again however that ends, so growth closes it and fade opens it. Pure functions of their age like the rest of matter.d. Every shape and
/// factor is ours. After scenes that everybody knows: the sleeper with a bubble at the nose, Gluttony who swallows two at once, a picture that freezes, and
/// stones that fly together round an enemy.
module engine.client.view.captures;

import engine.client.view.attachments : Points;
import engine.client.view.drawn : drawnRing = ring, solid;
import engine.client.view.kits : isCapture, Kind, KitEffectDef;
import engine.client.view.matter : around, chance, Matter, smooth;
import engine.core.math : cross, dot, length, lerp, normalized, Vec3;
import engine.scene.effects : Triangles;
import std.algorithm : clamp, max, min, sort;
import std.math : cos, floor, PI, sin, sqrt;

private enum up = Vec3(0, 0, 1), ink = Vec3(0.02f, 0.01f, 0.04f), sun = Vec3(0.37f, 0.28f, 0.886f);

package void capture(ref Matter m, const ref KitEffectDef row, const ref Points body_, Vec3 ground, float growth, float fade, float clock)
in (row.kind.isCapture)
{
    switch (row.kind)
    {
        case Kind.slumber: slumber(m, row, body_, growth, fade, clock); break;
        case Kind.gullet: gullet(m, row, ground, growth, fade, clock); break;
        case Kind.outage: outage(m, row, body_, growth, fade, clock); break;
        case Kind.boulder: boulder(m, row, ground, growth, fade, clock); break;
        default: break;
    }
}

/// This pass writes no depth, so the farthest is drawn first.
private struct Pieces
{
    private struct Piece
    {
        float far;
        size_t first, end;
    }

    private enum float nearest = 2;     /// yards. A camera with a wall at its back looks in, instead of at a piece that fills the picture
    private enum float faint = 0.05f, plain = 0.5f;      /// of a piece in the middle of the picture, and of one at its rim
    Vec3 eye, centre;
    float wide = 0, high = 0;           /// half of the whole, if one looks through it from within
    Triangles* corners;                 /// in the memory of the last capture
    private Piece[] all;

    /// Convex, and seen from both sides.
    void face(scope const Vec3[] rim, Vec3 colour, float behind = 0)
    {
        Vec3 middle;
        foreach (at; rim)
            middle += at * (1.0f / rim.length);
        if (length(middle - eye) < nearest)
            return;
        const first = corners.length;
        foreach (i; 1 .. rim.length - 1)
            foreach (at; [rim[0], rim[i], rim[i + 1]])
                *corners ~= wide ? Matter.vertex(at, colour, thin(middle)) : solid(at, colour);
        all ~= Piece(length(middle - eye) + behind, first, corners.length);
    }

    /// Whoever is inside sees the fight through it, and round that what holds them.
    private float thin(Vec3 at) const
    {
        const way = normalized(centre - eye, Vec3(1, 0, 0));
        Vec3 aside = at - centre - way * dot(at - centre, way);
        aside.z *= wide / high;
        return lerp(faint, plain, smooth((length(aside) / wide - 0.6f) / 0.4f));
    }

    void draw(ref Matter m)
    {
        all.sort!((a, b) => a.far > b.far);
        foreach (ref one; all)
            m.loose ~= (*corners)[one.first .. one.end];
    }
}

/// Three flat tones, as everything here is coloured.
private Vec3 toned(Vec3 normal, Vec3 light, Vec3 dark)
{
    const lit = dot(normal, sun);
    return lit > 0.55f ? light : lit > 0.05f ? lerp(dark, light, 0.55f) : dark;
}

// Stone Prison: stones fly in from all sides, one after the other, and shut into a ball that turns slowly over the ground

private void boulder(ref Matter m, const ref KitEffectDef row, Vec3 ground, float growth, float fade, float clock)
{
    enum sides = 6, thick = 0.24f;
    const middle = ground + up * row.clearance, r = row.startSize, golden = float(PI) * (3 - sqrt(5.0f)), breaks = 1 - fade;
    m.pieces.clear();
    Pieces pieces = {corners: &m.pieces, eye: m.camera.position, centre: middle, wide: m.within ? r : 0, high: r};
    // The light that comes out between the stones
    if (growth > 0.5f && !breaks)
    {
        const glows = smooth((growth - 0.5f) * 2) * (0.97f + 0.02f * sin(clock * 5));
        Vec3[24] rim;
        foreach (i, ref at; rim)
            at = middle + (m.camera.right * cos(2 * float(PI) * i / rim.length) + m.camera.up * sin(2 * float(PI) * i / rim.length)) * (r * glows);
        pieces.face(rim[], m.core, r);
        m.puff(middle, r * 3.4f, m.edge, (m.within ? 0.12f : 0.55f) * glows);
    }
    foreach (i; 0 .. row.count)
    {
        const comes = smooth((growth - 0.55f * chance(i, 90)) / 0.45f), away = (1 - comes) * (1 - comes);
        if (comes <= 0.01f || fade <= 0)
            continue;
        const high = 1 - 2 * (i + 0.5f) / row.count, flat = sqrt(1 - high * high), turn = golden * i + clock * row.speed;
        const out_ = around(turn) * flat + up * high, side = normalized(cross(out_, up), Vec3(1, 0, 0)), along = cross(side, out_);
        const at = middle + out_ * (r + row.travel * away + 5 * breaks) - up * (1.5f * away + 4 * breaks * breaks);
        // In the air a stone tumbles, and it lies flat in its place at the end
        const tumble = 5 * away + 6 * breaks, c = cos(tumble), s = sin(tumble);
        const x = side, y = along * c + out_ * s, z = out_ * c - along * s;
        if (!away && !breaks && dot(z, m.camera.position - at) < -0.2f)
            continue;
        const size = 2.05f * r / sqrt(float(row.count)) * (0.92f + 0.3f * chance(i, 91)) * fade;
        Vec3[sides] low, high_, line;
        foreach (k; 0 .. sides)
        {
            const a = 2 * float(PI) * (k + 0.45f * (chance(i * sides + k, 92) - 0.5f)) / sides, far = size * (0.82f + 0.3f * chance(i * sides + k, 93));
            const way = x * cos(a) + y * sin(a);
            low[k] = at + way * far - z * (thick * 0.4f);
            high_[k] = at + way * (far * 0.68f) + z * (thick * (0.7f + 0.5f * chance(i * sides + k, 94)));
            line[k] = at + way * (far + 0.05f) - z * (thick * 0.45f);
        }
        const stone = lerp(row.colour, row.edgeColour, 0) * (1 / 255f), dark = Vec3(stone.x * 0.36f, stone.y * 0.33f, stone.z * 0.46f);
        pieces.face(line[], ink, 0.12f);
        pieces.face(low[], dark, 0.06f);        // its back, seen while it flies and when it bursts
        foreach (k; 0 .. sides)
        {
            const next = (k + 1) % sides;
            const Vec3[4] wall = [low[k], low[next], high_[next], high_[k]];
            const normal = normalized(z * 0.5f + (low[k] + low[next]) * 0.5f - at, z);
            pieces.face(wall[], toned(normal, stone * 0.8f, dark), 0.03f);
        }
        pieces.face(high_[], toned(z, stone, dark));
    }
    pieces.draw(m);
}

// Swallow: two jaws out of the ground, teeth all the way round, and eyes that look in every direction

private void gullet(ref Matter m, const ref KitEffectDef row, Vec3 ground, float growth, float fade, float clock)
{
    enum around_ = 16, rings = 5;
    const wide = row.startSize, tall = row.length, torn = 1 - fade, comes = smooth(growth * 2);
    // Up at once with its mouth wide open, and then it shuts, and chews
    const shut = smooth((growth - 0.45f) / 0.55f), chews = 0.10f * (0.5f + 0.5f * sin(clock * 6)) * shut;
    const gap = row.travel * (1 - shut) + chews + 1.6f * smooth(torn * 1.5f), half = tall * 0.45f * comes, size = min(1f, 0.2f + comes) * (1 - 0.75f * torn * torn);
    const swells = 1 + 0.03f * sin(clock * 6 + 1);
    m.pieces.clear();
    Pieces pieces = {corners: &m.pieces, eye: m.camera.position, centre: ground + up * (tall / 2), wide: m.within ? wide : 0, high: tall / 2};

    /// Of the hull: below from the ground to the lips, above from the lips to the top.
    Vec3 hull(bool above, float j, float k, float grow)
    {
        const t = j / rings, a = 2 * float(PI) * k / around_;
        const reach = (above ? sqrt(max(0f, 1 - t * t)) : 0.72f + 0.28f * sin(t * float(PI) / 2)) * wide * size * swells + grow;
        const high = above ? half + gap + t * (tall - half) * comes * size : half * t;
        return ground + around(a) * reach + up * (high + (above && j == rings ? grow : 0));
    }

    foreach (above; [false, true])
        foreach (j; 0 .. rings)
            foreach (k; 0 .. around_)
            {
                Vec3[4] quad(float grow) => [hull(above, j, k, grow), hull(above, j, k + 1, grow), hull(above, j + 1, k + 1, grow), hull(above, j + 1, k, grow)];
                const skin = quad(0), middle = (skin[0] + skin[1] + skin[2] + skin[3]) * 0.25f, inside = ground + up * middle.z * 0.6f;
                auto normal = normalized(middle - (above ? ground + up * (half + gap) : Vec3(ground.x, ground.y, middle.z)), up);
                if (dot(normal, m.camera.position - middle) > 0)
                {
                    // stripes from the lips to the top, like folds of flesh
                    const fold = k % 4 == 1 ? 0.72f : 1;
                    pieces.face(skin[], toned(normal, m.core, m.edge) * fold);
                }
                else
                {
                    const line = quad(0.07f);           // the black edge, and the throat, where one can look in
                    pieces.face(line[], ink, 0.2f);
                }
            }
    // The teeth of one jaw stand between those of the other
    foreach (above; [false, true])
        foreach (i; 0 .. row.count)
        {
            const k = around_ * (i + (above ? 0.5f : 0)) / float(row.count), wideOne = around_ * 0.44f / row.count;
            const long_ = row.width * (0.8f + 0.4f * chance(i + 20 * above, 95)) * size * comes;
            const sign = above ? -1 : 1, out_ = around(2 * float(PI) * k / around_) * 0.06f;
            foreach (grow; [0.045f, 0f])
            {
                const a = hull(above, above ? 0 : rings, k - wideOne - grow, 0.03f) - up * (sign * (0.1f + grow)), b = hull(above, above ? 0 : rings, k + wideOne + grow, 0.03f) - up * (sign * (0.1f + grow));
                const Vec3[3] tooth = [a + out_, b + out_, (a + b) / 2 + out_ * 2 + up * (sign * (long_ + 0.1f + 2 * grow))];
                const away = dot(out_, m.camera.position - a) < 0;
                pieces.face(tooth[], grow > 0 ? ink : away ? Vec3(0.55f, 0.5f, 0.45f) : Vec3(0.98f, 0.95f, 0.84f), (grow > 0 ? 0.02f : 0) - 0.05f);
            }
        }
    // Four eyes, so that one sees one from everywhere. They look about, and blink
    if (comes >= 1)
        foreach (i; 0 .. 4)
        {
            const k = around_ * (i + 0.5f) / 4, at = hull(true, 2.4f, k, 0.05f), out_ = normalized(at - (ground + up * (half + gap)), up);
            if (dot(out_, m.camera.position - at) <= 0)
                continue;
            const side = normalized(cross(up, out_)), rise = cross(out_, side), big = 0.27f * size;
            const beat = clock * 0.9f + chance(i, 96), blinks = beat - floor(beat) > 0.93f ? 0.1f : 1, looks = 0.35f * sin(clock * 1.7f + i);
            Vec3[12] rim(float r, float high, float off, float over) {
                Vec3[12] all;
                foreach (n, ref v; all)
                    v = at + side * (cos(2 * float(PI) * n / 12) * r + off) + rise * (sin(2 * float(PI) * n / 12) * r * high) + out_ * over;
                return all;
            }
            const black = rim(big + 0.06f, max(blinks, 0.2f), 0, 0.02f), white = rim(big, blinks, 0, 0.04f), slit = rim(big * 0.38f, blinks * 2.2f, looks * big, 0.06f);
            pieces.face(black[], ink, -0.1f);
            pieces.face(white[], Vec3(1, 0.86f, 0.2f), -0.12f);
            pieces.face(slit[], ink, -0.14f);
        }
    pieces.draw(m);
}

// Sleep: a moon behind the head, a bubble at the nose that breathes, and letters that rise

private void slumber(ref Matter m, const ref KitEffectDef row, const ref Points body_, float growth, float fade, float clock)
{
    const x = m.camera.right, y = m.camera.up, wakes = 1 - fade, there = smooth(growth) * fade;
    const eye = normalized(m.camera.position - body_.head, Vec3(1, 0, 0));
    void disc(Vec3 at, float r, Vec3 colour)
    {
        enum parts = 20;
        foreach (i; 0 .. parts)
            m.loose ~= [solid(at, colour), solid(at + (x * cos(2 * float(PI) * i / parts) + y * sin(2 * float(PI) * i / parts)) * r, colour),
                solid(at + (x * cos(2 * float(PI) * (i + 1) / parts) + y * sin(2 * float(PI) * (i + 1) / parts)) * r, colour)];
    }
    // The moon: what lies between two arcs, as tall as whoever sleeps before it, so that one knows it from far away
    const moon = body_.chest + up * (0.18f + 0.05f * sin(clock * 1.5f)) - eye * 0.7f, big = row.startSize * there;
    foreach (layer; 0 .. 2)
    {
        enum parts = 18;
        const grow = layer ? 0 : 0.07f;
        Vec3 last, lastIn;
        foreach (i; 0 .. parts + 1)
        {
            const a = float(PI) * (0.62f + 1.3f * i / parts), t = sin(float(PI) * i / parts), thin = big * 0.40f * t;
            const way = x * cos(a) + y * sin(a), out_ = moon + way * (big + grow), in_ = moon + way * (big - thin - grow * (0.4f + 0.6f * t));
            if (i)
            {
                const colour = layer ? m.core : ink;
                m.loose ~= [solid(last, colour), solid(out_, colour), solid(lastIn, colour), solid(lastIn, colour), solid(out_, colour), solid(in_, colour)];
            }
            last = out_;
            lastIn = in_;
        }
    }
    // The bubble. When they wake it bursts
    const nose = body_.head - up * 0.12f + x * 0.16f + eye * 0.28f, breath = 0.5f + 0.5f * sin(clock * 2.4f);
    if (!wakes)
    {
        const r = (0.10f + row.width * breath) * there, at = nose + (x * 0.7f - y * 0.2f) * r;
        m.puff(at, r * 2.6f, m.core, 0.35f);
        enum parts = 20;
        foreach (i; 0 .. parts)
        {
            const Vec3 a = x * cos(2 * float(PI) * i / parts) + y * sin(2 * float(PI) * i / parts), b = x * cos(2 * float(PI) * (i + 1) / parts) + y * sin(2 * float(PI) * (i + 1) / parts);
            foreach (layer; 0 .. 2)
            {
                const from = layer ? r * 0.93f : r, to = r + (layer ? 0.02f : 0.045f), colour = layer ? m.core : ink;
                m.loose ~= [solid(at + a * from, colour), solid(at + b * from, colour), solid(at + a * to, colour), solid(at + a * to, colour), solid(at + b * from, colour), solid(at + b * to, colour)];
            }
        }
        disc(at + (y - x) * (r * 0.42f), r * 0.17f, Vec3(1, 1, 1));
    }
    else
        foreach (i; 0 .. 7)
        {
            const a = 2 * float(PI) * i / 7, way = x * cos(a) + y * sin(a), from = nose + way * (0.25f + 0.7f * wakes), side = (y * cos(a) - x * sin(a)) * (0.05f * fade);
            m.loose ~= [solid(from - side, m.core), solid(from + side, m.core), solid(from + way * (0.35f * fade), m.core)];
        }
    // The letters every drawing knows, from small to large
    foreach (i; 0 .. row.count)
    {
        const beat = clock * row.speed + float(i) / row.count, p = beat - floor(beat);
        const size = row.length * (0.35f + 0.65f * p) * max(0f, sin(float(PI) * min(1f, 0.12f + p * 0.98f))) ^^ 0.35f * there;
        const at = body_.head + x * (0.45f + 0.75f * p + 0.14f * sin(p * 9)) + up * (0.25f + row.travel * p), lean = 0.22f * sin(p * 7 + i);
        const r = x * cos(lean) + y * sin(lean), u = y * cos(lean) - x * sin(lean);
        const Vec3[4] turns = [at + (u - r * 0.8f) * (size / 2), at + (u + r * 0.8f) * (size / 2), at - (u + r * 0.8f) * (size / 2), at - (u - r * 0.8f) * (size / 2)];
        foreach (black; [true, false])
            foreach (n; 0 .. 3)
            {
                const a = turns[n], b = turns[n + 1], way = normalized(b - a, r), side = normalized(cross(way, eye), u) * (size * 0.11f + (black ? 0.05f : 0));
                const over = way * (size * 0.09f + (black ? 0.05f : 0)), colour = black ? ink : m.core;
                m.loose ~= [solid(a - over - side, colour), solid(b + over - side, colour), solid(a - over + side, colour), solid(a - over + side, colour), solid(b + over - side, colour), solid(b + over + side, colour)];
            }
    }
}

// Blackout: they stand in a screen that has lost its picture. It opens from a line, and goes out into one

private void outage(ref Matter m, const ref KitEffectDef row, const ref Points body_, float growth, float fade, float clock)
{
    const eye = normalized(m.camera.position - body_.chest, Vec3(1, 0, 0)), beat = cast(uint)(clock * 14);
    const x = m.camera.right, y = m.camera.up, opens = smooth((growth - 0.3f) / 0.7f) * smooth((fade - 0.35f) / 0.65f), line = smooth(growth / 0.3f) * smooth(fade / 0.35f);
    const middle = (body_.feet + body_.head) / 2 + up * 0.12f, w = row.startSize / 2 * (0.15f + 0.85f * line), h = max(0.03f, row.length / 2 * opens);
    void box(Vec3 at, float left, float right, float low, float high, Vec3 colour, float alpha = 1)
    {
        const a = at + x * left + y * low, b = at + x * right + y * low, c = at + x * left + y * high, d = at + x * right + y * high;
        foreach (v; [a, b, c, c, b, d])
            m.loose ~= alpha < 1 ? Matter.vertex(v, colour, alpha) : solid(v, colour);
    }
    // Behind them the dark, with a frame that is cut open at its sides
    const back = middle - eye * 0.8f;
    if (m.within)           // their own screen is a pane of dark glass
    {
        foreach (side; [-1, 1])
        {
            box(back, side * w - 0.05f, side * w + 0.05f, -h, h, m.core);
            box(back, -w, w, side * h - 0.05f, side * h + 0.05f, m.core);
        }
        box(back, -w, w, -h, h, m.edge, 0.3f);
    }
    else
    {
        box(back, -w - 0.12f, w + 0.12f, -h - 0.12f, h + 0.12f, ink);
        box(back, -w - 0.05f, w + 0.05f, -h - 0.05f, h + 0.05f, m.core);
        box(back, -w, w, -h, h, m.edge);
    }
    if (opens > 0.5f)
    {
        foreach (i; 0 .. row.count)             // noise, drawn anew all the time
        {
            const at = h * (2 * chance(beat * 37 + i, 97) - 1) * 0.94f, long_ = w * (0.1f + 0.6f * chance(beat * 31 + i, 98)), from = lerp(-w, w - long_, chance(beat * 29 + i, 99));
            box(back, from, from + long_, at, at + 0.05f + 0.05f * (i % 3), i % 4 ? lerp(m.edge, m.core, 0.35f) : m.core);
        }
        // Their picture stands still, and two more of it jump beside them
        const jumps = beat % 5 < 2 ? 0.34f : 0.12f, edge = m.edge;
        m.edge = Vec3(1, 0.1f, 0.25f);
        m.silhouette(body_, x * -jumps + y * (0.05f * chance(beat, 100)), 0.6f);
        m.edge = Vec3(0.1f, 0.9f, 1);
        m.silhouette(body_, x * jumps, 0.6f);
        m.edge = edge;
    }
    // Before them the lines of the tube, one that rolls through, and a black bar where they see
    const front = middle + eye * 0.75f;
    if (opens > 0.5f)
    {
        foreach (i; 0 .. 9)
            box(front, -w, w, h * (2 * (i + 0.5f) / 9 - 1), h * (2 * (i + 0.5f) / 9 - 1) + 0.045f, ink, 0.55f);
        const rolls = clock * 0.55f - floor(clock * 0.55f), at = h * (1 - 2 * rolls);
        box(front, -w, w, max(-h, at - 0.13f), min(h, at + 0.13f), m.core, 0.5f);
        const eyes = body_.head + eye * 0.45f, shifts = 0.12f * (chance(beat / 3, 101) - 0.5f);
        box(eyes, -0.36f + shifts, 0.36f + shifts, -0.11f, 0.07f, ink);
        box(eyes, -0.27f + shifts, 0.27f + shifts, -0.035f, 0.0f, beat % 9 < 7 ? m.core : ink);
    }
    else
        box(front, -w * 1.25f, w * 1.25f, -0.05f, 0.05f, m.core);
}

unittest // Each draws something as it closes, while it holds and as it opens, and nothing that is not a number. The ball and the jaws cover whoever is inside.
{
    import engine.scene.frame : Camera;
    import std.math : isFinite;

    Camera camera;
    camera.position = Vec3(-9, 0, 4);
    const Points one = {chest: Vec3(0, 0, 1.4f), feet: Vec3(0, 0, 0), head: Vec3(0, 0, 1.9f)};
    foreach (kind; Kind.slumber .. Kind.boulder + 1)
        foreach (times; [[0.3f, 1f], [0.8f, 1f], [1f, 1f], [1f, 0.8f], [1f, 0.3f]])
        {
            KitEffectDef row = {kind: cast(Kind) kind, count: 20, length: 2.6f, width: 0.3f, startSize: 1.3f, travel: 3, speed: 0.4f, clearance: 1.2f, colour: Vec3(200, 190, 210)};
            Matter m = {camera: camera};
            m.standing(row, one.chest, one.feet, times[0], 1, times[1], 0.7f, &one);
            assert(m.loose.length > 20);
            foreach (ref v; m.loose)
                assert(isFinite(v.position.x) && isFinite(v.position.y) && isFinite(v.position.z));
        }
}

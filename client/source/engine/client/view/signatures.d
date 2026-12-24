/// What only one ability in the game shows, from its wind-up to its end. Each is a pure function of its age, like the rest of matter.d, and every
/// shape and factor is ours. After scenes that everybody knows: the cut that is seen only when the blade is back, the mouth of Cursed Speech, nails
/// that resonate, a sky that is pulled down, a vector that is turned round, and a world that is only wire.
module engine.client.view.signatures;

import engine.client.view.attachments : Points;
import engine.client.view.drawn : flame;
import engine.client.view.kits : Kind, KitEffectDef;
import engine.client.view.matter : around, Burst, chance, Matter, smooth;
import engine.core.math : cross, dot, length, lerp, normalized, Vec3;
import std.algorithm : clamp, max, min;
import std.math : cos, floor, PI, sin;

private enum up = Vec3(0, 0, 1), ink = Vec3(0.02f, 0.0f, 0.03f);

bool isSignature(Kind kind) pure nothrow @nogc @safe
{
    return kind >= Kind.passing && kind <= Kind.cocoon;
}

/// While a cast fills, or for as long as a place lies there. Whom it is meant for may be nobody.
package void standing(ref Matter m, const ref KitEffectDef row, Vec3 at, Vec3 ground, float growth, float fade, float clock, const(Points)* other)
{
    const ahead = other ? level(other.feet - ground, m) : level(m.camera.right, m);
    switch (row.kind)
    {
        case Kind.maw: maw(m, row, ground, ahead, smooth(growth * 1.2f), fade * min(1f, growth * 4), clock); break;
        case Kind.torn:
            if (other)
                foreach (i; 0 .. row.count)
                {
                    const out_ = smooth((growth - 0.5f * i / row.count) / 0.4f);
                    if (out_ > 0)
                        charm(m, row, torn(row, *other, i, out_, clock), other.chest, i, 1, fade * out_, clock, growth);
                }
            break;
        case Kind.sky: sky(m, row, at, growth, fade, clock); break;
        case Kind.shade: shade(m, row, ground, growth, fade, clock); break;
        case Kind.split: split(m, row, at, smooth(growth), fade, clock, true); break;
        default: break;
    }
}

/// Happens once.
package void bursting(ref Matter m, const ref KitEffectDef row, const ref Burst b, float share)
{
    switch (row.kind)
    {
        case Kind.passing: passing(m, row, b, share); break;
        case Kind.maw:      // it says the word, and shuts on it
            maw(m, row, Vec3(b.origin.x, b.origin.y, b.ground), level(b.direction * -1, m), share < 0.55f ? 1.25f - 0.1f * share : 1.2f * (1 - smooth((share - 0.55f) / 0.2f)), 1 - smooth((share - 0.8f) / 0.2f), b.age / 1000);
            break;
        case Kind.torn:
            if (b.body_)
                foreach (i; 0 .. row.count)
                {
                    const from = torn(row, *b.body_, i, 1, 0), way = normalized(from - b.body_.chest, up);
                    const goes = smooth((share - 0.06f * i) / 0.5f);
                    if (goes < 1)
                        charm(m, row, from + way * (goes * row.speed * 0.3f), from, i, 1 - goes, 1 - goes, b.age / 1000, 1);
                    flame(m, from + way * (goes * row.speed * 0.3f), row.width * 3, row.length * 3 * sin(float(PI) * clamp(share * 1.1f, 0f, 1f)), i, b.age / 1000);
                }
            break;
        case Kind.turning: turning(m, row, b, share); break;
        case Kind.broken: broken(m, row, b, share); break;
        case Kind.split: split(m, row, b.origin, 1 - smooth(share * 1.3f), 1 - share, b.age / 1000, false); break;
        case Kind.cocoon: cocoon(m, row, b, share); break;
        default: break;
    }
}

private Vec3 level(Vec3 way, const ref Matter m)
{
    return normalized(Vec3(way.x, way.y, 0), normalized(Vec3(m.camera.right.x, m.camera.right.y, 0), Vec3(1, 0, 0)));
}

// Flat shapes with hard edges, as they are inked

private void face(ref Matter m, scope const Vec3[] rim, Vec3 colour, float alpha)
{
    foreach (i; 1 .. rim.length - 1)
        m.loose ~= [Matter.vertex(rim[0], colour, alpha), Matter.vertex(rim[i], colour, alpha), Matter.vertex(rim[i + 1], colour, alpha)];
}

/// Turned towards the camera, and pointed at its end if it says so.
private void bar(ref Matter m, Vec3 a, Vec3 b, float width, float end, Vec3 colour, float alpha)
{
    const side = normalized(cross(b - a, m.camera.position - (a + b) / 2), m.camera.right) * 0.5f;
    const Vec3[4] rim = [a - side * width, a + side * width, b + side * end, b - side * end];
    face(m, rim[], colour, alpha);
}

private void inked(ref Matter m, Vec3 a, Vec3 b, float width, float end, Vec3 colour, float alpha)
{
    const way = normalized(b - a, up) * 0.04f;
    bar(m, a - way, b + way, width + 0.09f, end + 0.07f, ink, alpha);
    bar(m, a, b, width, end, colour, alpha);
}

/// A cut in the air: nothing at its ends and widest in the middle.
private void slit(ref Matter m, Vec3 middle, Vec3 along, float width, Vec3 colour, float alpha)
{
    const side = normalized(cross(along, m.camera.position - middle), m.camera.up) * (width / 2);
    const Vec3[4] rim = [middle - along, middle + side, middle + along, middle - side];
    face(m, rim[], colour, alpha);
}

// Execute: they walk past, the blade clicks shut, and only then all lines open

private void passing(ref Matter m, const ref KitEffectDef row, const ref Burst b, float share)
{
    enum images = 7, there = 0.17f, click = 0.27f, opens = 0.33f, shuts = 0.66f;
    if (b.body_)
    {
        const way = level(b.direction, m), total = length(Vec3(b.origin.x - b.body_.feet.x, b.origin.y - b.body_.feet.y, 0)) + row.travel;
        foreach (i; 0 .. images)
        {
            const t = i / float(images - 1);
            if (share < there * t)
                break;
            const last = i + 1 == images;
            const alpha = last ? 1 - smooth((share - 0.8f) / 0.2f) : 0.7f * (1 - smooth((share - there * t) / 0.3f));
            m.silhouette(*b.body_, way * (total * t), alpha);
        }
        if (share > click && share < click + 0.1f)      // the light on the guard as it goes home
        {
            const at = b.body_.hand + way * total, size = 0.9f * sin(float(PI) * (share - click) * 10);
            foreach (n; 0 .. 4)
            {
                const a = float(PI) * n / 4, line = (m.camera.right * cos(a) + m.camera.up * sin(a)) * (size * (n % 2 ? 0.45f : 1));
                slit(m, at, line, 0.11f, Vec3(1, 1, 1), 1);
            }
        }
    }
    const open = smooth((share - opens) / 0.05f), shut = 1 - smooth((share - shuts) / (1 - shuts));
    if (share < click)
        return;
    foreach (i; 0 .. row.count)
    {
        const angle = float(PI) * (i + 0.6f * chance(i, 50)) / row.count, far = row.length * (0.65f + 0.6f * chance(i, 51));
        const along = (m.camera.right * cos(angle) + m.camera.up * sin(angle)) * (far * (0.5f + 0.5f * smooth((share - click) / 0.05f)));
        const at = b.origin + m.camera.right * (0.8f * (chance(i, 52) - 0.5f)) + m.camera.up * (1.1f * (chance(i, 53) - 0.5f));
        const width = 0.02f + row.width * open * (0.6f + 0.8f * chance(i, 54));
        slit(m, at, along * 1.05f, (width + 0.1f) * shut, m.edge, shut);
        slit(m, at, along, width * shut, open > 0 ? m.core : Vec3(1, 1, 1), shut);
    }
}

// Command: a giant mouth opens behind them and says the word

private void maw(ref Matter m, const ref KitEffectDef row, Vec3 ground, Vec3 ahead, float open, float alpha, float clock)
{
    enum parts = 22;
    const side = cross(ahead, up), centre = ground - ahead * 0.4f + up * (row.clearance + 0.05f * sin(clock * 9));
    const wide = row.startSize, high = 0.08f * wide + row.length * open;
    Vec3 lip(float a, float grow) { return centre + side * (cos(a) * (wide + grow)) + up * (sin(a) * (high + grow) * (sin(a) > 0 ? 0.8f : 1)); }
    foreach (layer; 0 .. 3)
    {
        const grow = layer == 0 ? 0.42f : layer == 1 ? 0.32f : 0;
        const colour = layer == 0 ? ink : layer == 1 ? m.edge : ink;
        foreach (i; 0 .. parts)
        {
            const a = 2 * float(PI) * i / parts, c = 2 * float(PI) * (i + 1) / parts;
            m.loose ~= [Matter.vertex(centre, colour, alpha * (layer == 2 ? 0.85f : 1)), Matter.vertex(lip(a, grow), colour, alpha), Matter.vertex(lip(c, grow), colour, alpha)];
        }
    }
    // Behind the teeth a tongue, and then the teeth, long ones at the corners.
    foreach (i; 0 .. 5)
        slit(m, centre - up * (high * 0.62f) + side * (wide * 0.13f * (i - 2)), up * (high * 0.3f), wide * 0.3f, m.edge * 0.75f, alpha);
    foreach (row_; 0 .. 2)
        foreach (i; 0 .. row.count)
        {
            const x = -0.86f + 1.72f * (i + 0.5f) / row.count, a = row_ ? -1f : 1f;
            const y = a * high * (row_ ? 1 : 0.8f) * (1 - x * x > 0 ? (1 - x * x) ^^ 0.5f : 0), root = centre + side * (x * wide) + up * y;
            const long_ = min(high * 0.85f + 0.12f, row.width * (0.7f + 0.5f * chance(i + row_ * 20, 55)) * (i % 4 == 1 ? 1.5f : 1)), half = wide / row.count * 0.8f;
            const tip = root - up * (a * long_);
            foreach (grow; [0.05f, 0f])
            {
                const Vec3[3] tooth = [root - side * (half + grow) + up * (a * 0.1f), root + side * (half + grow) + up * (a * 0.1f), tip - up * (a * grow * 2)];
                face(m, tooth[], grow > 0 ? ink : m.core, alpha);
            }
        }
}

// Detonate: every mark tears loose and hangs in the air before it bursts

private Vec3 torn(const ref KitEffectDef row, const ref Points p, uint i, float out_, float clock)
{
    const angle = 2 * float(PI) * i / row.count + 0.35f * clock;
    return lerp(p.chest, p.chest + around(angle) * row.startSize + up * (0.35f + 0.7f * chance(i, 56) + 0.06f * sin(clock * 3 + i)), out_);
}

private void charm(ref Matter m, const ref KitEffectDef row, Vec3 at, Vec3 from, uint i, float size, float alpha, float clock, float tension)
{
    const shaken = tension > 0.7f ? m.camera.right * (0.12f * (chance(cast(uint)(clock * 20) + i * 7, 57) - 0.5f)) : Vec3.init;
    const middle = at + shaken, turn = 0.5f * (chance(i, 58) - 0.5f) + 0.15f * sin(clock * 2 + i);
    const down = m.camera.right * sin(turn) - m.camera.up * cos(turn), high = down * (row.length * size), wide = m.camera.right * cos(turn) + m.camera.up * sin(turn);
    bar(m, from, middle, 0.05f, 0.02f, m.edge, 0.8f * alpha);
    bar(m, middle - high, middle + high, row.width * size + 0.12f, row.width * size + 0.12f, ink, alpha);
    bar(m, middle - high * 0.93f, middle + high * 0.93f, row.width * size, row.width * size, m.core, alpha);
    foreach (n; 0 .. 3)
    {
        const line = middle + high * (-0.5f + 0.5f * n);
        bar(m, line - wide * (row.width * 0.32f * size), line + wide * (row.width * 0.32f * size), 0.07f * size, 0.03f, m.edge, alpha);
    }
    bar(m, middle - high * 0.8f, middle + high * 0.8f, 0.05f * size, 0.02f, m.edge, alpha);
}

// Meteor: the arm pulls the sky down, and a shadow grows over the enemy

private void sky(ref Matter m, const ref KitEffectDef row, Vec3 hand, float growth, float fade, float clock)
{
    const pulled = smooth(growth), roof = row.travel * (1 - 0.5f * pulled);
    foreach (i; 0 .. 14)                                // the clouds come down in a ring that turns
    {
        const at = hand + around(2 * float(PI) * i / 14 + clock * 0.8f) * (row.length * (0.75f + 0.5f * chance(i, 60))) + up * roof;
        m.puff(at, row.endSize * (0.8f + 0.5f * chance(i, 61)), m.edge, 0.75f * fade * min(1f, growth * 3));
    }
    foreach (i; 0 .. row.count)
    {
        const angle = 2 * float(PI) * i / row.count + 0.5f, far = row.length * (0.35f + 0.6f * chance(i, 62));
        const top = hand + around(angle) * far + up * roof, middle = lerp(hand, top, 0.5f) - around(angle) * (far * 0.32f * (1 - 0.6f * pulled));
        const reach = clamp(growth * 3 - 1.2f * chance(i, 63), 0f, 1f);
        if (reach <= 0)
            continue;
        const end = reach < 0.5f ? lerp(hand, middle, reach * 2) : middle;
        inked(m, hand, end, 0.05f, 0.08f, m.core, fade);
        if (reach > 0.5f)
            inked(m, middle, lerp(middle, top, reach * 2 - 1), 0.08f, 0.14f, m.core, fade);
    }
}

private void shade(ref Matter m, const ref KitEffectDef row, Vec3 ground, float growth, float fade, float clock)
{
    enum parts = 36;
    foreach (layer; 0 .. 2)
    {
        const far = row.length * (0.15f + 0.85f * smooth(growth)) * (layer ? 0.8f : 1), at = ground + up * (0.05f + 0.01f * layer);
        Vec3 rim(uint i) { return at + around(2 * float(PI) * i / parts) * (far * (0.88f + 0.2f * chance(i % parts, 64) + 0.03f * sin(clock * 6 + i % parts))); }
        foreach (i; 0 .. parts)
            m.loose ~= [Matter.vertex(at, m.edge, (0.45f + 0.4f * growth) * fade), Matter.vertex(rim(i), m.edge, 0.5f * fade), Matter.vertex(rim(i + 1), m.edge, 0.5f * fade)];
    }
}

// Push: everything stops for a blink, then all arrows turn round

private void turning(ref Matter m, const ref KitEffectDef row, const ref Burst b, float share)
{
    enum turns = 0.38f, goes = 0.58f;
    const ahead = level(b.direction * -1, m), side = cross(ahead, up);
    const angle = float(PI) * (1 - smooth((share - turns) / (goes - turns))), fly = clamp((share - goes) / (1 - goes), 0f, 1f);
    const way = ahead * cos(angle) + side * sin(angle);
    foreach (i; 0 .. row.count)
    {
        const at = b.origin + ahead * (0.6f + row.length * chance(i, 65)) + side * (row.startSize * (chance(i, 66) - 0.5f)) + up * (2.2f * (chance(i, 67) - 0.45f)) + ahead * (fly * fly * row.travel);
        const long_ = row.width * 6 * (0.7f + 0.6f * chance(i, 68)) * (1 + 1.5f * fly), alpha = min(1f, share * 12) * (1 - fly * fly);
        const tail = at - way * (long_ / 2), neck = at + way * (long_ * 0.2f), tip = at + way * (long_ / 2);
        bar(m, tail - way * 0.05f, neck, row.width + 0.1f, row.width + 0.1f, ink, alpha);
        bar(m, neck - way * 0.06f, tip + way * 0.12f, row.width * 3.2f + 0.16f, 0, ink, alpha);
        const colour = fly > 0 || angle < 0.5f ? m.core : m.edge;
        bar(m, tail, neck, row.width, row.width, colour, alpha);
        bar(m, neck, tip, row.width * 3.2f, 0, colour, alpha);
    }
}

// Overload: the world is wire for a blink, and the enemy's outline breaks

private void broken(ref Matter m, const ref KitEffectDef row, const ref Burst b, float share)
{
    if (!b.body_)
        return;
    const beat = cast(uint)(b.age / 40), core = m.core, edge = m.edge, fade = 1 - smooth((share - 0.4f) / 0.6f);
    foreach (i, colour; [edge, core, Vec3(1, 1, 1)])
    {
        m.core = m.edge = colour;
        const apart = row.travel * share * (cast(int) i - 1) + 0.4f * (chance(beat * 3 + cast(uint) i, 70) - 0.5f);
        m.silhouette(*b.body_, m.camera.right * apart + up * (0.12f * (chance(beat + cast(uint) i, 71) - 0.5f)), (i == 2 ? 0.9f : 0.65f) * fade);
    }
    m.core = core;
    m.edge = edge;
    foreach (i; 0 .. row.count)                 // slices of it slide away, with the frame of a screen that has lost its picture
    {
        const y = 2.3f * i / row.count, off = (chance(beat * 31 + i, 72) - 0.5f) * row.startSize, half = 0.25f + 0.7f * chance(beat * 17 + i, 73);
        const at = b.body_.feet + up * (y + 0.1f) + m.camera.right * off;
        bar(m, at - m.camera.right * half, at + m.camera.right * half, row.width * (0.4f + chance(beat + i, 74)), row.width * 0.5f, i % 3 ? m.core : ink, fade);
    }
}

// Beam: the chest splits open, and the light is sucked in

private void split(ref Matter m, const ref KitEffectDef row, Vec3 chest, float open, float fade, float clock, bool drinks)
{
    const at = chest + normalized(m.camera.position - chest, up) * 0.45f, along = m.camera.up * (row.length * (0.35f + 0.65f * open)), wide = row.width * open;
    slit(m, at, along * 1.15f, wide + 0.26f, ink, fade);
    slit(m, at, along * 1.07f, wide + 0.14f, m.edge, fade);
    slit(m, at, along, wide, ink, fade);
    foreach (sign; [-1, 1])                     // ribs, that let go one after the other
        foreach (i; 0 .. 5)
        {
            const y = -0.6f + 0.3f * i, room = (1 - y * y) * wide / 2;
            const root = at + along * y + m.camera.right * (sign * room), out_ = root + m.camera.right * (sign * (0.16f + 0.3f * open)) + m.camera.up * (0.1f + 0.16f * open);
            inked(m, root, out_, 0.09f, 0.02f, Vec3(0.95f, 0.9f, 0.8f), fade);
        }
    m.puff(at, 0.3f + 1.3f * open * open, m.core, 0.95f * fade * open);
    if (!drinks)
        return;
    foreach (i; 0 .. row.count)
    {
        const beat = clock * (1.4f + chance(i, 75)) + chance(i, 76), p = beat - floor(beat), a = 6.28f * chance(i + 40 * cast(uint) floor(beat), 77);
        const way = m.camera.right * cos(a) + m.camera.up * sin(a), far = row.travel * (1 - p) * (1 - p);
        bar(m, at + way * (far + 0.15f + 0.9f * (1 - p)), at + way * far, 0.01f, 0.07f, m.core, fade * open * min(1f, 3 * p));
    }
}

// Regrow: flesh closes over the friend and bursts off again

private void cocoon(ref Matter m, const ref KitEffectDef row, const ref Burst b, float share)
{
    enum joints = 7, closed = 0.3f, bursts = 0.55f;
    if (!b.body_)
        return;
    const shut = smooth(share / closed), off = clamp((share - bursts) / (1 - bursts), 0f, 1f), alpha = 1 - off * off, beats = off > 0 ? 0 : 0.05f * sin(share * 60) * shut;
    foreach (front; 0 .. 2)                     // first what is behind them
        foreach (i; 0 .. row.count)
        {
            const angle = 2 * float(PI) * i / row.count + 0.3f, way = around(angle), side = around(angle + float(PI) / 2);
            if ((dot(way, m.camera.position - b.body_.feet) > 0) != (front == 1))
                continue;
            const grown = smooth((shut * 1.5f - 0.5f * chance(i, 80)));
            const thrown = way * (off * row.speed * 0.5f * (0.7f + 0.6f * chance(i, 81))) + up * (off * 1.6f - off * off * 2.6f);
            Vec3[2][joints + 1] rim;
            foreach (j, ref edge; rim)
            {
                const t = grown * j / joints, high = row.length * t, belly = row.startSize * (0.35f + 0.65f * sin(float(PI) * min(1f, 0.15f + 0.85f * t))) * (1 - 0.75f * t * t * t) + beats;
                const half = row.width * (0.35f + 0.65f * sin(float(PI) * min(1f, 0.2f + 0.8f * j / joints)));
                const at = b.body_.feet + thrown + way * belly + up * high;
                edge = [at - side * half, at + side * half];
            }
            const flesh = lerp(m.edge, m.core, 0.25f + 0.6f * chance(i, 82));
            foreach (layer; 0 .. 2)
                foreach (j; 0 .. joints)
                {
                    const w = side * (layer ? 0 : 0.07f);
                    const Vec3[4] piece = [rim[j][0] - w, rim[j][1] + w, rim[j + 1][1] + w, rim[j + 1][0] - w];
                    face(m, piece[], layer ? flesh * (0.75f + 0.25f * j / joints) : ink, alpha);
                }
            foreach (j; 0 .. joints)            // a vein along the middle
                bar(m, (rim[j][0] + rim[j][1]) / 2, (rim[j + 1][0] + rim[j + 1][1]) / 2, 0.06f, 0.05f, m.edge * 0.45f, alpha);
        }
    if (off > 0 && off < 0.5f)
        m.puff(b.body_.chest, 5 * off + 1, Vec3(0.9f, 1, 0.92f), 0.9f * (1 - 2 * off));
}

unittest // Every kind of these draws something in the middle of its time, and nothing that is not a number.
{
    import engine.scene.frame : Camera;
    import std.algorithm : canFind;
    import std.math : isFinite;
    Camera camera;
    camera.position = Vec3(-9, 0, 4);
    Points one = {chest: Vec3(0, 0, 1.4f), feet: Vec3(0, 0, 0), waist: Vec3(0, 0, 1), shoulder: Vec3(0, -0.3f, 1.6f), leftShoulder: Vec3(0, 0.3f, 1.6f), backFound: true, shouldersFound: true};
    Points two = one;
    two.chest.x = two.feet.x = 6;
    foreach (kind; Kind.passing .. Kind.cocoon + 1)
    {
        KitEffectDef row = {kind: cast(Kind) kind, count: 6, durationMs: 1000, length: 2, width: 0.3f, startSize: 1, endSize: 2, travel: 3, speed: 5, colour: Vec3(255, 0, 0)};
        Matter m = {camera: camera};
        m.standing(row, one.chest, one.feet, 0.5f, 1, 1, 0.3f, &one, &two);
        assert((m.loose.length > 0) == [Kind.maw, Kind.torn, Kind.sky, Kind.shade, Kind.split].canFind(row.kind));
        const stood = m.loose.length;
        foreach (age; [0f, 300, 500, 999])
            m.bursting(row, Burst(one.chest, Vec3(-1, 0, 0), 0, age, 1, 1, null, null, &one));
        assert((m.loose.length > stood) == ![Kind.sky, Kind.shade].canFind(row.kind));
        foreach (ref v; m.loose)
            assert(isFinite(v.position.x) && isFinite(v.position.y) && isFinite(v.position.z));
    }
}

/// Solid and loose matter: rocks, smoke, flames, cracks in the ground, air waves, a dark ball, lightning and afterimages.
/// No simulation and no random stream. Every piece is a pure function of its number and its age, and all the shapes and factors here are ours.
module engine.client.view.matter;

import engine.client.view.attachments : Points;
import engine.client.view.drawn : band, Cloud, cloud, crown, flame, ring, stepsRound, strip, triangle;
import engine.client.view.captures : capture;
import engine.client.view.cracks : cracksOf, joints;
import engine.client.view.kits : isCapture, Kind, KitEffectDef, Point;
import engine.client.view.lightning : lightning;
import signatures = engine.client.view.signatures;
import engine.core.math : cross, dot, length, lerp, Mat4, normalized, Vec3, Vec4;
import engine.scene.effects : EffectVertex, Grown, Triangles;
import engine.scene.frame : Camera, Instance;
import std.algorithm : clamp, max, min;
import std.math : cos, exp, floor, PI, sin, sqrt;

private enum float gravity = 18;        /// yards a second squared. Heavier than the world's, so that stones feel heavy
private enum float lift = 0.04f;        /// yards over the ground
private enum up = Vec3(0, 0, 1);

bool isMatter(Kind kind) pure nothrow @nogc @safe
{
    return kind >= Kind.rocks && kind <= Kind.falling;
}

/// A number from 0 to 1 that is always the same for the same piece.
package float chance(uint piece, uint question) pure nothrow @nogc @safe
{
    uint x = piece * 0x9E3779B9 + question * 0x85EBCA6B + 0x27D4EB2F;
    x = (x ^ x >> 15) * 0x2C1B3C6D;
    x = (x ^ x >> 12) * 0x297A2D39;
    return ((x ^ x >> 15) & 0xFFFF) / 65535f;
}

package Vec3 around(float angle) pure nothrow @nogc @safe
{
    return Vec3(cos(angle), sin(angle), 0);
}

package float smooth(float x) pure nothrow @nogc @safe
{
    const t = clamp(x, 0f, 1f);
    return t * t * (3 - 2 * t);
}

/// What one burst needs to know. Its place and direction are fixed when it is first seen.
struct Burst
{
    Vec3 origin, direction;
    float ground = 0, age = 0, size = 1, light = 1;
    const(Vec3)[] path;                 /// of a smoke that follows somebody: where, and in births when
    const(Vec3)[] births;
    const(Points)* body_;               /// of an afterimage, and of whoever a signature is about
}

struct Matter
{
    Camera camera;
    Grown!Cloud clouds;
    Triangles solid, loose;        /// first the clouds and then solid, since this pass writes no depth and stones fly out of the dust
    package Triangles pieces;      /// of one capture, before they are in order
    package Vec3 core, edge;
    const(Instance)[]* echoes;                 /// pictures of bodies go here
    bool ofBody;                               /// what lasts belongs to somebody, and not to a place
    bool within;                               /// it is round the player, who has to see the fight through it

    /// Another picture, in the memory of the last one.
    void begin(const Camera camera, const(Instance)[]* echoes)
    {
        this.camera = camera;
        this.echoes = echoes;
        within = false;
        clouds.clear();
        solid.clear();
        loose.clear();
    }

    private void colours(const ref KitEffectDef row, float light)
    {
        core = row.colour * (light / 255);
        edge = row.edgeColour * (light / 255);
    }

    /// Lasts: around a body, at a place, or while a cast fills. Clock in seconds.
    void standing(const ref KitEffectDef row, Vec3 at, Vec3 ground, float growth, float light, float fade, float clock, const(Points)* body_ = null, const(Points)* other = null)
    {
        colours(row, light);
        if (signatures.isSignature(row.kind))
            return signatures.standing(this, row, at, ground, growth, fade, clock, other);
        if (row.kind.isCapture)
        {
            if (body_)
                capture(this, row, *body_, ground, growth, fade, clock);
            return;
        }
        switch (row.kind)
        {
            case Kind.rocks: circling(row, ground, growth, fade, clock); break;
            case Kind.smoke: rising(row, at, growth * fade, clock); break;
            case Kind.flames:
                // Round a body the fire stands to its left and right and curls outwards: between it and its opponent the view stays open.
                const wings = ofBody && row.point != Point.mainHand && row.point != Point.offHand && row.point != Point.mainArm && row.point != Point.forearms;
                foreach (i; 0 .. row.count)
                {
                    const side = i % 2 ? 1 : -1;
                    const beside = wings ? camera.right * (side * (0.3f + row.clearance * (0.3f + chance(i, 1)))) : around(2 * float(PI) * i / row.count + i) * (row.clearance * chance(i, 1));
                    flame(this, behind(at, beside, wings ? 0.35f : 0.05f), row.width, row.length * growth * fade * (wings ? 0.8f : 1), i, clock, wings ? side : 0);
                }
                break;
            case Kind.cracks: cracked(row, ground, 0.35f + 0.65f * growth, fade); break;
            case Kind.falling: falling(row, ground, growth, fade, clock); break;
            case Kind.orb: orb(row, at, growth, fade, clock); break;
            case Kind.bolts: lightning(this, row, at, row.length, fade, cast(uint)(clock * 14)); break;
            case Kind.afterimage:
                if (body_)
                    silhouette(*body_, Vec3.init, 0.55f * fade);
                break;
            default: break;
        }
    }

    /// What burns round somebody for as long as something lasts burns behind them: they stand before their aura and stay seen. A fire on the ground
    /// burns where it is.
    private Vec3 behind(Vec3 at, Vec3 beside, float least)
    {
        if (!ofBody)
            return at + beside;
        const away = Vec3(at.x - camera.position.x, at.y - camera.position.y, 0), back = normalized(away, around(0));
        const deep = dot(beside, back);
        return at + beside + back * ((deep < 0 ? -2 * deep : 0) + least);
    }

    /// Happens once and is over after durationMs.
    void bursting(const ref KitEffectDef row, const Burst b)
    {
        colours(row, b.light);
        const share = clamp(b.age / row.durationMs, 0f, 1f), seconds = b.age / 1000;
        const ground = Vec3(b.origin.x, b.origin.y, b.ground);
        if (signatures.isSignature(row.kind))
            return signatures.bursting(this, row, b, share);
        switch (row.kind)
        {
            case Kind.rocks: flying(row, b, seconds, share); break;
            case Kind.smoke:
                if (b.path.length)
                    trailing(row, b);
                else
                    spreading(row, b, seconds, share);
                break;
            case Kind.flames:
                foreach (i; 0 .. row.count)
                    flame(this, ground + around(2 * float(PI) * i / row.count) * (row.startSize / 2 + row.speed * seconds), row.width,
                        row.length * b.size * sin(float(PI) * sqrt(share)), i, seconds);
                break;
            case Kind.cracks:
                cracked(row, ground, row.riseMs ? smooth(b.age / row.riseMs) : 1, min(1f, (1 - share) * 3));
                break;
            case Kind.wave: wave(row, b, ground, seconds, share); break;
            case Kind.orb: orb(row, b.origin, 1 - share, 1, seconds); break;
            case Kind.bolts: lightning(this, row, b.origin, row.length * b.size, sqrt(1 - share), cast(uint)(b.age / 45)); break;
            case Kind.afterimage:
                if (b.body_)
                    silhouette(*b.body_, Vec3.init, 0.6f * (1 - share));
                break;
            default: break;
        }
    }

    /// In flight: the large one, and the small ones that tumble around it.
    void hurled(const ref KitEffectDef row, Vec3 at, Vec3 direction, float fade, float clock)
    {
        colours(row, 1);
        rock(at, row.startSize * fade, clock * 9, 0);
        const side = normalized(cross(direction, up), Vec3(1, 0, 0)), high = cross(side, direction);
        foreach (i; 1 .. row.count)
        {
            const angle = clock * 7 + i * 2.4f, far = row.startSize * (0.7f + 0.5f * chance(i, 2));
            rock(at - direction * (row.startSize * 1.6f * chance(i, 3)) + (side * cos(angle) + high * sin(angle)) * far,
                row.startSize * (0.2f + 0.3f * chance(i, 4)) * fade, clock * 12 + i, i);
        }
        trailing(row, at, direction, fade);
    }

    /// The smoke behind what flies or runs.
    void trailing(const ref KitEffectDef row, Vec3 at, Vec3 direction, float fade)
    {
        colours(row, 1);
        foreach (i; 1 .. 7)
            cloud(this, at - direction * (0.45f * i), row.startSize * (0.8f + 0.15f * i), edge, fade * (1 - i / 7f), i);
    }

    /// Another picture of a body, moved by so much, in one colour and dissolving into dots.
    void silhouette(const ref Points p, Vec3 moved, float alpha)
    {
        if (!echoes || alpha <= 0)
            return;
        foreach (ref part; p.drawn)
        {
            Instance one = {model: part.model, place: Mat4.transform(moved) * part.place, shapes: part.shapes, fills: part.fills, bones: part.bones, person: true};
            one.echo = Vec4(edge.x, edge.y, edge.z, min(alpha, 1));
            *echoes ~= one;
        }
    }

    // Rocks

    private void circling(const ref KitEffectDef row, Vec3 ground, float growth, float fade, float clock)
    {
        foreach (i; 0 .. row.count)
        {
            const out_ = smooth((growth - 0.5f * i / row.count) / 0.5f);
            if (out_ <= 0)
                continue;
            const angle = 2 * float(PI) * i / row.count + clock * (0.8f + 0.7f * chance(i, 5));
            const high = lerp(-0.3f, row.travel * (0.3f + 0.7f * chance(i, 6)), out_) + 0.07f * sin(clock * 2.3f + i);
            const at = ground + around(angle) * (row.length * (0.75f + 0.5f * chance(i, 7))) + up * high;
            rock(at, row.startSize * (0.5f + chance(i, 8)) * fade, clock * (1 + chance(i, 9)) + i, i);
        }
    }

    /// Out of the sky, burning, one after the other. Growth is the time of the place, and all lie there shortly before it ends.
    private void falling(const ref KitEffectDef row, Vec3 ground, float growth, float fade, float clock)
    {
        foreach (i; 0 .. row.count)
        {
            const lands = 0.55f + 0.3f * (i + 1) / row.count, t = growth / lands, angle = i * 2.4f + 1;
            const goal = ground + around(angle) * (row.length * (i ? 0.35f + 0.6f * chance(i, 40) : 0.1f));
            const slant = around(0.9f) * (row.travel * 0.45f) + up * row.travel, size = row.startSize * (0.65f + 0.7f * chance(i, 41));
            if (t < 1)
            {
                const at = goal + slant * (1 - t * t) + up * (size * 0.3f);
                foreach (n; 1 .. 9)
                    cloud(this, at + normalized(slant, up) * (size * 0.55f * n), size * (1.5f - 0.13f * n), n < 4 ? core : edge, fade * (1 - n / 9f), n + i);
                rock(at, size, clock * (5 + 4 * chance(i, 42)) + i, i);
                continue;
            }
            // Struck: it sticks in the ground, and dust runs outwards.
            rock(goal + up * (size * 0.18f), size, i * 1.7f, i);
            const since = min(1f, (growth - lands) / 0.15f);
            foreach (n; 0 .. 7)
                cloud(this, goal + around(n * 0.9f + i) * (size * (0.6f + 1.8f * since)) + up * 0.3f, size * (0.8f + since), edge, fade * (1 - since), n + i);
        }
    }

    private void flying(const ref KitEffectDef row, const ref Burst b, float seconds, float share)
    {
        const x = normalized(cross(b.direction, up), Vec3(1, 0, 0)), y = cross(x, b.direction);
        foreach (i; 0 .. row.count)
        {
            const tilt = row.spread * (float(PI) / 180) * sqrt(chance(i, 10)), angle = 2 * float(PI) * chance(i, 11);
            const way = b.direction * cos(tilt) + (x * cos(angle) + y * sin(angle)) * sin(tilt);
            const speed = way * (row.speed * (0.5f + 0.7f * chance(i, 12)));
            // It falls until it lies on the ground.
            const above = max(0f, b.origin.z - b.ground);
            const falls = (speed.z + sqrt(speed.z * speed.z + 2 * gravity * above)) / gravity;
            const t = min(seconds, falls);
            const at = b.origin + speed * t - up * (gravity * t * t / 2);
            rock(at + up * 0.03f, row.startSize * (0.4f + chance(i, 13)) * b.size * min(1f, (1 - share) * 4), t * (6 + 8 * chance(i, 14)) + i, i);
        }
    }

    private static immutable Vec3[12] corners = () {
        enum float g = 0.850651f, s = 0.525731f;
        return [Vec3(-s, g, 0), Vec3(s, g, 0), Vec3(-s, -g, 0), Vec3(s, -g, 0), Vec3(0, -s, g), Vec3(0, s, g),
            Vec3(0, -s, -g), Vec3(0, s, -g), Vec3(g, 0, -s), Vec3(g, 0, s), Vec3(-g, 0, -s), Vec3(-g, 0, s)];
    }();
    private static immutable ubyte[3][20] facets = [[0,11,5],[0,5,1],[0,1,7],[0,7,10],[0,10,11],[1,5,9],[5,11,4],[11,10,2],[10,7,6],[7,1,8],
        [3,9,4],[3,4,2],[3,2,6],[3,6,8],[3,8,9],[4,9,5],[2,4,11],[6,2,10],[8,6,7],[9,8,1]];

    /// Twenty uneven faces, lit from above.
    private void rock(Vec3 at, float size, float turn, uint seed)
    {
        if (size <= 0.01f)
            return;
        enum sun = Vec3(0.37f, 0.28f, 0.886f);
        const c = cos(turn), s = sin(turn), k = cos(turn * 0.7f + seed), n = sin(turn * 0.7f + seed);
        Vec3[12] p = void;
        foreach (i, ref v; p)
        {
            const far = size / 2 * (0.7f + 0.55f * chance(seed * 12 + cast(uint) i, 15));
            const x = corners[i].x * far, y = corners[i].y * far, z = corners[i].z * far;
            const flat = x * s + y * c;
            v.x = at.x + (x * c - y * s);
            v.y = at.y + (flat * k - z * n);
            v.z = at.z + (flat * n + z * k);
        }
        foreach (ref f; facets)
        {
            const a = &p[f[0]], b = &p[f[1]], d = &p[f[2]];
            // Number by number, see normalized
            const float bx = b.x - a.x, by = b.y - a.y, bz = b.z - a.z, dx = d.x - a.x, dy = d.y - a.y, dz = d.z - a.z;
            Vec3 across = void;
            across.x = by * dz - bz * dy;
            across.y = bz * dx - bx * dz;
            across.z = bx * dy - by * dx;
            float outwards = across.x * (a.x - at.x);
            outwards += across.y * (a.y - at.y);
            outwards += across.z * (a.z - at.z);
            const float sign = outwards < 0 ? -1 : 1;
            static foreach (i; 0 .. 3)
                across.tupleof[i] *= sign;
            float seen = across.x * (camera.position.x - a.x);
            seen += across.y * (camera.position.y - a.y);
            seen += across.z * (camera.position.z - a.z);
            if (seen <= 0)
                continue;
            const normal = normalized(across, up);
            const float share = 0.15f + 0.85f * max(0f, dot(normal, sun)), rest = 1 - share;
            Vec3 tint = void;
            static foreach (i; 0 .. 3)
                tint.tupleof[i] = edge.tupleof[i] * rest + core.tupleof[i] * share;
            triangle(solid, *a, *b, *d, tint, 1);
        }
    }

    // Smoke and flames

    private void rising(const ref KitEffectDef row, Vec3 at, float strength, float clock)
    {
        foreach (i; 0 .. row.count)
        {
            const beat = clock * 1000 / row.durationMs + float(i) / row.count, p = beat - floor(beat);
            const which = i + row.count * cast(uint) floor(beat);
            const place = behind(at, around(6.28f * chance(which, 16)) * (row.clearance * chance(which, 17) + 0.25f * p), 0.35f) + up * (row.travel * p);
            cloud(this, place, lerp(row.startSize, row.endSize, sqrt(p)), lerp(core, edge, chance(which, 18)), 0.7f * sin(float(PI) * p) * strength, which);
        }
    }

    private void spreading(const ref KitEffectDef row, const ref Burst b, float seconds, float share)
    {
        // Quick at first, then it hangs.
        const far = row.speed * (1 - exp(-3.5f * seconds)) / 3.5f;
        const from = row.point == Point.feet ? Vec3(b.origin.x, b.origin.y, b.ground + 0.2f) : b.origin;
        foreach (i; 0 .. row.count)
        {
            const angle = 2 * float(PI) * (i + 0.6f * chance(i, 19)) / row.count;
            const at = from + around(angle) * (far * (0.6f + 0.6f * chance(i, 20))) + up * (row.travel * share * (0.4f + chance(i, 21)));
            cloud(this, at, lerp(row.startSize, row.endSize, sqrt(share)) * (0.7f + 0.6f * chance(i, 22)) * b.size, lerp(core, edge, chance(i, 23)), (1 - share) * (1 - share), i);
        }
    }

    /// Dust that somebody leaves behind on the ground.
    private void trailing(const ref KitEffectDef row, const ref Burst b)
    {
        foreach (i, place; b.path)
        {
            const old = clamp((b.age - b.births[i].x) / (row.durationMs - b.births[i].x), 0f, 1f);
            const n = cast(uint) i;
            cloud(this, place + up * (0.2f + row.travel * old * chance(n, 24)) + around(6.28f * chance(n, 25)) * (0.3f * old),
                lerp(row.startSize, row.endSize, sqrt(old)), lerp(core, edge, chance(n, 26)), 1 - old, n);
        }
    }

    /// A haze, thick in the middle and nothing at its rim.
    package void puff(Vec3 at, float diameter, Vec3 colour, float alpha)
    {
        enum sides = 12;
        if (alpha <= 0.005f)
            return;
        const x = camera.right * (diameter / 2), y = camera.up * (diameter / 2);
        const centre = vertex(at, colour, alpha);
        EffectVertex mid, rim;
        foreach (i; 0 .. sides + 1)
        {
            const d = x * cos(2 * float(PI) * i / sides) + y * sin(2 * float(PI) * i / sides);
            const m = vertex(at + d * 0.55f, colour, alpha * 0.6f), r = vertex(at + d, colour, 0);
            if (i)
            {
                loose ~= [centre, mid, m];
                quad(mid, rim, m, r);
            }
            mid = m;
            rim = r;
        }
    }

    // The ground and the air

    private void cracked(const ref KitEffectDef row, Vec3 ground, float growth, float fade)
    {
        const at = ground + up * lift;
        enum sides = 18;
        const all = cracksOf(row.count);
        const r = row.length * 0.45f * growth, sunk = edge * 0.4f;
        auto steps = &stepsRound!sides();
        foreach (i; 0 .. sides)     // sunk and dark in the middle
        {
            const a = at + Vec3((*steps)[i].x, (*steps)[i].y, 0) * r, b = at + Vec3((*steps)[i + 1].x, (*steps)[i + 1].y, 0) * r;
            auto corners = loose.more(3);
            corners[0].set(at, sunk, 0.55f * fade);
            corners[1].set(a, sunk, 0);
            corners[2].set(b, sunk, 0);
        }
        foreach (i; 0 .. row.count)
        {
            const ways = &all[i];
            const far = row.length * growth * (0.55f + 0.45f * chance(i, 29));
            Vec3 from = at;
            foreach (j; 0 .. joints)
            {
                const to = from + ways.ahead[j] * (far / joints);
                const side = ways.aside[j];
                const w = row.width * (1 - float(j) / joints), next = row.width * (1 - float(j + 1) / joints);
                foreach (hot; 0 .. 2)
                {
                    const k = hot ? 0.2f : 0.5f;
                    const tint = hot ? core : edge * 0.3f;
                    const over = up * (hot ? 0.01f : 0);
                    const a = from + side * (w * k) + over, b = from - side * (w * k) + over, c = to + side * (next * k) + over, d = to - side * (next * k) + over;
                    strip(loose, a, b, c, d, tint, 0.95f * fade);
                }
                from = to;
            }
            if (row.startSize > 0)  // broken slabs along the rim
                rock(ground + ways.ahead[$ - 1] * (far * 0.6f) + up * (0.25f * row.startSize * growth), row.startSize * growth * fade * (0.6f + 0.7f * chance(i, 31)), i * 1.7f, i);
        }
    }

    private void wave(const ref KitEffectDef row, const ref Burst b, Vec3 ground, float seconds, float share)
    {
        if (row.point == Point.feet)
        {
            const r = row.startSize / 2 + row.speed * seconds, base = ground + up * lift;
            ring(loose, camera, base, Vec3(1, 0, 0), Vec3(0, 1, 0), r, min(row.width, 0.35f * r, 1.2f) * (1 - share), row.count, core, edge);
            crown(this, base, r, row.length * sin(float(PI) * sqrt(share)), cast(uint) row.speed);
            return;
        }
        // Rings through which something is pushed, one after the other.
        const x = normalized(cross(b.direction, up), Vec3(1, 0, 0)), y = cross(x, b.direction);
        foreach (n; 0 .. max(1, row.count))
        {
            const own = clamp(share * 1.4f - 0.4f * n / max(1, row.count), 0f, 1f);
            if (own > 0 && own < 1)
                ring(loose, camera, b.origin + b.direction * (row.travel * own + 0.5f * n), x, y, lerp(row.startSize, row.endSize, sqrt(own)) / 2, row.width * (1 - own), n, core, edge);
        }
    }

    /// A ball that swallows light: dark inside, a bright rim, and streaks that fall into it.
    private void orb(const ref KitEffectDef row, Vec3 at, float growth, float fade, float clock)
    {
        enum sides = 28;
        const r = lerp(row.startSize, row.endSize, growth) / 2 * fade * (1 + 0.04f * sin(clock * 13));
        foreach (i; 0 .. row.count)
        {
            const beat = clock * (0.9f + 0.5f * chance(i, 32)) + chance(i, 33), p = beat - floor(beat);
            const tilt = 1.2f * (chance(i, 34) - 0.5f);
            Vec3 falls(float q)
            {
                const a = 6.28f * chance(i, 35) + q * 3;
                return at + (around(a) + up * (tilt * (1 - q))) * lerp(row.length, r, q);
            }
            const tail = falls(max(0f, p - 0.2f)), head = falls(p), side = normalized(cross(head - tail, camera.position - head), camera.right) * (row.width * p * fade);
            triangle(this, tail, head + side, head - side, edge);
            triangle(this, lerp(tail, head, 0.4f), head + side * 0.5f, head - side * 0.5f, core);
        }
        const x = camera.right * r, y = camera.up * r;
        foreach (i; 0 .. sides)
        {
            const a = x * cos(2 * float(PI) * i / sides) + y * sin(2 * float(PI) * i / sides);
            const c = x * cos(2 * float(PI) * (i + 1) / sides) + y * sin(2 * float(PI) * (i + 1) / sides);
            const dark = Vec3(0.01f, 0, 0.02f);
            const l = at + a * 0.98f, m = at + c * 0.98f, n = at + a * 1.16f, o = at + c * 1.16f;
            const p = at + a * 0.92f, q = at + c * 0.92f, s = at + a, t = at + c;
            band(loose, l, m, n, o, edge);
            triangle(this, at, s, t, dark);
            band(loose, p, q, s, t, core);
        }
    }

    // Triangles

    package static EffectVertex vertex(Vec3 at, Vec3 colour, float alpha) pure nothrow @nogc @safe
    {
        return EffectVertex(at, Vec4(colour.x, colour.y, colour.z, alpha));
    }

    private void quad(EffectVertex a, EffectVertex b, EffectVertex c, EffectVertex d)
    {
        loose ~= [a, b, c, c, b, d];
    }
}

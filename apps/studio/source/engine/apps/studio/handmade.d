/// Makes a simple shape look as if somebody had made it by hand: beams a little crooked, corners knocked off, wear where it has a reason, and the lengths in
/// yards along which strokes of paint lie. It changes only what is drawn. What is solid has rows of its own. All numbers here are ours.
module engine.apps.studio.handmade;

import engine.apps.studio.shapes : PieceDef, PieceKind, standing;
import engine.assets.model : Vertex;
import engine.core.math : cross, dot, length, normalized, Vec2, Vec3;
import std.algorithm : canFind, clamp, max, min;
import std.math : abs, atan2, PI, sin, sqrt;

/// What wears a thing. A hollow goes down into it, the others are painted over it.
enum Wear : ubyte { moss, soot, bare, hollow }

/// One place that is worn, thickest in its middle and nothing at its edge.
struct Worn
{
    Wear wear;
    Vec3 middle, half;
    float deep = 0;         /// 0 to 1, and of a hollow yards
}

/// How one piece is made. Along is its longest way, and side and up stand across it, all of length 1.
struct Hand
{
    float crook = 0;        /// yards that its middle strays from a straight line. Its ends stay where they are
    float chip = 0;         /// yards that are knocked off some of its corners
    float brush = 0;        /// how far strokes of the brush go from its colour, 0 to 1
    float ink = 0;          /// how much its outline swells and breaks, 0 to 1
    uint seed;
    Vec3 middle, along, side, up;
    Vec3 half;              /// how far it reaches along these three
    bool round;             /// strokes go around it without an edge
    bool turned;            /// the light goes around it without an edge too

    bool works() const pure nothrow @nogc @safe { return crook > 0 || chip > 0 || brush > 0 || ink > 0; }
}

/// Which way the piece lies, for the hand that made it. Stairs are laid step by step, across the way up.
package Hand handOf(const ref PieceDef piece, Vec3 centre)
{
    Vec3 turned(Vec3 p) { return standing(piece, Vec3.init, p); }
    const x = turned(Vec3(1, 0, 0)), y = turned(Vec3(0, 1, 0)), rise = turned(Vec3(0, 0, piece.size.z)) + piece.lean;
    const half = piece.size * 0.5f;
    Hand hand = {crook: piece.crook, chip: piece.chip, brush: piece.brush, ink: piece.ink, seed: piece.seed, middle: centre + rise / 2,
        round: [PieceKind.column, PieceKind.ball, PieceKind.rod].canFind(piece.kind), turned: piece.kind == PieceKind.column && piece.sides > 9};
    const tall = length(rise) / 2, upright = tall > 0 ? normalized(rise) : Vec3(0, 0, 1);
    if (piece.kind != PieceKind.stairs && tall >= half.x && tall >= half.y || piece.kind == PieceKind.column)
    {
        hand.along = upright;
        hand.side = normalized(cross(y, upright));
        hand.up = cross(upright, hand.side);
        hand.half = Vec3(tall, half.x, half.y);
    }
    else
    {
        const isLong = half.x >= half.y && piece.kind != PieceKind.stairs;
        hand.along = isLong ? x : y;
        hand.side = isLong ? y : x * -1;
        hand.up = cross(hand.along, hand.side);
        hand.half = isLong ? Vec3(half.x, half.y, tall) : Vec3(half.y, half.x, tall);
    }
    return hand;
}

/// What is worn on a thing.
package Worn[] wornOf(const PieceDef[] rows, string thing)
{
    Worn[] all;
    foreach (ref piece; rows)
        if (piece.thing == thing && piece.kind >= PieceKind.moss)
            all ~= Worn(cast(Wear)(piece.kind - PieceKind.moss), piece.centre, piece.size * 0.5f, piece.deep);
    return all;
}

pure nothrow @safe:

/// Corners three by three, as triangles whose edges are nowhere longer than this. An edge is cut by its length alone, so that both sides of it agree and no gap opens.
Vertex[] finer(const(Vertex)[] corners, float longest)
{
    Vertex[] all = corners.dup;
    foreach (_; 0 .. 7)
    {
        Vertex[] next;
        next.reserve(all.length * 2);
        bool cut;
        for (size_t i = 0; i + 2 < all.length; i += 3)
        {
            Vertex[3] at = all[i .. i + 3];
            Vertex[3] mid;
            bool[3] far;
            foreach (j; 0 .. 3)
            {
                far[j] = length(at[(j + 1) % 3].position - at[j].position) > longest;
                mid[j] = between(at[j], at[(j + 1) % 3]);
            }
            const many = far[0] + far[1] + far[2];
            cut |= many > 0;
            // turned until the cut edges come first
            size_t t;
            while (many && many < 3 && !(far[t] && (many == 1 || far[(t + 1) % 3])))
                t++;
            const a = at[t], b = at[(t + 1) % 3], c = at[(t + 2) % 3], ab = mid[t], bc = mid[(t + 1) % 3], ca = mid[(t + 2) % 3];
            final switch (many)
            {
            case 0: next ~= [a, b, c]; break;
            case 1: next ~= [a, ab, c, ab, b, c]; break;
            case 2: next ~= [ab, b, bc, a, ab, bc, a, bc, c]; break;
            case 3: next ~= [a, ab, ca, ab, b, bc, bc, c, ca, ab, bc, ca]; break;
            }
        }
        all = next;
        if (!cut)
            break;
    }
    return all;
}

private Vertex between(const Vertex a, const Vertex b)
{
    Vertex one = a;
    one.position = (a.position + b.position) / 2;
    const way = a.normal + b.normal;
    one.normal = length(way) > 0.001f ? normalized(way) : a.normal;
    return one;
}

/// From 0 to 1, always the same for a place and a seed.
float chance(Vec3 at, uint seed) @nogc
{
    static uint whole(float x) { return cast(uint) cast(int)(x * 200 + 20_000.37f); }
    uint x = (whole(at.x) * 0x9E3779B1u) ^ (whole(at.y) * 0x85EBCA77u) ^ (whole(at.z) * 0xC2B2AE3Du) ^ (seed * 0x27D4EB2Fu);
    x = (x ^ x >> 15) * 0x85EBCA77u;
    x = (x ^ x >> 13) * 0xC2B2AE3Du;
    x ^= x >> 16;
    return (x & 0xFFFF) / 65_536.0f;
}

/// How much of a worn place is left here, from 1 in its middle to 0 at its edge.
float share(const ref Worn worn, Vec3 at) @nogc
{
    const x = (at.x - worn.middle.x) / worn.half.x, y = (at.y - worn.middle.y) / worn.half.y, z = (at.z - worn.middle.z) / worn.half.z;
    const left = max(0.0f, 1 - (x * x + y * y + z * z));
    return left * left;
}

/// The piece as somebody made it and as others wore it.
Vertex[] worked(const(Vertex)[] corners, const ref Hand hand, const Worn[] worn)
{
    // a flat face needs corners only where something bends, wears or breaks its line
    enum float longest = 0.7f;
    auto all = hand.crook > 0 || hand.ink > 0 || touches(corners, worn) ? finer(corners, longest) : corners.dup;
    foreach (ref corner; all)
        corner.position = bent(chipped(corner.position, hand), hand);
    foreach (ref corner; all)
    {
        float down = 0;
        foreach (ref one; worn)
            if (one.wear == Wear.hollow)
                down = max(down, one.deep * share(one, corner.position));
        corner.position.z -= down;
    }
    for (size_t i = 0; i + 2 < all.length; i += 3)
        lay(all[i .. i + 3], hand, worn);
    return all;
}

/// Whether anything is worn within the box around these corners.
private bool touches(const(Vertex)[] corners, const Worn[] worn) @nogc
{
    Vec3 low = corners[0].position, high = low;
    foreach (ref corner; corners)
    {
        const at = corner.position;
        low = Vec3(min(low.x, at.x), min(low.y, at.y), min(low.z, at.z));
        high = Vec3(max(high.x, at.x), max(high.y, at.y), max(high.z, at.z));
    }
    foreach (ref one; worn)
    {
        const a = one.middle - one.half, b = one.middle + one.half;
        if (a.x < high.x && b.x > low.x && a.y < high.y && b.y > low.y && a.z < high.z && b.z > low.z)
            return true;
    }
    return false;
}

private Vec3 chipped(Vec3 at, const ref Hand hand) @nogc
{
    if (hand.chip <= 0)
        return at;
    const from = at - hand.middle;
    const a = abs(dot(from, hand.along)) / hand.half.x, s = abs(dot(from, hand.side)) / hand.half.y, u = abs(dot(from, hand.up)) / hand.half.z;
    const corner = a > 0.97f && (hand.round ? sqrt(s * s + u * u) > 0.8f : s > 0.8f && u > 0.8f);
    const luck = chance(at, hand.seed);
    if (!corner || luck > 0.45f)
        return at;
    return at - normalized(from - hand.along * (dot(from, hand.along) * 0.4f)) * (hand.chip * (0.4f + luck * 1.33f));
}

private Vec3 bent(Vec3 at, const ref Hand hand) @nogc
{
    if (hand.crook <= 0)
        return at;
    const t = clamp(dot(at - hand.middle, hand.along) / hand.half.x, -1.0f, 1.0f), free = 1 - t * t;
    const seed = hand.seed * 2.4f;
    return at + hand.side * (hand.crook * free * (0.8f * sin(seed) + 0.7f * sin(3.1f * t + seed * 1.7f)))
        + hand.up * (hand.crook * free * (0.8f * sin(seed * 1.3f + 1) + 0.7f * sin(2.6f * t + seed)));
}

/// Yards along and across for the strokes of one triangle, and what has worn its corners.
private void lay(Vertex[] three, const ref Hand hand, const Worn[] worn)
{
    const middle = (three[0].position + three[1].position + three[2].position) / 3 - hand.middle;
    const face = cross(three[1].position - three[0].position, three[2].position - three[0].position);
    const flat = length(face) > 1e-7f ? normalized(face) : three[0].normal;
    const isEnd = abs(dot(flat, hand.along)) > 0.75f;
    const across = isEnd ? hand.up : normalized(cross(flat, hand.along));
    const radius = (hand.half.y + hand.half.z) / 2, here = atan2(dot(middle, hand.up), dot(middle, hand.side));
    // on a wide floor or wall the brush is wider too
    const broad = clamp(min(hand.half.y, hand.half.x) / 1.4f, 1.0f, 2.4f);
    const moved = Vec2(hand.seed * 7.31f % 64, hand.seed * 3.77f % 64);
    foreach (ref corner; three)
    {
        const from = corner.position - hand.middle;
        float aside = dot(from, across);
        if (hand.round && !isEnd)
        {
            float turn = atan2(dot(from, hand.up), dot(from, hand.side));
            turn += turn - here > PI ? -2 * PI : turn - here < -PI ? 2 * PI : 0;
            aside = turn * radius;
            if (hand.turned)
                corner.normal = normalized(from - hand.along * dot(from, hand.along));
        }
        corner.uv = Vec2(dot(from, isEnd ? hand.side : hand.along) / broad + moved.x, aside / broad + moved.y);
        float[3] much = 0;
        foreach (ref one; worn)
            if (one.wear != Wear.hollow)
                much[one.wear] = max(much[one.wear], one.deep * share(one, corner.position));
        static ubyte part(float share) { return cast(ubyte)(clamp(share, 0.0f, 1.0f) * 255 + 0.5f); }
        corner.bones = [part(hand.brush), part(much[Wear.moss]), part(much[Wear.soot]), part(much[Wear.bare])];
    }
}

/// How wide the line is at a corner whose outline goes this way: 1 is as everywhere, 0 none. It is thick below, thin above, wavers, and now and then breaks off.
float inkAt(Vec3 at, Vec3 way, const ref Hand hand) @nogc
{
    const luck = chance(at, hand.seed + 5);
    const heavy = 1.15f - 0.75f * way.z + 0.8f * (luck - 0.5f);
    const breaks = way.z > -0.3f && chance(at, hand.seed + 11) < 0.13f;
    return clamp(1 + hand.ink * ((breaks ? 0 : heavy) - 1), 0.0f, 2.0f);
}

/// The last number of a corner's outline: 128 is no line, 191 the usual one, 254 twice as wide. 255 is a line by no hand.
ubyte packed(float ink) @nogc
{
    return cast(ubyte)(128 + clamp(ink, 0.0f, 2.0f) * 63 + 0.5f);
}

/// Blossoms as clumps with a torn edge, and gaps between them: so many tufts on a ball of that size around the middle. A tuft is a dab of the brush, flat and
/// lopsided, with no point on it. Rough is how much of the ball is left open. The light falls on all of them as on one ball, with a little of their own.
Vertex[] blossoms(Vec3 size, uint tufts, float rough, uint seed)
{
    import std.math : cos;

    enum uint edges = 8;
    Vertex[] all;
    foreach (i; 0 .. tufts)
    {
        float luck(uint which) { return chance(Vec3(i, which, 0), seed); }
        // spread evenly over the ball, and then out of order
        const z = clamp(1 - 2 * (i + 0.5f) / tufts + 0.25f * (luck(1) - 0.5f), -0.98f, 0.98f), turn = i * 2.39996f + 0.9f * luck(2) + seed;
        const wide = sqrt(1 - z * z);
        const way = Vec3(cos(turn) * wide, sin(turn) * wide, z);
        // the gaps: a slow wave over the ball, so that whole patches are open
        const open = 0.5f + 0.25f * sin(3.1f * way.x + seed * 1.9f) + 0.25f * sin(3.7f * way.y + 2.3f * way.z + seed * 0.7f);
        if (open < rough)
            continue;
        const far = 0.74f + 0.42f * luck(3) * luck(3);
        const heart = Vec3(way.x * size.x, way.y * size.y, way.z * size.z) * (0.5f * far);
        const large = 0.20f + 0.22f * luck(4) * luck(5) + 0.06f * open;
        const face = normalized(way + Vec3(luck(6) - 0.5f, luck(7) - 0.5f, luck(8) - 0.35f) * 1.1f);
        const side = normalized(cross(abs(face.z) < 0.8f ? Vec3(0, 0, 1) : Vec3(1, 0, 0), face)), up = cross(face, side);
        const normal = normalized(way + face * 0.28f + Vec3(0, 0, 0.12f));
        Vec3 rim(uint j)
        {
            const a = 2 * PI * (j % edges + 0.35f * chance(Vec3(i, j % edges, 7), seed)) / edges + 6 * luck(9);
            const r = large * (0.80f + 0.36f * chance(Vec3(i, j % edges, 9), seed));
            return heart + side * (cos(a) * r * 1.12f) + up * (sin(a) * r);
        }
        const top = heart + face * (large * 0.4f), below = heart - face * (large * 0.4f);
        foreach (j; 0 .. edges)
        {
            const a = rim(j), b = rim(j + 1);
            foreach (at; [top, a, b, below, b, a])
                all ~= Vertex(at, normal);
        }
    }
    return all;
}

version (unittest) private Vertex[] square(float side)
{
    Vertex at(float x, float y) { return Vertex(Vec3(x, y, 0), Vec3(0, 0, 1)); }
    return [at(0, 0), at(side, 0), at(side, side), at(0, 0), at(side, side), at(0, side)];
}

unittest // a square of 2 yards has edges of 2 and 2.83. Halved twice they are 0.5 and 0.71, and a third time only the slanted ones: 32 triangles become 64
{
    const all = finer(square(2), 0.6f);
    assert(all.length == 64 * 3);
    float size = 0;
    for (size_t i = 0; i < all.length; i += 3)
    {
        const face = cross(all[i + 1].position - all[i].position, all[i + 2].position - all[i].position);
        assert(face.z > 0);
        size += face.z / 2;
    }
    assert(abs(size - 4) < 0.001f && finer(square(0.4f), 0.6f) == square(0.4f));
}

unittest // a hollow of 0.1 yards is whole in its middle, has 0.75 * 0.75 of it halfway to its edge, and nothing outside. Strokes lie in yards
{
    const dent = Worn(Wear.hollow, Vec3(1, 1, 0), Vec3(1, 1, 1), 0.1f);
    assert(share(dent, Vec3(1, 1, 0)) == 1 && share(dent, Vec3(1.5f, 1, 0)) == 0.5625f && share(dent, Vec3(2.5f, 1, 0)) == 0);
    Hand hand = {brush: 0.2f, middle: Vec3(1, 1, 0), along: Vec3(1, 0, 0), side: Vec3(0, 1, 0), up: Vec3(0, 0, 1), half: Vec3(1, 1, 1)};
    const all = worked(square(2), hand, [dent, Worn(Wear.moss, Vec3(0, 0, 0), Vec3(0.5f, 0.5f, 0.5f), 1)]);
    float lowest = 0, left = 9, right = -9;
    ubyte green;
    foreach (ref corner; all)
    {
        lowest = min(lowest, corner.position.z);
        left = min(left, corner.uv.x);
        right = max(right, corner.uv.x);
        green = max(green, corner.bones[1]);
        assert(corner.bones[0] == 51 && corner.bones[2] == 0);
    }
    assert(abs(lowest + 0.1f) < 1e-5f && abs(right - left - 2) < 1e-5f && green == 255);
}

unittest // the ends of a crooked beam stay where they are, and its middle strays, but no more than 1.5 times what the row says
{
    Hand hand = {crook: 0.1f, seed: 3, along: Vec3(1, 0, 0), side: Vec3(0, 1, 0), up: Vec3(0, 0, 1), half: Vec3(4, 1, 1)};
    assert(length(bent(Vec3(4, 1, 1), hand) - Vec3(4, 1, 1)) < 1e-6f && length(bent(Vec3(-4, 1, 1), hand) - Vec3(-4, 1, 1)) < 1e-6f);
    const off = bent(Vec3(0, 0, 0), hand);
    assert(length(off) > 0.01f && abs(off.y) <= 0.15f && abs(off.z) <= 0.15f && off.x == 0);
}

unittest // the line of no hand stays the usual one, and the packed one keeps its order
{
    Hand none, hand = {ink: 1};
    assert(inkAt(Vec3(1, 2, 3), Vec3(0, 0, 1), none) == 1 && packed(0) == 128 && packed(1) == 191 && packed(2) == 254);
    float above = 0, below = 0;
    foreach (i; 0 .. 100)
    {
        above += inkAt(Vec3(i, 0, 0), Vec3(0, 0, 1), hand) / 100;
        below += inkAt(Vec3(i, 0, 0), Vec3(0, 0, -1), hand) / 100;
    }
    assert(above < 0.65f && below > 1.4f);
}

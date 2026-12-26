/// Makes a simple shape look as if somebody had made it by hand: beams a little crooked, corners knocked off, wear where it has a reason, and the lengths in
/// yards along which strokes of paint lie. It changes only what is drawn. What is solid has rows of its own. All numbers here are ours.
module engine.apps.studio.handmade;

import engine.apps.studio.shapes : PieceDef, PieceKind, Standing;
import engine.apps.studio.pile : Pile;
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
    uint seed;
    Vec3 middle, along, side, up;
    Vec3 half;              /// how far it reaches along these three
    bool round;             /// strokes go around it without an edge
    bool turned;            /// the light goes around it without an edge too

    bool works() const pure nothrow @nogc @safe { return crook > 0 || chip > 0 || brush > 0; }
}

/// Which way the piece lies, for the hand that made it. Stairs are laid step by step, across the way up.
package Hand handOf(const ref PieceDef piece, Vec3 centre)
{
    const turned = Standing(piece, Vec3.init);
    const x = turned(Vec3(1, 0, 0)), y = turned(Vec3(0, 1, 0)), rise = turned(Vec3(0, 0, piece.size.z)) + piece.lean;
    const half = piece.size * 0.5f;
    Hand hand = {crook: piece.crook, chip: piece.chip, brush: piece.brush, seed: piece.seed, middle: centre + rise / 2,
        round: piece.kind == PieceKind.column || piece.kind == PieceKind.ball || piece.kind == PieceKind.rod, turned: piece.kind == PieceKind.column && piece.sides > 9};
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

/// The thing before a hand went over it, or nothing if none did, with a ball for each clump of leaves: what may be in the way needs no more, and is asked for it in every picture.
package PieceDef[] plain(const PieceDef[] rows, string thing)
{
    PieceDef[] all;
    bool byHand;
    foreach (ref row; rows)
        if (row.thing == thing && row.kind < PieceKind.moss)
        {
            PieceDef one = row;
            byHand |= row.crook > 0 || row.chip > 0 || row.brush > 0 || row.kind == PieceKind.blossom;
            one.crook = one.chip = one.brush = 0;
            if (row.kind == PieceKind.blossom)
            {
                one.kind = PieceKind.ball;
                one.centre.z -= row.size.z / 2;
                one.sides = 8;
                one.rough = 0;
            }
            all ~= one;
        }
    return byHand ? all : null;
}

pure nothrow @safe:

/// Corners three by three, as triangles whose edges are cut in the middle as long as that says so. It is asked for each edge alone, so that both sides of it
/// agree and no gap opens.
private void finer(const(Vertex)[] corners, ref Pile!Vertex all, scope bool delegate(Vec3, Vec3) pure nothrow @safe isLong)
{
    all.shrink(0);
    for (size_t i = 0; i + 2 < corners.length; i += 3)
        cut(corners[i], corners[i + 1], corners[i + 2], isLong, 7, all);
}

private void cut(const ref Vertex p, const ref Vertex q, const ref Vertex r, scope bool delegate(Vec3, Vec3) pure nothrow @safe isLong, uint left, ref Pile!Vertex all)
{
    bool[3] far;
    if (left)
        far = [isLong(p.position, q.position), isLong(q.position, r.position), isLong(r.position, p.position)];
    const many = far[0] + far[1] + far[2];
    if (!many)
    {
        auto three = all.extend(3);
        three[0] = p;
        three[1] = q;
        three[2] = r;
        return;
    }
    const Vertex[3] at = [p, q, r];
    // turned until the cut edges come first
    size_t t;
    while (many < 3 && !(far[t] && (many == 1 || far[(t + 1) % 3])))
        t++;
    const a = at[t], b = at[(t + 1) % 3], c = at[(t + 2) % 3], ab = between(a, b);
    void on(const ref Vertex x, const ref Vertex y, const ref Vertex z) { cut(x, y, z, isLong, left - 1, all); }
    if (many == 1)
    {
        on(a, ab, c);
        on(ab, b, c);
        return;
    }
    const bc = between(b, c);
    on(ab, b, bc);
    if (many == 2)
    {
        on(a, ab, bc);
        on(a, bc, c);
        return;
    }
    const ca = between(c, a);
    on(a, ab, ca);
    on(bc, c, ca);
    on(ab, bc, ca);
}

private Vertex between(const ref Vertex a, const ref Vertex b)
{
    Vertex one = a;
    one.position = (a.position + b.position) / 2;
    if (a.normal == b.normal)
        return one;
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
    const off = at - worn.middle;
    if (abs(off.x) >= worn.half.x || abs(off.y) >= worn.half.y || abs(off.z) >= worn.half.z)
        return 0;
    const x = off.x / worn.half.x, y = off.y / worn.half.y, z = off.z / worn.half.z;
    const left = max(0.0f, 1 - (x * x + y * y + z * z));
    return left * left;
}

/// Room for the work on one piece after another.
struct Bench
{
    private Pile!Vertex finer;
    private Pile!Worn worn;
}

/// The piece from this corner on as somebody made it and as others wore it.
void work(ref Pile!Vertex corners, size_t first, const ref Hand hand, const Worn[] all, ref Bench bench)
{
    touching(corners[][first .. $], all, hand.crook * 1.5f, bench.worn);
    const worn = bench.worn[];
    // corners are needed only along what bends and where something wears
    bool isLong(Vec3 a, Vec3 b)
    {
        const way = b - a;
        if (dot(way, way) <= 1)
            return false;
        if (hand.crook > 0 && abs(dot(way, hand.along)) > 1)
            return true;
        const middle = (a + b) / 2, half = Vec3(abs(way.x), abs(way.y), abs(way.z)) / 2;
        foreach (ref one; worn)
        {
            const off = one.middle - middle, reach = one.half + half;
            if (abs(off.x) < reach.x && abs(off.y) < reach.y && abs(off.z) < reach.z)
                return true;
        }
        return false;
    }

    if (hand.crook > 0 || worn.length)
    {
        finer(corners[][first .. $], bench.finer, &isLong);
        corners.shrink(first);
        corners ~= bench.finer[];
    }
    auto made = corners[][first .. $];
    if (hand.crook > 0 || hand.chip > 0)
        foreach (ref corner; made)
            corner.position = bent(chipped(corner.position, hand), hand);
    foreach (ref corner; worn.canFind!(one => one.wear == Wear.hollow) ? made : null)
    {
        float down = 0;
        foreach (ref one; worn)
            if (one.wear == Wear.hollow)
                down = max(down, one.deep * share(one, corner.position));
        corner.position.z -= down;
    }
    for (size_t i = 0; i + 2 < made.length; i += 3)
        lay(made[i .. i + 3], hand, worn);
}

/// What is worn within the box around these corners, and so many yards around it.
private void touching(const(Vertex)[] corners, const Worn[] all, float around, ref Pile!Worn near)
{
    near.shrink(0);
    if (!all.length)
        return;
    Vec3 low = corners[0].position, high = low;
    foreach (ref corner; corners)
    {
        const at = corner.position;
        low = Vec3(min(low.x, at.x), min(low.y, at.y), min(low.z, at.z));
        high = Vec3(max(high.x, at.x), max(high.y, at.y), max(high.z, at.z));
    }
    foreach (ref one; all)
    {
        const a = one.middle - one.half - high, b = low - one.middle - one.half;
        if (max(max(a.x, a.y), a.z) < around && max(max(b.x, b.y), b.z) < around)
            near ~= one;
    }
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
    const turns = hand.round && !isEnd, radius = (hand.half.y + hand.half.z) / 2, here = turns ? atan2(dot(middle, hand.up), dot(middle, hand.side)) : 0;
    // on a wide floor or wall the brush is wider too
    const broad = clamp(min(hand.half.y, hand.half.x) / 1.4f, 1.0f, 2.4f);
    const moved = Vec2(hand.seed * 7.31f % 64, hand.seed * 3.77f % 64);
    foreach (ref corner; three)
    {
        const from = corner.position - hand.middle;
        float aside = dot(from, across);
        if (turns)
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

version (unittest) private Vertex[] square(float side)
{
    Vertex at(float x, float y) { return Vertex(Vec3(x, y, 0), Vec3(0, 0, 1)); }
    return [at(0, 0), at(side, 0), at(side, side), at(0, 0), at(side, side), at(0, side)];
}

unittest // a square of 2 yards has edges of 2 and 2.83. Halved twice they are 0.5 and 0.71, and a third time only the slanted ones: 32 triangles become 64
{
    Pile!Vertex pile;
    finer(square(2), pile, (a, b) => length(b - a) > 0.6f);
    const all = pile[].dup;
    assert(all.length == 64 * 3);
    float size = 0;
    for (size_t i = 0; i < all.length; i += 3)
    {
        const face = cross(all[i + 1].position - all[i].position, all[i + 2].position - all[i].position);
        assert(face.z > 0);
        size += face.z / 2;
    }
    finer(square(0.4f), pile, (a, b) => length(b - a) > 0.6f);
    assert(abs(size - 4) < 0.001f && pile[] == square(0.4f));
}

unittest // a hollow of 0.1 yards is whole in its middle, has 0.75 * 0.75 of it halfway to its edge, and nothing outside. Strokes lie in yards
{
    const dent = Worn(Wear.hollow, Vec3(1, 1, 0), Vec3(1, 1, 1), 0.1f);
    assert(share(dent, Vec3(1, 1, 0)) == 1 && share(dent, Vec3(1.5f, 1, 0)) == 0.5625f && share(dent, Vec3(2.5f, 1, 0)) == 0);
    Hand hand = {brush: 0.2f, middle: Vec3(1, 1, 0), along: Vec3(1, 0, 0), side: Vec3(0, 1, 0), up: Vec3(0, 0, 1), half: Vec3(1, 1, 1)};
    Pile!Vertex all;
    Bench bench;
    all ~= square(2);
    work(all, 0, hand, [dent, Worn(Wear.moss, Vec3(0, 0, 0), Vec3(0.5f, 0.5f, 0.5f), 1)], bench);
    float lowest = 0, left = 9, right = -9;
    ubyte green;
    foreach (ref corner; all[])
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

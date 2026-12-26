/// Crowns of trees: cards that lie on a ball, each with dabs of the brush on it, and the picture of those dabs. The light falls on a clump as on one soft ball.
/// Numbers are ours. Why it is done so: docs/audit/audit-30-handmade-look.md.
module engine.apps.studio.foliage;

import engine.apps.studio.handmade : chance;
import engine.apps.studio.pile : Pile;
import engine.assets.model : Vertex;
import engine.assets.texture : PixelFormat, TextureData;
import engine.core.math : cross, length, normalized, Vec2, Vec3;
import std.algorithm : clamp, max, min;
import std.math : abs, cos, PI, sin, sqrt;

pure nothrow @safe:

/// The picture has two by two tiles, so that not every card has the same dabs.
private enum uint tiles = 2, tile = 128, side = tiles * tile;

/// Adds so many cards on a ball of that size around the middle, six corners each, in this colour. Open is how much of the ball has none: patches, not single holes.
void clump(ref Pile!Vertex all, Vec3 size, uint cards, float open, uint seed, Vec3 colour)
{
    foreach (i; 0 .. cards)
    {
        float luck(uint which) { return chance(Vec3(i, which, 0), seed); }
        // spread evenly over the ball, and then out of order
        const z = clamp(1 - 2 * (i + 0.5f) / cards + 0.25f * (luck(1) - 0.5f), -0.98f, 0.98f), turn = i * 2.39996f + 0.9f * luck(2) + seed;
        const wide = sqrt(1 - z * z);
        const way = Vec3(cos(turn) * wide, sin(turn) * wide, z);
        if (0.5f + 0.25f * sin(3.1f * way.x + seed * 1.9f) + 0.25f * sin(3.7f * way.y + 2.3f * way.z + seed * 0.7f) < open)
            continue;
        const heart = Vec3(way.x * size.x, way.y * size.y, way.z * size.z) * (0.5f * (0.66f + 0.30f * luck(3)));
        // half outwards and half anyhow: so the edge of the crown is ragged from wherever one looks
        const face = normalized(way * 0.75f + Vec3(luck(6) - 0.5f, luck(7) - 0.5f, luck(8) - 0.5f) * 1.7f);
        const first = normalized(cross(abs(face.z) < 0.8f ? Vec3(0, 0, 1) : Vec3(1, 0, 0), face)), second = cross(face, first);
        const lies = 2 * PI * luck(9), half = min(0.42f + 0.11f * size.x * (0.7f + 0.6f * luck(4)), 0.45f * max(size.x, size.y, size.z));
        const right = first * (cos(lies) * half) + second * (sin(lies) * half), up = first * (-sin(lies) * half) + second * (cos(lies) * half);
        const which = cast(uint)(luck(5) * tiles * tiles);
        Vertex corner(float x, float y)
        {
            const at = heart + right * x + up * y;
            const round = Vec3(at.x / size.x, at.y / size.y, at.z / size.z);
            Vertex one = Vertex(at, normalized(normalized(round) + Vec3(0, 0, 0.15f)));
            one.uv = Vec2((which % tiles + 0.5f + 0.5f * x) / tiles, (which / tiles + 0.5f + 0.5f * y) / tiles);
            // the way to this corner from the middle of its card, for the shader, which makes cards larger where there are fewer
            static ubyte part(float share) { return cast(ubyte)(clamp(share, 0.0f, 1.0f) * 255 + 0.5f); }
            const out_ = normalized(right * x + up * y) * 0.5f + Vec3(0.5f, 0.5f, 0.5f);
            one.weights = [part(out_.x), part(out_.y), part(out_.z), 255];
            one.bones = [part(colour.x), part(colour.y), part(colour.z), 0];
            return one;
        }
        const Vertex[4] four = [corner(-1, -1), corner(1, -1), corner(1, 1), corner(-1, 1)];
        static immutable size_t[6] order = [0, 1, 2, 0, 2, 3];
        foreach (k; order)
            all ~= four[k];
    }
}

/// Cards in another order, always the same one, so that a part of them from the first on is spread over the whole crown. For what is far away.
void shuffle(uint[] indices)
{
    foreach_reverse (i; 1 .. indices.length / 6)
    {
        const other = cast(size_t)(chance(Vec3(i % 97, i / 97, 0), 77) * (i + 1));
        foreach (k; 0 .. 6)
        {
            const kept = indices[i * 6 + k];
            indices[i * 6 + k] = indices[other * 6 + k];
            indices[other * 6 + k] = kept;
        }
    }
}

/// The dabs, some lighter and some darker, for every crown. Its alpha is one half at the edge of a dab and falls slowly, so that the edge is sharp at any size.
TextureData dabs()
{
    enum uint many = 54;
    enum float steep = 5, margin = 0.5f / steep;
    auto whole = new ubyte[side * side * 4];
    foreach (i, ref part; whole)
        part = i % 4 == 3 ? 0 : 235;
    foreach (number; 0 .. tiles * tiles)
        foreach (i; 0 .. many)
        {
            float luck(uint which) { return chance(Vec3(i, which, number), 5); }
            // denser towards the middle, and none cut off by the edge of its tile
            const large = 0.075f + 0.065f * luck(3), far = min(0.80f * sqrt((i + 0.5f) / many) * (0.85f + 0.2f * luck(1)), 0.97f - large * 1.25f);
            const turn = i * 2.39996f + luck(2), middleX = cos(turn) * far, middleY = sin(turn) * far;
            const lies = Vec2(cos(PI * luck(4)), sin(PI * luck(4)));
            const light = cast(ubyte)(255 * (0.84f + 0.16f * luck(5)));
            const reach = large * 1.4f + margin;
            static uint point(float at) { return cast(uint) clamp((at + 1) * tile / 2, 0.0f, float(tile)); }
            foreach (y; point(middleY - reach) .. point(middleY + reach))
                foreach (x; point(middleX - reach) .. point(middleX + reach))
                {
                    const dx = (x + 0.5f) * 2 / tile - 1 - middleX, dy = (y + 0.5f) * 2 / tile - 1 - middleY;
                    const u = (dx * lies.x + dy * lies.y) / 1.2f, v = (dy * lies.x - dx * lies.y) / 0.9f, round = u * u + v * v + 1e-6f;
                    // three soft corners, so that no dab is an egg
                    const inside = large - sqrt(round) - 0.16f * u * (u * u - 3 * v * v) / round;
                    if (inside <= -margin)
                        continue;
                    const to = ((number / tiles * tile + y) * side + number % tiles * tile + x) * 4;
                    const alpha = cast(ubyte)(clamp(0.5f + inside * steep, 0.0f, 1.0f) * 255 + 0.5f);
                    // of those that lie over each other the last one is seen
                    if (inside > 0 || whole[to + 3] < 128 && alpha > whole[to + 3])
                        whole[to .. to + 3] = light;
                    whole[to + 3] = max(whole[to + 3], alpha);
                }
        }
    TextureData data = {format: PixelFormat.rgba8, width: side, height: side, levels: [whole]};
    const covers = covered(whole, 1);
    // down to four points for a tile. Further down the tiles would run into each other
    const(ubyte)[] last = whole;
    for (uint wide = side / 2; wide >= tiles * 4; wide /= 2)
    {
        last = halved(last, wide);
        data.levels ~= strengthened(last, covers);
    }
    return data;
}

private float covered(const ubyte[] picture, float times)
{
    size_t many;
    for (size_t i = 3; i < picture.length; i += 4)
        many += picture[i] * times >= 127.5f;
    return many * 4.0f / picture.length;
}

private ubyte[] halved(const ubyte[] from, uint wide)
{
    auto to = new ubyte[wide * wide * 4];
    foreach (y; 0 .. wide)
        foreach (x; 0 .. wide)
            foreach (k; 0 .. 4)
            {
                const i = (y * 2 * wide * 2 + x * 2) * 4 + k;
                to[(y * wide + x) * 4 + k] = cast(ubyte)((from[i] + from[i + 4] + from[i + wide * 8] + from[i + wide * 8 + 4] + 2) / 4);
            }
    return to;
}

/// With so much more alpha that as much of it is there as in the large picture. Otherwise a crown grows bald with distance (Castaño, "Computing Alpha Mipmaps").
private ubyte[] strengthened(const ubyte[] picture, float covers)
{
    float low = 0.5f, high = 4;
    foreach (_; 0 .. 12)
    {
        const middle = (low + high) / 2;
        (covered(picture, middle) < covers ? low : high) = middle;
    }
    auto all = picture.dup;
    for (size_t i = 3; i < all.length; i += 4)
        all[i] = cast(ubyte) min(255.0f, all[i] * high + 0.5f);
    return all;
}

unittest // 256, 128, 64, 32, 16 and 8 points wide, and each as much covered as the first, to a twentieth
{
    const data = dabs;
    assert(data.width == 256 && data.levels.length == 6 && data.levels[5].length == 8 * 8 * 4);
    const first = covered(data.levels[0], 1);
    assert(first > 0.3f && first < 0.5f);
    foreach (level; data.levels[1 .. 5])
        assert(abs(covered(level, 1) - first) < 0.05f);
}

unittest // the cards stay near their ball, and are the same ones in another order after shuffling
{
    import std.algorithm : sort;

    Pile!Vertex pile;
    clump(pile, Vec3(4, 4, 3), 100, 0, 3, Vec3(1, 0.5f, 0));
    assert(pile.length == 600);
    foreach (ref one; pile[])
        assert(length(one.position) < 2 + 1.42f * (0.42f + 0.44f * 1.3f) && one.uv.x >= 0 && one.uv.x <= 1);
    uint[] order;
    foreach (i; 0 .. 600)
        order ~= i;
    shuffle(order);
    assert(order[0] % 6 == 0 && order[1] == order[0] + 1 && order[0 .. 6] != [0, 1, 2, 3, 4, 5]);
    order.sort();
    foreach (i, one; order)
        assert(one == i);
}

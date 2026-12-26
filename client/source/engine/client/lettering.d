/// Our own letters for blows: each is a few strokes of a broad brush, cut and bent anew in every picture. No font and no picture of a letter is used.
module engine.client.lettering;

import engine.core.math : Vec2;
import std.math : abs, sqrt;

alias Triangle = Vec2[3];

/// Strokes from corner to corner, in a box one high whose upper left corner is 0, 0.
struct Letter
{
    float width = 0;
    Vec2[][] strokes;
}

/// Letter, width and strokes, in hundredths. All shapes are ours.
private enum string[] rows = [
    "0 60 12,2 50,0 60,14 58,86 46,100 10,98 0,84 2,16 14,0",
    "1 40 4,24 32,0 30,104",
    "2 62 2,22 14,2 48,0 60,16 55,42 2,97 66,93",
    "3 60 2,5 58,0 27,40 56,50 57,84 40,100 0,94",
    "4 66 40,0 0,67 68,62;47,34 44,106",
    "5 60 60,0 12,4 8,45 46,40 60,54 56,86 42,100 0,95",
    "6 60 52,0 17,20 2,60 6,90 18,100 46,98 58,84 56,60 44,50 8,57",
    "7 60 0,6 62,0 22,106",
    "8 60 48,37 54,12 44,0 14,2 6,14 10,36 52,60 58,84 46,99 14,100 2,88 6,66 48,37",
    "9 60 54,42 16,49 3,36 4,13 18,0 46,2 57,14 54,52 28,106",
    ", 16 12,86 2,118",
    ". 16 8,90 7,102",
    "( 26 22,-4 6,20 4,80 20,108",
    ") 26 4,-4 20,20 22,80 6,108",
    "+ 58 2,53 56,47;31,22 26,80",
    "- 50 2,53 50,48",
    "' 16 12,0 4,30",
    "! 20 14,0 8,66;7,90 6,102",
    "A 66 0,104 34,0 64,102;14,66 58,62",
    "B 60 6,0 4,100;4,2 48,4 52,38 8,48 56,54 56,90 2,99",
    "C 60 60,14 44,0 14,4 2,22 2,80 16,99 62,90",
    "D 62 6,0 4,100;2,2 44,4 60,24 56,78 40,97 2,99",
    "E 56 56,0 6,4 4,97 60,93;6,48 46,45",
    "F 54 58,0 6,4 3,106;6,50 44,46",
    "G 62 58,12 42,0 14,4 2,22 2,80 16,99 54,94 58,54 32,56",
    "H 62 6,0 3,104;58,0 55,106;6,52 56,47",
    "I 20 12,0 8,106",
    "J 50 44,0 42,82 28,100 0,92",
    "K 60 6,0 3,104;58,0 10,52 62,106",
    "L 52 6,0 4,97 58,92",
    "M 76 2,106 10,0 38,60 66,0 72,106",
    "N 64 3,104 6,0 56,100 60,0",
    "O 62 12,2 50,0 61,14 59,86 47,100 11,98 1,84 3,16 14,0",
    "P 58 5,106 6,2 46,2 58,16 54,46 8,56",
    "Q 64 12,2 50,0 61,14 59,86 47,100 11,98 1,84 3,16 14,0;38,74 68,112",
    "R 60 4,104 6,2 46,2 56,16 52,44 8,54 62,106",
    "S 58 58,8 40,0 12,4 3,20 8,40 50,56 57,76 44,98 0,94",
    "T 60 0,5 62,0;32,3 28,106",
    "U 62 5,0 3,82 16,100 44,98 57,82 59,0",
    "V 62 2,0 30,102 62,0",
    "W 80 2,0 18,100 40,38 60,100 80,0",
    "X 62 2,0 60,104;60,0 0,102",
    "Y 60 0,0 30,50;62,0 24,106",
    "Z 60 2,5 60,0 2,97 66,92",
];

private immutable Letter[128] letters = made();

private Letter[128] made() @safe
{
    import std.array : split;
    import std.conv : to;

    Letter[128] all;
    foreach (row; rows)
    {
        const parts = row.split(' ');
        Letter letter = {width: parts[1].to!int / 100f};
        letter.strokes ~= null;
        foreach (part; parts[2 .. $])
        {
            // A semicolon lifts the brush.
            foreach (i, corner; part.split(';'))
            {
                if (i)
                    letter.strokes ~= null;
                const at = corner.split(',');
                letter.strokes[$ - 1] ~= Vec2(at[0].to!int / 100f, at[1].to!int / 100f);
            }
        }
        all[row[0]] = letter;
    }
    return all;
}

/// Capitals only. What has no shape is an empty space.
ref immutable(Letter) letterOf(dchar code) @safe
{
    import std.ascii : toUpper;

    return letters[code < 128 ? toUpper(code) : 0];
}

/// From a letter's left edge to the next one's.
float stepOf(dchar code) @safe
{
    const width = letterOf(code).width;
    return width > 0 ? width + 0.2f : 0.4f;
}

/// The same number for the same seed, 0 to 1.
float chance(uint seed) pure nothrow @nogc @safe
{
    seed = (seed ^ 61) ^ (seed >> 16);
    seed *= 9;
    seed ^= seed >> 4;
    seed *= 0x27d4eb2d;
    seed ^= seed >> 15;
    return (seed & 0xffffff) / float(0x1000000);
}

/// The strokes as triangles. A broad brush held at an angle: thick downwards, thin across, blunt where it is set down and sharp where it leaves.
/// Weight widens every edge by so much, ink is the share of its thickness that is left, and unrest moves the corners.
void brush(ref Triangle[] shape, const ref Letter letter, float weight, float ink, float unrest, uint seed)
{
    if (ink <= 0)
        return;
    foreach (s, stroke; letter.strokes)
    {
        Vec2 corner(size_t i)
        {
            const n = seed + cast(uint) (s * 64 + i * 2);
            return stroke[i] + Vec2(chance(n) - 0.5f, chance(n + 1) - 0.5f) * (2 * unrest);
        }
        foreach (i; 1 .. stroke.length)
        {
            const from = corner(i - 1), to = corner(i), way = to - from;
            const long_ = sqrt(way.x * way.x + way.y * way.y);
            if (long_ < 1e-4f)
                continue;
            const along = way / long_, across = Vec2(-along.y, along.x);
            const half = (0.045f + 0.062f * abs(along.x * 0.5f + along.y * 0.87f) + weight) * ink;
            const leaves = i + 1 == stroke.length;
            const tip = leaves ? half * 0.3f + weight * ink * 0.7f : half;
            const start = from - along * (half * 0.6f), end = to + along * (leaves ? 0.09f * ink + weight : half * 0.6f);
            const slant = along * (half * 0.4f);
            const a = start + across * half - slant, b = start - across * half + slant;
            const c = end + across * tip - slant, d = end - across * tip + slant;
            shape ~= [a, b, c];
            shape ~= [c, b, d];
        }
    }
}

/// The part of a triangle on that side of a line, where point * normal is at least edge.
void clip(ref Triangle[] kept, const Triangle whole, Vec2 normal, float edge)
{
    Vec2[4] corners;
    size_t count;
    foreach (i; 0 .. 3)
    {
        const here = whole[i], next = whole[(i + 1) % 3];
        const a = here.x * normal.x + here.y * normal.y - edge, b = next.x * normal.x + next.y * normal.y - edge;
        if (a >= 0)
            corners[count++] = here;
        if ((a >= 0) != (b >= 0))
            corners[count++] = here + (next - here) * (a / (a - b));
    }
    foreach (i; 2 .. count)
        kept ~= [corners[0], corners[i - 1], corners[i]];
}

unittest // every sign that a blow or a goal can show has strokes, and they stay near their box
{
    foreach (dchar code; "0123456789,.()+-!' ABCDEFGHIJKLMNOPQRSTUVWXYZ")
    {
        Triangle[] shape;
        brush(shape, letterOf(code), 0, 1, 0, 1);
        assert((shape.length > 0) == (code != ' '));
        foreach (ref one; shape)
            foreach (corner; one)
                assert(corner.x > -0.25f && corner.x < letterOf(code).width + 0.3f && corner.y > -0.2f && corner.y < 1.4f);
    }
    assert(letterOf('m') == letterOf('M') && letterOf('é').strokes.length == 0);
    Triangle[] none;
    brush(none, letterOf('7'), 0.1f, 0, 0, 1);
    assert(none.length == 0);
}

unittest // a square corner cut off: 4 by 4 halves to 8, of which 2 lie beyond x = 2
{
    static float area(const Triangle[] all)
    {
        float sum = 0;
        foreach (ref t; all)
            sum += abs((t[1].x - t[0].x) * (t[2].y - t[0].y) - (t[2].x - t[0].x) * (t[1].y - t[0].y)) / 2;
        return sum;
    }
    const Triangle whole = [Vec2(0, 0), Vec2(4, 0), Vec2(0, 4)];
    Triangle[] right, left;
    clip(right, whole, Vec2(1, 0), 2);
    clip(left, whole, Vec2(-1, 0), -2);
    assert(abs(area(right) - 2) < 1e-5 && abs(area(left) - 6) < 1e-5);
}

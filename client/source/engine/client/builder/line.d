/// A row of things along a stroke. What is as long as the space between two stands edge to edge, with something in each joint if the rows say so; anything else stands
/// evenly spaced and looks along the stroke. Nothing is ever stretched: what is left of the stroke stays bare. All ours.
module engine.client.builder.line;

import engine.core.math : length, Quat, Vec3;
import engine.core.placing : Piece, placingOf;
import std.algorithm : max, min;
import std.math : abs, atan2, ceil, floor, sqrt;

/// What is to stand there. Lengths in yards, at its own size.
struct Row
{
    Piece piece;
    float length = 0;               /// along the stroke
    float every = 0;                /// from the middle of one to that of the next
    Piece joint;                    /// thing 0: none
    float jointScale = 1;           /// of its own size

    bool joins;                     /// it stands edge to edge when nothing puts more between

    bool isChain() const { return joins && every <= length * 1.001f; }
}

/// The numbers of the rows for it.
struct RowRules
{
    float closes = 0;               /// so near its beginning the stroke is a ring
    float ringShare = 0;            /// so much of its size each may become larger or smaller for that
    size_t leastRing;
    float step = 0;                 /// so much higher or lower than the last one it ends
}

enum Ends : ubyte { whole, stroke, step, full }

struct Laid
{
    Piece[] pieces;                 /// in the order of the stroke
    size_t things, joints;
    bool isRing;
    Ends ends;                      /// why there are not more. Stroke: two hundred in one
}

/// Where the floor is next to this height. Not a number: there is none.
alias Floors = float delegate(Vec3 at);

float flat(Vec3 way) pure nothrow @nogc @safe
{
    return sqrt(way.x * way.x + way.y * way.y);
}

/// Most: what one stroke can send, and room: what the world still takes.
Laid lay(const(Vec3)[] path, const Row row, const RowRules rules, size_t most, size_t room, scope Floors floors)
{
    if (path.length < 2)
        return Laid.init;
    float share = 1;
    Vec3[] stands = row.isChain ? chain(path, row.length) : spread(path, row.every);
    bool isRing;
    if (flat(path[$ - 1] - path[0]) <= rules.closes)
    {
        const round = path ~ path[0];
        auto closed = row.isChain ? ring(round, row.length, stands.length, rules, share) : spreadRound(round, row.every, rules);
        if (closed.length)
        {
            stands = closed;
            isRing = true;
        }
    }
    return row.isChain ? link(stands, row, share, isRing, rules, min(most, room), most <= room, floors) : line(stands, row, isRing, rules, min(most, room), most <= room, floors);
}

/// The corners of a chain whose links are so long, each on the stroke.
private Vec3[] chain(const Vec3[] path, float link)
{
    Vec3[] all = [path[0]];
    Vec3 last = path[0];
    foreach (i; 1 .. path.length)
    {
        Vec3 from = path[i - 1];
        while (true)
        {
            const share = leaves(from, path[i], last, link);
            if (share > 1)
                break;
            last = from = from + (path[i] - from) * share;
            all ~= last;
        }
    }
    return all;
}

/// At which part of the way from one place to another it is so far from the middle. More than 1: it stays nearer.
private float leaves(Vec3 from, Vec3 to, Vec3 middle, float far)
{
    const way = to - from, away = from - middle;
    const a = way.x * way.x + way.y * way.y, b = way.x * away.x + way.y * away.y, c = away.x * away.x + away.y * away.y - far * far;
    const under = b * b - a * c;
    if (a < 1e-9f || under < 0)
        return 2;
    const share = (-b + sqrt(under)) / a;
    return share < 0 ? 2 : share;
}

/// Closed with links that are all a little longer or shorter, or nothing if it can not be. Links of the open chain: about so many it will have.
private Vec3[] ring(const Vec3[] round, float link, size_t corners, const RowRules rules, out float share)
{
    share = 1;
    float best = float.infinity;
    Vec3[] found;
    foreach (count; max(corners, 2) - 1 .. corners + 2)
    {
        if (count < rules.leastRing)
            continue;
        /// How much is missing to the beginning after all links but the last. The longer they are, the less.
        float gap(float share, out Vec3[] all)
        {
            all = chain(round, link * share);
            if (all.length < count)
                return -float.infinity;
            all = all[0 .. count];
            return flat(all[$ - 1] - round[0]) - link * share;
        }
        float low = 1 - rules.ringShare, high = 1 + rules.ringShare;
        Vec3[] all;
        if (gap(low, all) < 0 || gap(high, all) > 0)
            continue;
        foreach (_; 0 .. 20)
        {
            const half = (low + high) / 2;
            (gap(half, all) > 0 ? low : high) = half;
        }
        gap(low, all);
        if (all.length == count && abs(low - 1) < best)
        {
            best = abs(low - 1);
            share = low;
            found = all;
        }
    }
    return found;
}

private float lengthOf(const Vec3[] path)
{
    float all = 0;
    foreach (i; 1 .. path.length)
        all += flat(path[i] - path[i - 1]);
    return all;
}

/// Places on the stroke, always as far apart along it.
private Vec3[] spread(const Vec3[] path, float every)
{
    Vec3[] all = [path[0]];
    float rest = every;
    foreach (i; 1 .. path.length)
    {
        const way = path[i] - path[i - 1], far = flat(way);
        float at = rest;
        for (; at <= far; at += every)
            all ~= path[i - 1] + way * (at / far);
        rest = at - far;
    }
    return all;
}

private Vec3[] spreadRound(const Vec3[] round, float every, const RowRules rules)
{
    const whole = lengthOf(round), count = cast(size_t) max(1, floor(whole / every + 0.5f));
    if (count < rules.leastRing || abs(whole / count / every - 1) > rules.ringShare)
        return null;
    auto all = spread(round, whole / count);
    return all[0 .. min($, count)];
}

/// The things between the corners, and what stands in these.
private Laid link(const Vec3[] corners, const Row row, float share, bool isRing, const RowRules rules, size_t most, bool byStroke, scope Floors floors)
{
    Laid laid = {isRing: isRing};
    const links = isRing ? corners.length : corners.length - 1;
    float height = corners[0].z;
    bool stands(Vec3 at, out float floor)
    {
        floor = floors(Vec3(at.x, at.y, height));
        if (floor == floor && abs(floor - height) <= rules.step)
            return true;
        laid.ends = Ends.step;
        return false;
    }
    void joint(Vec3 at, float floor)
    {
        Piece piece = row.joint;
        piece.placing = placingOf(Vec3(at.x, at.y, floor), Quat.init, row.jointScale * share);
        laid.pieces ~= piece;
        laid.joints++;
    }
    foreach (i; 0 .. links)
    {
        const from = corners[i], to = corners[(i + 1) % $], middle = (from + to) * 0.5f;
        const isFirst = i == 0, isLast = isRing && i == links - 1;
        const more = 1 + (row.joint.thing ? isFirst + !isLast : 0);
        if (laid.pieces.length + more > most)
        {
            laid.ends = byStroke ? Ends.stroke : Ends.full;
            break;
        }
        float under, first, last;
        if (!stands(middle, under) || row.joint.thing && (isFirst && !stands(from, first) || !isLast && !stands(to, last)))
            break;
        height = under;
        if (row.joint.thing && isFirst)
            joint(from, first);
        Piece piece = row.piece;
        piece.placing = placingOf(Vec3(middle.x, middle.y, under), Quat.around(Vec3(0, 0, 1), atan2(to.y - from.y, to.x - from.x)), share);
        laid.pieces ~= piece;
        laid.things++;
        if (row.joint.thing && !isLast)
            joint(to, last);
    }
    laid.isRing = isRing && laid.things == links;
    return laid;
}

private Laid line(const Vec3[] places, const Row row, bool isRing, const RowRules rules, size_t most, bool byStroke, scope Floors floors)
{
    Laid laid = {isRing: isRing};
    float height = places[0].z;
    foreach (i, at; places)
    {
        if (laid.pieces.length == most)
        {
            laid.ends = byStroke ? Ends.stroke : Ends.full;
            break;
        }
        const floor = floors(Vec3(at.x, at.y, height));
        if (!(abs(floor - height) <= rules.step))
        {
            laid.ends = Ends.step;
            break;
        }
        height = floor;
        const before = i ? places[i - 1] : isRing ? places[$ - 1] : at, after = i + 1 < places.length ? places[i + 1] : isRing ? places[0] : at;
        Piece piece = row.piece;
        piece.placing = placingOf(Vec3(at.x, at.y, floor), Quat.around(Vec3(0, 0, 1), atan2(after.y - before.y, after.x - before.x)), 1);
        laid.pieces ~= piece;
        laid.things++;
    }
    laid.isRing = isRing && laid.things == places.length;
    return laid;
}

version (unittest)
{
    import engine.core.placing : positionOf, rotationOf, scaleOf;
    import std.conv : text;

    private enum Row walls = {Piece(6), 4, 4, Piece(3), 1.1f, true}, lanterns = {Piece(40), 1.25f, 5};
    private enum RowRules plain = {2, 0.1f, 5, 1};
    private float level(Vec3 at) { return 0; }
    private Laid drawn(const Vec3[] path, const Row row, size_t room = 1000, Floors floors = null)
    {
        import std.functional : toDelegate;

        return lay(path, row, plain, 200, room, floors ? floors : toDelegate(&level));
    }
    private bool isAt(const Piece piece, float x, float y, float z = 0) { return length(positionOf(piece.placing) - Vec3(x, y, z)) < 0.011f; }
}

unittest // 13 yards along x are three walls of 4 and four posts, and a yard stays bare. 3.9 yards are none
{
    const laid = drawn([Vec3(1, 2, 0), Vec3(14, 2, 0)], walls);
    assert(laid.things == 3 && laid.joints == 4 && laid.pieces.length == 7 && !laid.ends && !laid.isRing);
    assert(isAt(laid.pieces[0], 1, 2) && laid.pieces[0].thing == 3 && isAt(laid.pieces[1], 3, 2) && laid.pieces[1].thing == 6 && isAt(laid.pieces[2], 5, 2));
    assert(isAt(laid.pieces[5], 11, 2) && isAt(laid.pieces[6], 13, 2));
    assert(!drawn([Vec3(0, 0, 0), Vec3(3.9f, 0, 0)], walls).pieces.length && !drawn([Vec3(0, 0, 0)], walls).pieces.length);
}

unittest // 6 yards along x and then along y. The second wall goes from 4, 0 to 6, sqrt(16 - 4) = 3.464: the corner is cut off, and it is turned by 60 degrees
{
    const laid = drawn([Vec3(0, 0, 0), Vec3(6, 0, 0), Vec3(6, 8, 0)], walls);
    assert(laid.things == 3 && isAt(laid.pieces[3], 5, 1.732f) && isAt(laid.pieces[4], 6, 3.464f));
    const way = rotationOf(laid.pieces[3].placing).rotate(Vec3(1, 0, 0));
    assert(length(way - Vec3(0.5f, 0.866f, 0)) < 0.002f, text(way));
}

unittest // A square of 10.5 yards ends 1 yard before its beginning. Ten walls are 40 of 42 yards, cut at the corners. It closes, and each is as much larger as the others
{
    const laid = drawn([Vec3(0, 0, 0), Vec3(10.5f, 0, 0), Vec3(10.5f, 10.5f, 0), Vec3(0, 10.5f, 0), Vec3(0, 1, 0)], walls);
    assert(laid.isRing && laid.things == laid.joints && laid.things == 10, text(laid.things));
    const share = scaleOf(laid.pieces[1].placing);
    assert(share >= 0.9f && share <= 1.1f && share != 1);
    foreach (i; 0 .. 10)        // each wall reaches from one post to the next
    {
        const a = positionOf(laid.pieces[i * 2].placing), b = positionOf(laid.pieces[(i * 2 + 2) % 20].placing);
        assert(abs(length(b - a) - 4 * share) < 0.04f, text(i, " ", length(b - a)));
        assert(scaleOf(laid.pieces[i * 2 + 1].placing) == share);
    }
    // Four walls are no ring: a square of 4
    assert(!drawn([Vec3(0, 0, 0), Vec3(4, 0, 0), Vec3(4, 4, 0), Vec3(0, 4, 0), Vec3(0, 0.5f, 0)], walls).isRing);
}

unittest // Lanterns every 5 yards on 12: at 0, 5 and 10. On a ring of 40 yards there are eight
{
    const laid = drawn([Vec3(0, 0, 0), Vec3(0, 12, 0)], lanterns);
    assert(laid.things == 3 && !laid.joints && isAt(laid.pieces[1], 0, 5) && isAt(laid.pieces[2], 0, 10));
    const way = rotationOf(laid.pieces[1].placing).rotate(Vec3(1, 0, 0));
    assert(length(way - Vec3(0, 1, 0)) < 0.001f);
    const round = drawn([Vec3(0, 0, 0), Vec3(10, 0, 0), Vec3(10, 10, 0), Vec3(0, 10, 0), Vec3(0, 1, 0)], lanterns);
    assert(round.isRing && round.things == 8 && isAt(round.pieces[2], 10, 0) && isAt(round.pieces[7], 0, 5));
}

unittest // The floor goes up by 0.75 at x = 6 and by 1.25 more at x = 14. The walls of 4 yards follow the first, and the line ends before the second
{
    float stairs(Vec3 at) { return at.x < 6 ? 0 : at.x < 14 ? 0.75f : 2; }
    const laid = drawn([Vec3(0, 0, 0), Vec3(24, 0, 0)], walls, 1000, &stairs);
    assert(laid.ends == Ends.step && laid.things == 3 && laid.joints == 4);
    assert(isAt(laid.pieces[1], 2, 0) && isAt(laid.pieces[3], 6, 0, 0.75f) && isAt(laid.pieces[5], 10, 0, 0.75f));
}

unittest // 200 in one stroke: 99 walls and 100 posts, for one more wall would be 201 with its post. Lanterns fill it. With room for 10 the world is full after 4 walls and 5 posts
{
    const long_ = [Vec3(0, 0, 0), Vec3(2000, 0, 0)];
    auto laid = drawn(long_, walls);
    assert(laid.ends == Ends.stroke && laid.things == 99 && laid.joints == 100);
    assert(drawn(long_, lanterns).things == 200);
    laid = drawn(long_, walls, 10);
    assert(laid.ends == Ends.full && laid.things == 4 && laid.joints == 5);
}

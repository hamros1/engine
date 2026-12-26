/// How one gets to a place on foot: from where one is, the farthest point of the way that can be walked to in a straight line. It is found once for each place, a
/// little in every picture, from the place outwards. Only the client asks, for the flame of a goal. All ours.
module engine.client.footways;

import engine.core.math : Vec3;
import engine.game.collision : Capsule, CollisionMap;
import engine.game.defs : MovementDef;
import std.algorithm : max, min;
import std.container : BinaryHeap;
import std.math : abs, floor, sqrt;

package float flat(Vec3 way) @safe pure nothrow @nogc
{
    return sqrt(way.x * way.x + way.y * way.y);
}

/// Where to go next. Left: from here to the end, on foot.
package struct NextStep
{
    bool there, isEnd;
    Vec3 foot;
    float left = 0;
}

package final class Footways
{
    private enum float wide = 1;                    // yards between two points
    private enum int side = 320;                    // of them, with the end in the middle
    private enum size_t most = 24_000, atOnce = 60; // points in all, and in one picture
    private enum double asks = 150, settles = 400, waits = 1200;    // ms between two looks, until another place counts, and until one that is only better does
    private enum float reached = 3, better = 10, apart = 4;     // yards
    private enum float steepest = 1.2f;             // yards up for one ahead, 50 degrees
    private enum float narrow = 3;                  // a yard of it counts like so many
    private enum float edge = 0.5f, over = 0.25f;  // yards: the highest that one is sent up at once, for a body gets up a higher one only straight on; and over the head

    private static struct Point
    {
        Vec3 foot;
        float left = 0;                             /// to the end
        float cost = float.infinity;                /// the same, and more for what is narrow
        uint on;                                    /// the next one towards it
        uint above;                                 /// another floor at the same place, or 0
        bool isShut;                                /// nobody can stand here
        bool isNarrow;                              /// a wall or a drop is beside it
        bool isDone;
        ubyte room;                                 /// whether all is open and level around it: 0 is not known yet, 1 no, 2 yes
    }

    private static struct Open { float cost; uint point; }

    private const CollisionMap map;
    private const Vec3 end;
    private const MovementDef body_;
    private Point[] points = [Point.init];          /// 0 is none
    private uint[] first;                           /// at each place
    private BinaryHeap!(Open[], "a.cost > b.cost") open;
    private NextStep held;
    private double asked = -double.infinity, since;
    private NextStep now;

    this(const CollisionMap map, Vec3 end, const MovementDef body_)
    {
        this.map = map;
        this.end = end;
        this.body_ = body_;
        first = new uint[side * side];
        open = typeof(open)(new Open[0], 0);
        const start = pointAt(end, 0, 0);
        if (start && !points[start].isShut)
        {
            points[start].cost = 0;
            open.insert(Open(0, start));
        }
    }

    bool isFor(const CollisionMap map, Vec3 end) const { return this.map is map && this.end == end; }
    bool isDone() { return open.empty || points.length >= most; }

    /// A part of the search.
    void search(size_t many = atOnce)
    {
        while (many && !isDone)
        {
            const next = open.front;
            open.removeFront();
            if (points[next.point].isDone)
                continue;
            points[next.point].isDone = true;
            many--;
            foreach (y; -1 .. 2)
                foreach (x; -1 .. 2)
                    if (x || y)
                        reach(next.point, x, y);
        }
    }

    private void reach(uint from, int x, int y)
    {
        const number = pointAt(points[from].foot, x, y);
        if (!number || points[number].isShut || points[number].isDone)
            return;
        const way = flat(points[number].foot - points[from].foot), cost = points[from].cost + way * (points[number].isNarrow ? narrow : 1);
        const chest = Vec3(0, 0, body_.stepHeight + 0.2f);
        if (cost >= points[number].cost || !climbs(points[from].foot, points[number].foot) || !map.isClear(points[from].foot + chest, points[number].foot + chest, true))
            return;
        points[number].cost = cost;
        points[number].left = points[from].left + way;
        points[number].on = from;
        open.insert(Open(cost, number));
    }

    /// Whether it goes up as a slope, or by no more than a low step.
    private bool climbs(Vec3 from, Vec3 to) const
    {
        const up = abs(to.z - from.z);
        if (up <= edge)
            return true;
        enum float ball = 0.05f;
        const middle = (from + to) * 0.5f, ground = map.below(middle + Vec3(0, 0, body_.stepHeight), ball, 2 * body_.stepHeight);
        return up <= body_.stepHeight && ground.found && abs(body_.stepHeight - ground.drop - ball) <= up / 4;
    }

    /// Whether a body has room here. What is no higher than an edge is stepped over.
    private bool isFree(Vec3 foot, float radius) const
    {
        return !map.isIn(Capsule(foot + Vec3(0, 0, edge), radius, max(body_.bodyHeight - edge + over, 2 * radius)), 0.01f);
    }

    /// The floor beside this one that can be stepped on from it, and from which one can step back. 0: there is none.
    private uint pointAt(Vec3 foot, int x, int y)
    {
        const column = columnOf(foot + Vec3(x * wide, y * wide, 0));
        if (column < 0)
            return 0;
        const step = body_.stepHeight;
        for (auto one = first[column]; one; one = points[one].above)
            if (abs(points[one].foot.z - foot.z) <= step)
                return one;
        enum float ball = 0.05f;
        const from = Vec3(end.x + (column % side - side / 2) * wide, end.y + (column / side - side / 2) * wide, foot.z + step + ball);
        const ground = map.below(from, ball, 2 * step);
        if (!ground.found || ground.drop < 0.01f)       // or it began within something, as beside a wall that is higher
            return 0;
        Point one = {foot: Vec3(from.x, from.y, from.z - ground.drop - ball), above: first[column]};
        // A little wider than a body, so that nobody has to squeeze through
        one.isShut = ground.normal.z < body_.slopeCosine || !isFree(one.foot, body_.bodyRadius + 0.12f);
        if (!one.isShut)
        {
            enum float beside = 0.8f;
            one.isNarrow = !isFree(one.foot, beside);
            foreach (way; [Vec3(beside, 0, 0), Vec3(-beside, 0, 0), Vec3(0, beside, 0), Vec3(0, -beside, 0)])
                one.isNarrow = one.isNarrow || !map.below(one.foot + way + Vec3(0, 0, step), ball, step + beside * steepest).found;
        }
        points ~= one;
        return first[column] = cast(uint) points.length - 1;
    }

    private int columnOf(Vec3 place) const
    {
        const x = cast(int) floor((place.x - end.x) / wide + 0.5f) + side / 2, y = cast(int) floor((place.y - end.y) / wide + 0.5f) + side / 2;
        return x < 0 || y < 0 || x >= side || y >= side ? -1 : y * side + x;
    }

    /// The point from which the end is known to be reached that is nearest to somebody, who may be in the air or beside a wall. 0: none.
    private uint near(Vec3 feet) const
    {
        uint best;
        float nearest = 3;
        foreach (y; -2 .. 3)
            foreach (x; -2 .. 3)
            {
                const column = columnOf(feet + Vec3(x * wide, y * wide, 0));
                for (auto one = column < 0 ? 0 : first[column]; one; one = points[one].above)
                {
                    const up = feet.z - points[one].foot.z, far = flat(points[one].foot - feet) + abs(up);
                    if (points[one].isDone && up > -body_.stepHeight && far < nearest)
                    {
                        nearest = far;
                        best = one;
                    }
                }
            }
        return best;
    }

    private uint pointNear(Vec3 place, float height, float most) const
    {
        const column = columnOf(place);
        for (auto one = column < 0 ? 0 : first[column]; one; one = points[one].above)
            if (points[one].isDone && abs(points[one].foot.z - height) <= most)
                return one;
        return 0;
    }

    /// Nothing within a yard of it, neither a wall nor a slope nor a drop. Most of the ground is so, and then nobody has to look again.
    private bool isOpen(uint one)
    {
        if (points[one].room)
            return points[one].room == 2;
        const foot = points[one].foot;
        bool open = isFree(foot, wide + 0.05f);
        foreach (y; -1 .. 2)
            foreach (x; -1 .. 2)
                open = open && pointNear(foot + Vec3(x * wide, y * wide, 0), foot.z, 0.05f);
        points[one].room = open ? 2 : 1;
        return open;
    }

    /// Whether one can walk straight from here to there: ground all the way, half a yard at a time, also a little to each side, without a drop or an edge that is
    /// too high, and room for a body. It costs far more than `isLikely`.
    private bool isStraight(Vec3 from, Vec3 to)
    {
        const isKnown = isDone;                 // before that what is around a point may not be known
        enum float ball = 0.05f, aside = 0.4f, begins = 1;
        const way = to - from, far = flat(way), step = body_.stepHeight;
        const pieces = 1 + cast(int)(far / (wide / 2));
        const across = far > 0 ? Vec3(-way.y, way.x, 0) * (aside / far) : Vec3.init;
        float height = from.z;
        foreach (i; 1 .. pieces + 1)
        {
            const here = from + way * (i / float(pieces));
            if (const one = isKnown ? pointNear(here, height, 0.2f) : 0)
                if (isOpen(one))
                {
                    height = points[one].foot.z;
                    continue;
                }
            float next = height;
            foreach (side; 0 .. 2)              // in the middle, and beside it in turn
            {
                const at = Vec3(here.x, here.y, 0) + across * (side ? i % 2 ? 1 : -1 : 0);
                const ground = map.below(Vec3(at.x, at.y, next + step + ball), ball, 2 * step);
                const there = next + step - ground.drop;
                if (!ground.found || ground.drop < 0.01f || abs(there - next) > edge + 0.1f)
                {
                    if (side && i * far / pieces < begins)      // one may stand at an edge or a wall, but not go along it
                        continue;
                    return false;
                }
                if (!side)
                    next = there;
            }
            height = next;
            if (!isFree(Vec3(here.x, here.y, height), body_.bodyRadius))
                return false;
        }
        return abs(height - to.z) <= step;
    }

    /// The same by the points beside the line alone. It is quick, and wrong by half a yard.
    private bool isLikely(uint from, Vec3 to) const
    {
        const start = points[from].foot, way = to - start;
        const pieces = 1 + cast(int)(flat(way) / wide);
        float height = start.z;
        foreach (i; 1 .. pieces + 1)
        {
            const found = pointNear(start + way * (i / float(pieces)), height, wide * steepest);
            if (!found)
                return false;
            height = points[found].foot.z;
        }
        return true;
    }

    /// Marks are places where one likes to be led to, when they lie on the way. What was said last stays until it is reached, can no longer be walked to, or something
    /// far better has been there for a while.
    NextStep next(Vec3 feet, const Vec3[] marks, double nowMs)
    {
        if (nowMs - asked < asks && nowMs >= asked)
            return follow(feet);
        asked = nowMs;
        const own = near(feet);
        if (!own)
        {
            // Not found yet, or there is no way: what was said last, or else the nearest place that one would be led to
            if (!held.there && isDone)
            {
                held = NextStep(true, true, end, flat(end - feet));
                foreach (mark; marks)
                    if (flat(mark - feet) < flat(held.foot - feet))
                        held = NextStep(true, false, mark, flat(end - mark));
            }
            return follow(feet);
        }
        const foot = Vec3(feet.x, feet.y, points[own].foot.z);
        const far = flat(held.foot - feet), isReached = held.there && !held.isEnd && far <= reached;
        const stays = held.there && !isReached && isOnWay(own, foot, held.foot, held.left);
        if (stays && held.isEnd)
        {
            since = double.nan;
            return follow(feet);
        }
        auto wish = wishOf(own, foot, marks, stays ? held.left - better : float.infinity);
        if (isReached && !wish.isEnd && far > wide && flat(wish.foot - held.foot) < apart)
            wish.there = false;                 // it would only creep on
        if (!wish.there)
            since = double.nan;
        else if (since != since)
            since = nowMs;
        if (wish.there && (!held.there || isReached || nowMs - since >= (stays ? waits : settles)))
        {
            held = wish;
            since = double.nan;
        }
        return follow(feet);
    }

    private NextStep follow(Vec3 feet) const
    {
        NextStep one = held;
        one.left += flat(held.foot - feet);
        return one;
    }

    /// Straight to it, and no way round.
    private bool isOnWay(uint own, Vec3 from, Vec3 foot, float left)
    {
        return flat(foot - points[own].foot) + left <= points[own].left + apart && isLikely(own, foot) && isStraight(from, foot);
    }

    /// The best place from which less than so many yards are left, or none.
    private NextStep wishOf(uint own, Vec3 from, const Vec3[] marks, float below)
    {
        if (isOnWay(own, from, end, 0))
            return NextStep(true, true, end, 0);
        NextStep best;
        foreach (mark; marks)
            if (const there = near(mark))
                if (points[there].left < (best.there ? best.left : below) && flat(mark - from) > reached && isOnWay(own, from, points[there].foot, points[there].left))
                    best = NextStep(true, false, mark, points[there].left);
        if (best.there || below < float.infinity)
            return best;
        // No mark: the farthest point of the shortest way
        uint[] ahead;
        for (uint one = points[own].on; one; one = points[one].on)
            if (isLikely(own, points[one].foot))
                ahead ~= one;
        size_t last = ahead.length;
        while (last > 1 && !isStraight(from, points[ahead[last - 1]].foot))
            last -= min(last - 1, max(1, ahead.length / 8));        // eight of them at most, as each costs its length
        const one = last ? ahead[last - 1] : points[own].on ? points[own].on : own;
        return NextStep(true, false, points[one].foot, points[one].left);
    }
}

version (unittest)
{
    import engine.game.mapdata : buildCollision, MapSolidDef, MapTables, SolidKind;

    import std.conv : text;

    private enum MovementDef walker = {stepHeight: 1, bodyRadius: 1 / 3f, bodyHeight: 2, slopeCosine: 0.6428f};
}

unittest // Two banks with a bed 2 yards deep between x = 0 and 8. The only way out of it to the west is a ramp at y = 18 to 22, and at y = 0 there is a bridge
{
    MapTables rows;
    rows.solids = [MapSolidDef(1, SolidKind.box, Vec3(-15, 0, -4), Vec3(30, 60, 4)), MapSolidDef(2, SolidKind.box, Vec3(4, 0, -4), Vec3(8, 60, 2)),
        MapSolidDef(3, SolidKind.box, Vec3(23, 0, -4), Vec3(30, 60, 4)), MapSolidDef(4, SolidKind.box, Vec3(4, 0, -0.5f), Vec3(8, 4, 0.5f)),
        MapSolidDef(5, SolidKind.ramp, Vec3(2, 20, -2), Vec3(4, 4, 2), 180)];
    const map = buildCollision(rows);
    const goal = Vec3(-20, 0, 0);
    auto ways = new Footways(map, goal, walker);
    assert(!ways.next(Vec3(20, 0, 0), null, 0).there);          // nothing is known yet
    while (!ways.isDone)
        ways.search();
    // Along the bridge one walks straight there
    auto step = ways.next(Vec3(20, 0, 0), null, 1000);
    assert(step.isEnd && step.foot == goal && step.left == 40, text(step));
    // From beside it one sees the other bank, but the bed lies between: first to the bridge, and never beyond what is ground
    ways = new Footways(map, goal, walker);
    while (!ways.isDone)
        ways.search();
    step = ways.next(Vec3(20, 14, 0), null, 0);
    assert(step.there && !step.isEnd && abs(step.foot.y) < 4 && abs(step.foot.z) < 0.01f && step.foot.x > 4, text(step));
    assert(step.left > 42.3f && step.left < 48, text(step));                // the straight line is sqrt(40² + 14²) = 42.4
    // In the bed it is the ramp. Under the bridge there is no way through, as 1.5 yards are too low
    ways = new Footways(map, goal, walker);
    while (!ways.isDone)
        ways.search();
    step = ways.next(Vec3(6, 10, -2), null, 0);
    assert(step.there && !step.isEnd && step.foot.y > 17 && step.foot.y < 23 && step.foot.x < 5, text(step));
}

unittest // On flat ground with a wall from y = -30 to 5 at x = 10. A mark at 10, 8 is taken where it lies on the way. The end is
         // better, and counts when it has been open for 1.2 s; what can no longer be walked to is given up after 0.4
{
    MapTables rows;
    rows.solids = [MapSolidDef(1, SolidKind.box, Vec3(0, 0, -1), Vec3(80, 60, 1)), MapSolidDef(2, SolidKind.box, Vec3(10, -12.5f, 0), Vec3(1, 35, 4))];
    const map = buildCollision(rows);
    auto ways = new Footways(map, Vec3(20, 0, 0), walker);
    while (!ways.isDone)
        ways.search();
    const marks = [Vec3(10, 8, 0), Vec3(-30, 0, 0)];
    assert(ways.next(Vec3(0, 0, 0), marks, 0).foot == marks[0]);
    assert(ways.next(Vec3(10, 11.5f, 0), marks, 200).foot == marks[0]);         // 3.5 yards from it: the end is in sight since now
    assert(ways.next(Vec3(10, 11.5f, 0), marks, 1300).foot == marks[0]);
    const last = ways.next(Vec3(10, 11.5f, 0), marks, 1450);
    assert(last.isEnd && last.foot == Vec3(20, 0, 0));
    assert(ways.next(Vec3(0, -20, 0), marks, 1650).isEnd);                      // back behind the wall: not at once
    assert(!ways.next(Vec3(0, -20, 0), marks, 2100).isEnd);
}

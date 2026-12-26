/// Where things are, from their anchors. Each edge is found alone, by WoW's rule (audit 10, section 2).
module engine.ui.layout;

import engine.core.math : Vec2, Vec4;
import engine.ui.defs : Point;

struct Anchor
{
    Point point;
    uint to;            /// number of the other box
    Point at;
    Vec2 offset;
}

/// Offsets and sizes are multiplied by scale before they are pixels.
struct Box
{
    const(char)[] name;     /// for messages
    Vec2 size;
    Anchor[2] anchors;      /// the point is same where there is none
    float scale = 1;
    bool placed;            /// place is given and not looked for
    Vec4 place;             /// left, top, right, bottom in pixels, downwards
}

/// What one picture needs to know of every widget, always in the same memory. The boxes stay from picture to picture, and whoever changes one says so.
package struct Rough
{
    Box[] boxes;
    bool[] renewed;         /// it is not as it was in the last picture
    uint[] made;            /// for the widget of this age, and one more. 0: for none yet
    bool[] shows, known;
    float[] alphas;
    uint[] order;

    void begin(size_t count) @safe
    {
        if (boxes.length == count)
        {
            renewed[] = known[] = false;
            return;
        }
        boxes = new Box[count];
        renewed = new bool[count];
        made = new uint[count];
        renewed[] = true;
        shows = new bool[count];
        known = new bool[count];
        alphas = new float[count];
        order = new uint[count];
    }
}

final class LayoutException : Exception
{
    this(string message) pure @safe
    {
        super(message);
    }
}

private enum State : ubyte { unknown, asked, known }

/// Fills in the place of every box. What it found stays in them, and it looks again only for what changed and for whatever hangs on that.
struct Layout
{
    private Box[] boxes;
    private const(bool)[] renewed;
    private bool whole = true;      /// nothing is known yet
    private float[6][] lines;
    private State[6][] states;
    private State[] looked;         /// whether it is known if a box is as it was
    private bool[] changed;

@safe:

    /// Renewed: which of them are not as they were the last time.
    void arrange(Box[] boxes, const bool[] renewed)
    in (boxes.length == renewed.length)
    {
        this.boxes = boxes;
        this.renewed = renewed;
        scope (failure)
            whole = true;           // what was found halfway is worth nothing
        if (whole || changed.length != boxes.length)
        {
            lines = new float[6][](boxes.length);
            states = new State[6][](boxes.length);
            looked = new State[boxes.length];
            changed = new bool[boxes.length];
            changed[] = true;
        }
        else
        {
            looked[] = State.unknown;
            foreach (i; 0 .. boxes.length)
                look(cast(uint) i);
        }
        foreach (i, moved; changed)
            if (moved)
                states[i] = State.unknown;
        foreach (i, moved; changed)
        {
            if (!moved || boxes[i].placed)
                continue;
            const index = cast(uint) i;
            boxes[i].place = Vec4(line(index, 0, -1), line(index, 1, -1), line(index, 0, 1), line(index, 1, 1));
        }
        whole = false;
    }

    /// Was its place looked for again the last time?
    bool moved(size_t index) const { return changed[index]; }

    private bool look(uint index)
    {
        if (looked[index] != State.unknown)
            return looked[index] == State.asked || changed[index];      // two that hang on each other are looked for again each time
        looked[index] = State.asked;
        bool moved = renewed[index];
        if (!boxes[index].placed)
            foreach (ref anchor; boxes[index].anchors)
                if (anchor.point != Point.same && look(anchor.to))
                    moved = true;
        changed[index] = moved;
        looked[index] = State.known;
        return moved;
    }

    /// The box's left or top (-1), middle (0), right or bottom (1), sideways (axis 0) or downwards (1).
    private float line(uint index, int axis, int part)
    {
        const box = &boxes[index];
        if (box.placed)
        {
            const low = axis ? box.place.y : box.place.x, high = axis ? box.place.w : box.place.z;
            return part < 0 ? low : part > 0 ? high : (low + high) / 2;
        }
        const slot = axis * 3 + part + 1;
        if (states[index][slot] == State.known)
            return lines[index][slot];
        if (states[index][slot] == State.asked)
            throw new LayoutException(("the place of " ~ box.name ~ " depends on itself").idup);
        states[index][slot] = State.asked;
        const found = search(index, axis, part);
        lines[index][slot] = found;
        states[index][slot] = State.known;
        return found;
    }

    private float search(uint index, int axis, int part)
    {
        const size = (axis ? boxes[index].size.y : boxes[index].size.x) * boxes[index].scale;
        float at;
        if (anchored(index, axis, part, at))
            return at;
        if (part != 0)
        {
            if (anchored(index, axis, -part, at))
                return at + part * size;
            if (anchored(index, axis, 0, at))
                return at + part * size / 2;
            throw new LayoutException((boxes[index].name ~ " has no anchor that says where it is").idup);
        }
        float other;
        const low = anchored(index, axis, -1, at), high = anchored(index, axis, 1, other);
        if (low && high)
            return (at + other) / 2;
        if (low)
            return at + size / 2;
        if (high)
            return other - size / 2;
        throw new LayoutException((boxes[index].name ~ " has no anchor that says where it is").idup);
    }

    private bool anchored(uint index, int axis, int part, out float at)
    {
        foreach (anchor; boxes[index].anchors)
        {
            if (anchor.point == Point.same || partOf(anchor.point, axis) != part)
                continue;
            const there = anchor.at == Point.same ? anchor.point : anchor.at;
            const offset = (axis ? -anchor.offset.y : anchor.offset.x) * boxes[index].scale;
            at = line(anchor.to, axis, partOf(there, axis)) + offset;
            return true;
        }
        return false;
    }
}

/// -1 for left or top, 0 for the middle, 1 for right or bottom.
private int partOf(Point point, int axis) pure nothrow @nogc @safe
{
    const number = point - Point.topLeft;
    return (axis ? number / 3 : number % 3) - 1;
}

version (unittest)
{
    private Box[] one(Vec2 size, Anchor first, Anchor second = Anchor.init, float scale = 1) @safe
    {
        Box screen = {name: "screen", placed: true, place: Vec4(0, 0, 1000, 800)};
        Box box = {name: "box", size: size, anchors: [first, second], scale: scale};
        auto boxes = [screen, box];
        Layout().arrange(boxes, new bool[2]);
        return boxes;
    }
}

@safe unittest // each of the nine points; up is up
{
    const size = Vec2(100, 40);
    Vec4 at(Point point) @safe
    {
        return one(size, Anchor(point, 0, Point.same, Vec2(10, 20)))[1].place;
    }
    assert(at(Point.topLeft) == Vec4(10, -20, 110, 20));
    assert(at(Point.top) == Vec4(460, -20, 560, 20));
    assert(at(Point.topRight) == Vec4(910, -20, 1010, 20));
    assert(at(Point.left) == Vec4(10, 360, 110, 400));
    assert(at(Point.center) == Vec4(460, 360, 560, 400));
    assert(at(Point.right) == Vec4(910, 360, 1010, 400));
    assert(at(Point.bottomLeft) == Vec4(10, 740, 110, 780));
    assert(at(Point.bottom) == Vec4(460, 740, 560, 780));
    assert(at(Point.bottomRight) == Vec4(910, 740, 1010, 780));
}

@safe unittest // two anchors stretch, and then the size does not count. The scale counts for size and offset
{
    const stretched = one(Vec2(5, 30), Anchor(Point.topLeft, 0, Point.same, Vec2(10, -10)), Anchor(Point.right, 0, Point.same, Vec2(-10, 0)));
    assert(stretched[1].place == Vec4(10, 10, 990, 40));    // the top and the middle are given; the height is what is given
    const scaled = one(Vec2(100, 40), Anchor(Point.bottomRight, 0, Point.center, Vec2(10, 0)), Anchor.init, 2);
    assert(scaled[1].place == Vec4(320, 320, 520, 400));
}

@safe unittest // beside another box, whatever the order; and going round in circles is an error that says where
{
    import std.algorithm : canFind;
    import std.exception : collectExceptionMsg;

    Box screen = {name: "screen", placed: true, place: Vec4(0, 0, 1000, 800)};
    Box second = {name: "second", size: Vec2(36, 36), anchors: [Anchor(Point.left, 2, Point.right, Vec2(6, 0)), Anchor.init]};
    Box first = {name: "first", size: Vec2(36, 36), anchors: [Anchor(Point.bottomLeft, 0, Point.same, Vec2(8, 4)), Anchor.init]};
    auto boxes = [screen, second, first];
    Layout().arrange(boxes, new bool[boxes.length]);
    assert(boxes[1].place == Vec4(50, 760, 86, 796));
    boxes[2].anchors[0] = Anchor(Point.left, 1, Point.right);
    assert(collectExceptionMsg(Layout().arrange(boxes, new bool[boxes.length])).canFind("depends on itself"));
    boxes[2].anchors[0] = Anchor.init;
    assert(collectExceptionMsg(Layout().arrange(boxes, new bool[boxes.length])) == "first has no anchor that says where it is");
}

@safe unittest // The first moves by 10 and the second goes with it, while what hangs on neither stays. Without a change everything is where it was, also for the one beside it
{
    Box screen = {name: "screen", placed: true, place: Vec4(0, 0, 1000, 800)};
    Box second = {name: "second", size: Vec2(36, 36), anchors: [Anchor(Point.left, 2, Point.right, Vec2(6, 0)), Anchor.init]};
    Box first = {name: "first", size: Vec2(36, 36), anchors: [Anchor(Point.bottomLeft, 0, Point.same, Vec2(8, 4)), Anchor.init]};
    Box apart = {name: "apart", size: Vec2(10, 10), anchors: [Anchor(Point.topLeft, 0, Point.same), Anchor.init]};
    auto boxes = [screen, second, first, apart];
    Layout layout;
    bool whole = true;
    Vec4[] places(float right)
    {
        const other = boxes[2].anchors[0].offset.x != right;
        boxes[2].anchors[0].offset.x = right;
        layout.arrange(boxes, [false, false, other, false]);
        assert(!layout.moved(3) || whole);
        whole = false;
        Vec4[] all;
        foreach (ref box; boxes[1 .. $])
            all ~= box.place;
        return all;
    }
    const before = [Vec4(50, 760, 86, 796), Vec4(8, 760, 44, 796), Vec4(0, 0, 10, 10)];
    assert(places(8) == before && places(8) == before);
    assert(places(18) == [Vec4(60, 760, 96, 796), Vec4(18, 760, 54, 796), Vec4(0, 0, 10, 10)]);
    assert(places(8) == before);
}

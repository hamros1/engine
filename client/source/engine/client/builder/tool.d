/// What the player does to their world with the mouse: choosing, placing, moving, turning, resizing and copying. It knows no window and no key.
module engine.client.builder.tool;

import engine.client.builder.fitting;
import engine.client.builder.handles;
import engine.client.builder.held : Held;
import engine.client.builder.picking;
import engine.client.builder.site : Site, SiteNews;
import engine.core.math;
import engine.core.placing : NumberedPiece, Piece, Placing, placingOf, positionOf, rotationOf;
import engine.game.collision : CollisionMap;
import engine.game.worldrows : WorldRulesDef;
import engine.protocol.worlds : largestGroup;
import std.algorithm : canFind, countUntil, filter, map, max, min;
import std.array : array;
import std.math : abs, isNaN, PI, sqrt;

/// The seven numbers that one can type.
enum Number : ubyte { x, y, z, turnZ, turnY, turnX, size }

final class Tool
{
    Site site;
    Helps helps;
    Mode mode;
    ubyte colour;                   /// of what is placed next
    bool solid = true;
    private const Room room;
    private const WorldRulesDef rule;
    private const(CollisionMap) ground;
    private uint[] chosen_;
    private Piece[] hand_;          /// hangs on the pointer, the middle of its floor at 0
    private bool own;               /// it is one new thing, so that colour and solidity still go for it
    private Vec3 handAt = Vec3(0, 0, 0);
    private bool handShows;

    private enum Drag : ubyte { none, grip, body_, frame }
    private Drag drag;
    private Grip grip;              /// under the pointer, or held
    private uint over_;             /// the piece under the pointer
    private Vec2 pressed, pointer;
    private bool far;               /// the pointer has gone far enough for a drag
    private Held held;
    private Vec3 middle;            /// round which they were
    private float start;            /// along the arrow, or about the ring

    this(Site site, const Room room, const WorldRulesDef rule, const CollisionMap ground)
    {
        this.site = site;
        this.room = room;
        this.rule = rule;
        this.ground = ground;
    }

    // ---- what is to be seen

    const(uint)[] chosen() const { return chosen_; }
    uint over() const { return drag || hand_.length ? 0 : over_; }
    Grip gripped() const { return grip; }
    bool holds() const { return hand_.length > 0; }
    bool drags() const { return drag != Drag.none && far; }

    /// Everything that stands there, with what is being dragged where it is now.
    const(NumberedPiece)[] pieces() const
    {
        return held.over(site.pieces);
    }

    /// What hangs on the pointer, where it would stand.
    Piece[] ghosts() const { return handShows ? moved(hand_, handAt) : null; }

    /// The frame that one pulls open over many pieces.
    bool frame(out Vec2 from, out Vec2 to) const
    {
        from = pressed;
        to = pointer;
        return drag == Drag.frame && far;
    }

    const(NumberedPiece)[] chosenPieces() const
    {
        if (held.now.length)
            return held.now;
        return site.pieces.filter!(one => chosen_.canFind(one.number)).array;
    }

    /// Of all that is chosen.
    Handles handles() const
    {
        return Handles(boxOf(chosenPieces).middle, mode);
    }

    /// Of what is in the hand or chosen. Of several, that of the next new thing.
    ubyte colourNow() const
    {
        const group = hand_.length ? null : chosenPieces;
        return group.length == 1 ? group[0].piece.colour : colour;
    }

    bool isSolid() const
    {
        const group = hand_.length ? null : chosenPieces;
        return group.length == 1 ? group[0].piece.solid : solid;
    }

    float number(Number which) const
    {
        const group = chosenPieces;
        if (!group.length)
            return 0;
        if (group.length > 1)
        {
            const box = boxOf(group);
            return which == Number.x ? box.middle.x : which == Number.y ? box.middle.y : which == Number.z ? box.low.z : which == Number.size ? 100 : 0;
        }
        const placing = group[0].piece.placing;
        const at = positionOf(placing), turn = anglesOf(rotationOf(placing));
        final switch (which)
        {
        case Number.x: return at.x;
        case Number.y: return at.y;
        case Number.z: return at.z;
        case Number.turnZ: return turn.z;
        case Number.turnY: return turn.y;
        case Number.turnX: return turn.x;
        case Number.size: return placing.size;
        }
    }

    // ---- the pointer

    void point(const View view, Vec2 at)
    {
        pointer = at;
        const ray = view.through(at);
        if (hand_.length)
            return carry(ray);
        if (!drag)
        {
            grip = chosen_.length && site.mayBuild ? handles.find(view, at) : Grip.none;
            over_ = grip ? 0 : under(ray, null).number;
            return;
        }
        far = far || abs(at.x - pressed.x) + abs(at.y - pressed.y) > 6;
        if (!far || drag == Drag.frame)
            return;
        if (drag == Drag.grip)
            pull(view, ray);
        else
            slide(view);
    }

    private void carry(const Ray ray)
    {
        const hit = under(ray, null);
        const box = room.boxOf(hand_);
        handAt = standing(box, ray, hit, null);
        handShows = true;
    }

    /// More: it is added to what is chosen, or taken out of it.
    /// With something in the hand: it is put down there, and with more another one stays in the hand.
    void press(const View view, Vec2 at, bool more)
    {
        point(view, at);
        pressed = at;
        far = false;
        if (hand_.length)
            return put(more);
        if (grip)
        {
            hold();
            const ray = view.through(at);
            start = mode == Mode.turn ? angleAbout(middle, grip - Grip.x, ray) : along(middle, axisOf(grip - Grip.x), ray);
            drag = Drag.grip;
            return;
        }
        if (!over_)
        {
            if (!more)
                chosen_ = null;
            drag = Drag.frame;
            return;
        }
        if (more && chosen_.canFind(over_))
            chosen_ = chosen_.filter!(n => n != over_).array;
        else if (more)
            choose(chosen_ ~ over_);
        else if (!chosen_.canFind(over_))
            chosen_ = [over_];
        if (more || !site.mayBuild)
            return;
        hold();
        drag = Drag.body_;
    }

    void release(const View view, Vec2 at)
    {
        if (!drag)
            return;
        point(view, at);
        if (drag == Drag.frame && far)
            surround(view);
        else if (far && held.now != held.before)
            site.change(held.now);
        letGo();
    }

    /// Whatever was held goes back to where it was.
    void letGo()
    {
        drag = Drag.none;
        far = false;
        held = Held.init;
        grip = Grip.none;
    }

    /// True when there was something in the hand, or chosen.
    bool drop()
    {
        const had = drag || hand_.length || chosen_.length;
        if (drag)
            letGo();
        else if (hand_.length)
            hand_ = null;
        else
            chosen_ = null;
        return had;
    }

    private void hold()
    {
        const group = chosenPieces.dup;
        held = Held(group.dup, group.dup);
        middle = boxOf(group).middle;
    }

    private void pull(const View view, const Ray ray)
    {
        if (grip == Grip.size)
        {
            Vec2 centre;
            if (!view.see(middle, centre))
                return;
            const first = max(8, away(pressed - centre)), share = away(pointer - centre) / first;
            return resize(helps.grid ? max(0.1f, rounded(share, 0.1f)) : max(0.01f, share));
        }
        const axis = grip - Grip.x;
        if (mode == Mode.turn)
        {
            float angle = angleAbout(middle, axis, ray) - start;
            if (isNaN(angle))
                return;
            if (helps.grid)
                angle = rounded(angle, turnStep);
            return apply(Quat.around(axisOf(axis), angle), 1, Vec3(0, 0, 0));
        }
        const way = along(middle, axisOf(axis), ray) - start;
        if (isNaN(way) || abs(way) > 200)
            return;
        Box box = boxOf(held.before);
        const step = axisOf(axis) * way;
        box = Box(box.low + step, box.high + step);
        apply(Quat.init, 1, step + snapped(box, neighbours(chosen_), helps, 1 << axis));
    }

    /// Over whatever lies under the pointer, held where it was taken.
    private void slide(const View view)
    {
        const box = boxOf(held.before);
        const foot = Vec3(box.middle.x, box.middle.y, box.low.z);
        Vec2 seen;
        if (!view.see(foot, seen))
            return;
        const ray = view.through(seen + pointer - pressed);
        apply(Quat.init, 1, standing(box, ray, under(ray, chosen_), chosen_));
    }

    private void apply(Quat turn, float larger, Vec3 way)
    {
        foreach (i, ref one; held.before)
            held.now[i].piece = turned(one.piece, middle, turn, larger, way);
    }

    private void resize(float share)
    {
        const foot = middle;
        middle = Vec3(middle.x, middle.y, boxOf(held.before).low.z);         // it grows up from its floor
        apply(Quat.init, allowed(held.before.map!(one => one.piece).array, share, rule.smallest, rule.largest), Vec3(0, 0, 0));
        middle = foot;
    }

    /// How far a group goes to stand on what the ray has met, beside it or under it.
    private Vec3 standing(const Box box, const Ray ray, const Hit hit, const uint[] without) const
    {
        const at = hit ? ray.at(hit.far) : ray.at(emptiness(ray));
        const n = hit ? hit.normal : Vec3(0, 0, 1), half = box.size * 0.5f;
        Vec3 way = at - Vec3(box.middle.x, box.middle.y, box.low.z);
        uint axes = 7;
        if (n.z < -0.7f)
        {
            way.z -= box.size.z;
            axes = 3;
        }
        else if (n.z < 0.7f)
        {
            way = way + Vec3(n.x * half.x, n.y * half.y, 0);
            axes = abs(n.x) > 0.99f ? 6 : abs(n.y) > 0.99f ? 5 : 7;
            const besides = site.pieces.countUntil!(one => hit.number && one.number == hit.number);
            const other = besides < 0 ? Box() : room.boxOf(site.pieces[besides].piece);
            if (helps.edges && at.z < other.middle.z)       // low on its side: both stand on the same floor
            {
                way.z = other.low.z - box.low.z;
                axes &= 3;
            }
        }
        else if (hit && n.z > 0.99f)
            axes = 3;
        return way + snapped(Box(box.low + way, box.high + way), neighbours(without), helps, axes);
    }

    /// Yards to the first thing or ground on that way.
    float firstOn(const Ray ray) const { return under(ray, null).far; }

    private Hit under(const Ray ray, const uint[] without) const
    {
        Hit hit;
        look(ground, ray, hit);
        foreach (ref one; site.pieces)
            if (!without.canFind(one.number))
                room.look(ray, one, hit);
        return hit;
    }

    private Box[] neighbours(const uint[] without) const
    {
        if (!helps.edges)
            return null;
        return site.pieces.filter!(one => !without.canFind(one.number)).map!(one => room.boxOf(one.piece)).array;
    }

    private void surround(const View view)
    {
        const left = min(pressed.x, pointer.x), right = max(pressed.x, pointer.x), top = min(pressed.y, pointer.y), bottom = max(pressed.y, pointer.y);
        uint[] found = chosen_.dup;
        foreach (ref one; site.pieces)
        {
            Vec2 place;
            if (!found.canFind(one.number) && view.see(room.boxOf(one.piece).middle, place) && place.x >= left && place.x <= right && place.y >= top && place.y <= bottom)
                found ~= one.number;
        }
        choose(found);
    }

    // ---- what buttons and keys do

    /// So many can be changed as one.
    void choose(uint[] numbers)
    {
        chosen_ = numbers[0 .. min($, largestGroup)];
    }

    /// One new thing hangs on the pointer.
    void take(uint thing)
    {
        letGo();
        chosen_ = null;
        hand_ = [Piece(thing, Placing.init, colour, solid)];
        own = true;
        handShows = false;
    }

    void take(const Piece[] group)
    {
        if (!group.length)
            return;
        letGo();
        chosen_ = null;
        const box = room.boxOf(group);
        hand_ = moved(group, Vec3(-box.middle.x, -box.middle.y, -box.low.z));
        own = false;
        handShows = false;
    }

    void copy()
    {
        take(chosenPieces.map!(one => one.piece).array);
    }

    /// What now stands there is chosen, so that one can go on with it.
    private void put(bool another)
    {
        if (!site.mayBuild || !handShows)
            return;
        auto numbers = site.place(ghosts);
        if (another || !numbers.length)
            return;
        hand_ = null;
        choose(numbers);
    }

    void remove()
    {
        if (chosen_.length)
            site.remove(chosen_);
        letGo();
        chosen_ = null;
    }

    /// About its middle, looked at from above.
    void turn(float angle)
    {
        const about = Quat.around(Vec3(0, 0, 1), angle);
        if (hand_.length)
        {
            foreach (ref piece; hand_)
                piece = turned(piece, Vec3(0, 0, 0), about, 1);
            return;
        }
        edit((piece, centre) => turned(piece, centre, about, 1));
    }

    void paint(ubyte colour)
    {
        this.colour = colour;
        if (hand_.length && own)
            hand_[0].colour = colour;
        else
            edit((piece, centre) { piece.colour = colour; return piece; });
    }

    void harden(bool solid)
    {
        this.solid = solid;
        if (hand_.length && own)
            hand_[0].solid = solid;
        else
            edit((piece, centre) { piece.solid = solid; return piece; });
    }

    /// One number as it is typed. Of several pieces the place is that of all together, and turning and size go from how they are.
    void type(Number which, float value)
    {
        if (isNaN(value) || !chosen_.length)
            return;
        const now = number(which), alone = chosen_.length == 1;
        const box = boxOf(chosenPieces);
        const foot = Vec3(box.middle.x, box.middle.y, box.low.z);
        final switch (which)
        {
        case Number.x: return edit((piece, centre) => turned(piece, centre, Quat.init, 1, Vec3(value - now, 0, 0)));
        case Number.y: return edit((piece, centre) => turned(piece, centre, Quat.init, 1, Vec3(0, value - now, 0)));
        case Number.z: return edit((piece, centre) => turned(piece, centre, Quat.init, 1, Vec3(0, 0, value - now)));
        case Number.turnZ, Number.turnY, Number.turnX:
            Vec3 angles = alone ? Vec3(number(Number.turnX), number(Number.turnY), number(Number.turnZ)) : Vec3(0, 0, 0);
            (which == Number.turnZ ? angles.z : which == Number.turnY ? angles.y : angles.x) = value;
            const to = turnOf(angles);
            return edit((piece, centre) => turned(piece, alone ? positionOf(piece.placing) : centre, alone ? to * rotationOf(piece.placing).inverse : to, 1));
        case Number.size:
            const share = allowed(chosenPieces.map!(one => one.piece).array, value / now, rule.smallest, rule.largest);
            return edit((piece, centre) => turned(piece, alone ? positionOf(piece.placing) : foot, Quat.init, share));
        }
    }

    private void edit(scope Piece delegate(Piece piece, Vec3 centre) how)
    {
        if (!chosen_.length || drag || !site.mayBuild)
            return;
        auto group = chosenPieces.dup;
        const was = group.dup;
        const centre = boxOf(group).middle;
        foreach (ref one; group)
            one.piece = how(one.piece, centre);
        if (group != was)
            site.change(group);
    }

    /// After the world has changed: numbers that are others now, and pieces that are gone. What one is dragging stays in the hand; only its colour, and whether
    /// it is solid, are as somebody else has made them meanwhile.
    void follow(const SiteNews news)
    {
        foreach (both; news.renumbered)
            foreach (ref number; chosen_)
                if (number == both[0])
                    number = both[1];
        held.follow(news, site.pieces);
        if (news.changes.length || news.refused.length)
            chosen_ = chosen_.filter!(n => site.pieces.canFind!(one => one.number == n)).array;
        if (drag && drag != Drag.frame && !held.before.length)
            letGo();
    }

    Vec3[8] cornersOf(const Piece piece) const { return room.cornersOf(piece); }

    Box boxOf(const Piece[] group) const { return room.boxOf(group); }
    Box boxOf(const NumberedPiece[] group) const { return room.boxOf(group.map!(one => one.piece).array); }
}

private float away(Vec2 v) { return sqrt(v.x * v.x + v.y * v.y); }

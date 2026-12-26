/// Building with ink: what a stroke of the hand means while one draws a line or paints things away. Until the hand lets go, everything of it is only here.
module engine.client.builder.drawing;

import engine.client.builder.eraser : Eraser;
import engine.client.builder.fitting : emptiness;
import engine.client.builder.footing : Footing;
import engine.client.builder.handles : View;
import engine.client.builder.line : Ends, flat, Laid, lay, Row, RowRules;
import engine.client.builder.picking : Hit, Ray, Room;
import engine.client.builder.rows : BuildRows, WorldStrokeDef, WorldThingLookDef;
import engine.client.builder.site : SiteNews;
import engine.client.builder.stroke : drawInk, drawRing, Stroke;
import engine.client.builder.tool : Tool;
import engine.core.math : Vec2, Vec3, Vec4;
import engine.core.placing : Piece, positionOf;
import engine.game.collision : CollisionMap;
import engine.game.worldrows : ThingGroup;
import engine.protocol.worlds : largestGroup;
import engine.scene.effects : Triangles;
import std.algorithm : any, canFind, clamp, max;
import std.math : abs;

/// Place: one thing at a time, as the tool does it without this.
enum Draws : ubyte { place, line, erase }

final class Drawing
{
    Draws draws;
    private Tool tool;
    private const BuildRows rows;
    private const WorldStrokeDef rule;
    private const Room room;
    private const(CollisionMap) ground;
    private uint thing;                     /// that one draws with, or 0
    private float[uint] every;              /// yards between two, by thing, where the hand has chosen others than the rows
    private float brush = 0;                /// yards across

    private bool held;                      /// the button is down
    private Stroke stroke;
    private Stroke kept;                    /// what was refused, or waits for an answer
    private bool waits;                     /// it was refused: a click tries it again
    private uint[] sent;                    /// that rose from it
    private Footing footing;
    private float[Vec3] floors;             /// what it has answered: nearly all places of a stroke are those of the last picture
    private Vec3[] inked;                   /// the stroke where the floor is
    private Vec3[] dries;                   /// ink of a stroke that has just risen
    private float dry = 0;                  /// seconds that are left of it
    private Laid laid;
    private Eraser eraser;
    private Vec2 pressed, last;             /// where the hand began to paint, and where it was in the last picture
    private bool moved;
    private Vec3 at = Vec3(0, 0, 0);        /// where the hand is over the floor

    this(Tool tool, const BuildRows rows, const Room room, const CollisionMap ground)
    {
        this.tool = tool;
        this.rows = rows;
        this.room = room;
        this.ground = ground;
        rule = rows.strokes[0];
        brush = rule.brush;
    }

    // ---- what is to be seen

    /// Something of it is not yet in the world, so the wheel belongs to it.
    bool holds() const { return held || waits; }
    bool hasThing() const { return thing > 0; }

    /// Pale, where they would stand.
    const(Piece)[] pale() const { return laid.pieces; }

    /// It is about to go.
    bool goes(uint number) const { return held && draws == Draws.erase && eraser.goes.canFind(number); }
    bool erases() const { return held && draws == Draws.erase; }

    /// What the note at the pointer says: the name of its words, and how many of what.
    string note(out size_t things, out size_t joints) const
    {
        if (erases)
        {
            things = eraser.goes.length;
            return things == largestGroup ? "stroke" : things == 1 ? "one" : "many";
        }
        if (!holds)
            return null;
        things = laid.things;
        joints = laid.joints;
        if (laid.ends == Ends.stroke || laid.ends == Ends.full)
            return laid.ends == Ends.stroke ? "stroke" : "full";
        return !things ? null : joints ? things == 1 ? "wall" : "walls" : things == 1 ? "one" : "many";
    }

    /// The ink on the floor, and the brush.
    void draw(ref Triangles to, Vec4 ring) const
    {
        drawInk(to, inked, 1);
        if (dry > 0)
            drawInk(to, dries, dry / seconds(rule.allMs));
        if (erases)
            drawRing(to, Vec3(at.x, at.y, eraser.storey), brush / 2, ring);
    }

    // ---- what one does

    void choose(Draws draws)
    {
        stop();
        while (tool.holds)
            tool.drop();
        this.draws = draws;
    }

    /// The thing that one picks in the window. False: it goes into the hand.
    bool picks(uint thing)
    {
        this.thing = thing;
        relay();
        return draws == Draws.line;
    }

    /// Whether the stroke began.
    bool press(const View view, Vec2 pointer)
    {
        if (draws == Draws.place || !tool.site.mayBuild || held)
            return false;
        const ray = view.through(pointer);
        Hit hit = tool.meets(ray);
        if (draws == Draws.erase)
        {
            tool.choose(null);
            if (!hit.number)
                return true;
            foreach (ref one; tool.site.pieces)
                if (one.number == hit.number)
                {
                    const group = groupOf(one.piece.thing);
                    footing = new Footing(room, ground, null);      // a storey follows a hill, and climbs on no table
                    at = ray.at(hit.far);
                    eraser.begin(group, hit.number, positionOf(one.piece.placing).z);
                    pressed = last = pointer;
                    moved = false;
                    held = true;
                }
            return true;
        }
        if (!thing)
            return true;
        tool.choose(null);
        standOn();
        at = hit ? ray.at(hit.far) : ray.at(emptiness(ray));
        at.z = footed(at, hit && hit.normal.z < 0.7f ? 40 : rule.step);
        if (waits)
            kept = stroke;
        stroke.begin(at, tool.helps.grid);
        held = true;
        relay();
        return true;
    }

    private float under(Vec3 at)
    {
        if (const known = at in floors)
            return *known;
        return floors[at] = footing.under(at, rule.step, rule.step);
    }

    private void standOn()
    {
        footing = new Footing(room, ground, tool.site.pieces);
        floors = null;
    }

    private float footed(Vec3 at, float below) const
    {
        const floor = footing.under(at, rule.step, below);
        return floor == floor ? floor : at.z;
    }

    /// Once for each picture. The place under the pointer, or on the height of the last one where something stands in between.
    void point(const View view, Vec2 pointer)
    {
        enum float farthest = 120;              // yards. Ours
        if (!held)
            return;
        if (draws == Draws.erase)
            return paint(view, pointer);
        const ray = view.through(pointer);
        const hit = tool.meets(ray);
        Vec3 there;
        if (hit && hit.normal.z > 0.7f && abs(ray.at(hit.far).z - at.z) <= rule.step)
            there = ray.at(hit.far);
        else
        {
            const far = ray.way.z < -0.01f ? (at.z - ray.from.z) / ray.way.z : float.infinity;
            if (!(far > 0 && far < farthest))
                return;
            there = ray.at(far);
            there.z = footed(there, rule.step);
        }
        at = there;
        if (stroke.go(at))
            relay();
    }

    /// A click takes the one thing under it. Only when the hand moves does it take what it passes over, and it leaves out nothing when it is quick.
    private void paint(const View view, Vec2 pointer)
    {
        enum float still = 6, apart = 24, farthest = 120;       // pixels, as for a drag, pixels between two looks, and yards. Ours
        enum most = 40;                                         // looks in one picture
        moved = moved || abs(pointer.x - pressed.x) + abs(pointer.y - pressed.y) > still;
        if (!moved)
            return;
        auto asks = Eraser.Asks(tool.site.pieces, room, &groupOf, (const Ray ray) => tool.meets(ray), largestGroup);
        const way = pointer - last, steps = clamp(cast(int)((abs(way.x) + abs(way.y)) / apart) + 1, 1, most);
        foreach (step; way == Vec2(0, 0) ? steps + 1 : 1 .. steps + 1)
        {
            const ray = view.through(last + way * (step / float(steps)));
            const hit = tool.meets(ray);
            if (!(hit.far < farthest))
                continue;
            at = ray.at(hit.far);
            const floor = footing.under(Vec3(at.x, at.y, eraser.storey), rule.step, rule.step);
            if (floor == floor)
                eraser.storey = floor;                          // up a hill
            eraser.go(ray, at, hit.number, brush, asks);
        }
        last = pointer;
    }

    /// The hand lets go: what is pale rises, or what is painted goes.
    void release()
    {
        if (!held)
            return;
        held = false;
        if (draws == Draws.erase)
        {
            if (eraser.goes.length)
                tool.site.remove(eraser.goes);
            eraser = Eraser.init;
            return;
        }
        const path = stroke.path;
        float far = 0;
        foreach (one; path)
            far = max(far, flat(one - path[0]));
        if (waits && far < 0.5f)                // a click: once more what was refused
        {
            stroke = kept;
            relay();
        }
        waits = false;
        if (laid.pieces.length)
        {
            dries = inked;
            dry = seconds(rule.allMs);
            sent = tool.site.place(laid.pieces);
            tool.choose(sent);
            kept = stroke;
            if (!sent.length)
                return refused();
        }
        stroke = Stroke.init;
        relay();
    }

    /// Its ink stays, and the wheel makes it wider.
    private void refused()
    {
        waits = true;
        dry = 0;
        sent = null;
        stroke = kept;
        standOn();
        relay();
    }

    /// Nothing of it is left. True when there was something.
    bool stop()
    {
        const had = holds;
        held = waits = false;
        sent = null;
        stroke = Stroke.init;
        eraser = Eraser.init;
        relay();
        return had;
    }

    /// Escape: first the stroke, then the way of drawing.
    bool drop()
    {
        if (stop())
            return true;
        const had = draws != Draws.place;
        draws = Draws.place;
        return had;
    }

    /// The wheel. One step: more room between two, or with control a wider brush, which is all that painting away knows.
    void turn(float steps, bool control)
    {
        if (control || draws == Draws.erase)
            brush = clamp(brush + steps, rule.narrowest, rule.widest);
        else if (thing)
        {
            const row = rowOf();
            const least = row.joins ? row.length : max(0.25f, row.length / 2);
            every[thing] = clamp(row.every - steps * rule.wheel, least, rule.farthest);
            relay();
        }
    }

    void follow(const SiteNews news)
    {
        foreach (both; news.renumbered)
            foreach (ref number; sent)
                if (number == both[0])
                    number = both[1];
        if (sent.length && news.refused.length && !tool.site.pieces.any!(one => sent.canFind(one.number)))
        {
            if (!held)
                refused();
            sent = null;
        }
        else if (news.renumbered.length || news.changes.any!(change => change.pieces.any!(one => sent.canFind(one.number))))
            sent = null;                        // it stands
        if (news.changes.length && holds && draws == Draws.line)
        {
            standOn();
            relay();
        }
    }

    void advance(float seconds) { dry = max(0, dry - seconds); }

    private void relay()
    {
        laid = Laid.init;
        inked = null;
        if (!stroke || !thing)
            return;
        const path = stroke.path;
        const most = rows.rules[0].pieces, there = tool.site.pieces.length;
        laid = lay(path, rowOf(), RowRules(rule.closes, rule.ringShare / 100f, rule.leastRing, rule.step), largestGroup, most > there ? most - there : 0,
&under);
        inked = onFloor(path);
    }

    /// A place for every yard at least, so that the ink goes up and down with the floor.
    private Vec3[] onFloor(const Vec3[] path)
    {
        Vec3[] all;
        foreach (i, one; path)
        {
            const from = i ? path[i - 1] : one;
            const steps = 1 + cast(int) flat(one - from);
            foreach (step; i ? 1 : steps .. steps + 1)
            {
                auto here = from + (one - from) * (step / float(steps));
                if (all.length)
                    here.z = all[$ - 1].z;
                const floor = under(here);
                here.z = floor == floor ? floor : here.z;
                all ~= here;
            }
        }
        return all;
    }

    private Row rowOf() const
    {
        const own = lookOf(thing);
        Row row = {Piece(thing, colour: tool.colour, solid: tool.solid), room.sizeOf(thing).x, own.every};
        row.joins = own.every <= row.length * 1.001f;
        if (const chosen = thing in every)
            row.every = *chosen;
        if (own.joint && row.isChain)
        {
            const joint = lookOf(own.joint.value);
            row.joint = Piece(own.joint.value, colour: cast(ubyte)(joint.colour - 1), solid: tool.solid);
            row.jointScale = room.sizeOf(thing).z * (1 + rule.jointOver / 100f) / room.sizeOf(own.joint.value).z;
        }
        return row;
    }

    private ref const(WorldThingLookDef) lookOf(uint thing) const
    {
        foreach (ref one; rows.thingLooks)
            if (one.thing.value == thing)
                return one;
        assert(0);
    }

    private ThingGroup groupOf(uint thing) const
    {
        foreach (ref one; rows.things)
            if (one.id.value == thing)
                return one.group;
        assert(0);
    }

    private static float seconds(uint ms) { return ms / 1000f; }
}

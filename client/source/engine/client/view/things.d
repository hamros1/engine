/// What stands about and can be used: its picture, and where its name belongs. A thing is one of thing_pieces, as those of the places are.
module engine.client.view.things;

import engine.core.math : dot, length, Mat4, Quat, Vec3, Vec4;
import engine.scene.frame : AssetId, Instance;
import std.algorithm : canFind;
import std.math : sin;

struct Thing
{
    uint object;            /// its number in `objects`
    string name;
    string shape;           /// how it looks now, or nothing
    Vec3 position;
    float facing = 0;
    string[] papers;        /// what hangs on it, likewise shapes
    bool isUsed;
    bool isWanted;          /// an open goal asks for it
    string[] leads;         /// what floats over it to show the way, seen from far, also where nothing else is seen
}

/// Everything here, as the server last told it. On the screens each has a number as units have, from first on.
struct Things
{
    enum uint first = 1_000_000;
    private enum float high = 2.3f, wide = 0.9f;        /// yards: over the name, and around the middle for the pointer. Ours

    Thing[] all;
    const(Vec4)[][string] lamps;        /// by the shape: where each of its lamps is on it, and how far it lights
    private const(Vec4)[] given, others;

@safe:

    static bool has(uint unit) pure nothrow @nogc
    {
        return unit >= first;
    }

    static uint numberOf(uint object) pure nothrow @nogc
    {
        return first + object;
    }

    const(Thing)* find(uint object) const
    {
        foreach (i, ref one; all)
            if (one.object == object)
                return &all[i];
        return null;
    }

    /// Where the name of this one belongs, or what is said there.
    Vec3 over(uint unit) const
    {
        const one = find(unit - first);
        return one ? one.position + Vec3(0, 0, high) : Vec3.init;
    }

    /// Clock is in seconds, for what floats.
    Instance[] draw(float clock = 0) const
    {
        enum float turns = 0.10f, sways = 0.8f, swings = 0.9f;     // a second, yards up and down, a second. Ours
        Instance[] seen;
        foreach (ref one; all)
        {
            foreach (shape; one.shape.length ? one.shape ~ one.papers : null)
            {
                Instance made = {model: AssetId.of("thing " ~ shape), place: placeOf(one)};
                seen ~= made;
            }
            foreach (shape; one.leads)
            {
                const at = one.position + Vec3(0, 0, sways * sin(clock * swings));
                Instance made = {model: AssetId.of("thing " ~ shape), place: Mat4.transform(at, Quat.around(Vec3(0, 0, 1), clock * turns), Vec3(1, 1, 1))};
                seen ~= made;
            }
        }
        return seen;
    }

    /// The lamps of the place and of what stands here now. The place gives its own again only when it changes.
    const(Vec4)[] light(const(Vec4)[] place)
    {
        if (place !is given)
            others = place;
        given = others.dup;
        foreach (ref one; all)
            foreach (lamp; lamps.get(one.shape, null))
            {
                const at = placeOf(one).transformPoint(Vec3(lamp.x, lamp.y, lamp.z));
                given ~= Vec4(at.x, at.y, at.z, lamp.w);
            }
        return given;
    }

    private static Mat4 placeOf(const ref Thing one)
    {
        return Mat4.transform(one.position, Quat.around(Vec3(0, 0, 1), one.facing), Vec3(1, 1, 1));
    }

    /// Which one stands under the pointer, or 0: the nearest whose middle the ray passes close enough. Way has length 1.
    uint pick(Vec3 from, Vec3 way, scope bool delegate(Vec3 from, Vec3 to) @safe isClear) const
    {
        uint best;
        float nearest = float.infinity;
        foreach (ref one; all)
            foreach (height; [0.4f, 1.0f, 1.6f, 2.2f])
            {
                const middle = one.position + Vec3(0, 0, height), far = dot(middle - from, way);
                if (one.shape.length && far > 0 && far < nearest && length(from + way * far - middle) <= wide && isClear(from, from + way * max(0, far - wide)))
                {
                    nearest = far;
                    best = one.object;
                }
            }
        return best;
    }

    private static float max(float a, float b) pure nothrow @nogc { return a > b ? a : b; }
}

@safe unittest // two in a row along x: the nearer one, unless it is used and gone. Two yards beside them is nothing, and a wall in between hides them
{
    Things things = {all: [Thing(3, "Far", "box", Vec3(12, 0, 0)), Thing(4, "Near", "box", Vec3(6, 0, 0))]};
    const eyes = Vec3(0, 0, 1), way = Vec3(1, 0, 0);
    assert(things.pick(eyes, way, (a, b) => true) == 4 && !things.pick(eyes + Vec3(0, 2, 0), way, (a, b) => true) && !things.pick(eyes, way * -1, (a, b) => true));
    assert(!things.pick(eyes, way, (a, b) => b.x < 5));
    things.all[1].shape = null;
    assert(things.pick(eyes, way, (a, b) => true) == 3 && things.draw.length == 1);
    things.all[0].papers = ["one", "two"];
    assert(things.draw.length == 3);
    things.all[1].leads = ["lights"];                   // these float where nothing else is seen, and nobody can point at them
    assert(things.draw(1).length == 4 && things.pick(eyes, way, (a, b) => true) == 3);
    assert(Things.has(Things.numberOf(4)) && things.over(Things.numberOf(4)) == Vec3(6, 0, 2.3f) && !Things.has(9));
}

@safe unittest // the lamp of a thing shines beside those of the place, once however often it is asked, and only while the thing looks like that
{
    Things things = {all: [Thing(3, "Lantern", "lit", Vec3(10, 0, 0))], lamps: ["lit": [Vec4(0, 0, 2, 5)]]};
    const place = [Vec4(1, 1, 1, 8)];
    auto lights = things.light(place);
    foreach (_; 0 .. 3)
        lights = things.light(lights);
    assert(lights == [Vec4(1, 1, 1, 8), Vec4(10, 0, 2, 5)]);
    things.all[0].shape = "dark";
    lights = things.light(lights);
    assert(lights == place && things.light(null) == []);
}

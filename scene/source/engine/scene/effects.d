/// Untextured triangles in world space, drawn with depth testing and alpha blending.
module engine.scene.effects;

import engine.core.math : Vec3, Vec4;

/// As the fourth number of a colour: in exactly this colour, and nothing shines through. From 0 to 1 it is how thick the light is.
enum float drawnSolid = 2;

struct EffectVertex
{
    Vec3 position;
    Vec4 colour;

    /// Number by number, where it lies. One that is made elsewhere and copied here takes ten times as long, see normalized in core.math.
    void set(const ref Vec3 at, const ref Vec3 colour, float thick) pure nothrow @nogc @safe
    {
        static foreach (i; 0 .. 3)
        {
            position.tupleof[i] = at.tupleof[i];
            this.colour.tupleof[i] = colour.tupleof[i];
        }
        this.colour.w = thick;
    }
}

/// A list that is filled again for every picture and keeps its memory: a fight makes a hundred thousand corners sixty times a second.
struct Grown(T)
{
    private T[] room;
    private size_t used;

    alias all this;

    /// Until the list is next changed.
    inout(T)[] all() inout pure nothrow @nogc @safe
    {
        return room[0 .. used];
    }

    void clear() pure nothrow @nogc @safe
    {
        used = 0;
    }

    /// So many more at the end, for whoever fills every one of them.
    T[] more(size_t count) pure nothrow @safe
    {
        const end = used + count;
        if (end > room.length)
        {
            auto larger = new T[end > 2 * room.length ? end : 2 * room.length];
            larger[0 .. used] = room[0 .. used];
            room = larger;
        }
        scope (exit)
            used = end;
        return room[used .. end];
    }

    void opOpAssign(string op : "~")(const T one) pure nothrow @safe
    {
        more(1)[0] = one;
    }

    void opOpAssign(string op : "~")(scope const(T)[] those) pure nothrow @safe
    {
        more(those.length)[] = those[];
    }
}

alias Triangles = Grown!EffectVertex;

@safe pure unittest // What was there stays there when it grows, and the second picture needs no more memory than the first
{
    Grown!int list;
    list ~= [1, 2, 3];
    list ~= 4;
    list.more(2)[] = 5;
    assert(list == [1, 2, 3, 4, 5, 5] && list[$ - 2 .. $] == [5, 5]);
    const before = &list.room[0];
    list.clear();
    assert(!list.length);
    list ~= [7, 8];
    assert(list == [7, 8] && &list.room[0] is before);
}

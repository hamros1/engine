/// Room for many like things that is used again and again. Shapes are built from ten thousands of small steps on several threads, and each step that asked for
/// memory would wait for the others.
module engine.apps.studio.pile;

pure nothrow @safe:

/// Grows as it needs to, and never gives anything back. What one got from it is good until something is added.
struct Pile(T)
{
    private T[] room;
    private size_t many;

    @disable this(this);

    size_t length() const @nogc { return many; }

    inout(T)[] opSlice() inout @nogc { return room[0 .. many]; }

    void opOpAssign(string op : "~")(const T one)
    {
        extend(1)[0] = one;
    }

    void opOpAssign(string op : "~")(const T[] more)
    {
        extend(more.length)[] = more[];
    }

    /// Only the first so many are left.
    void shrink(size_t left) @nogc
    in (left <= many)
    {
        many = left;
    }

    /// So many more, and in them whatever was there before.
    T[] extend(size_t more)
    {
        const before = many;
        many += more;
        if (many > room.length)
        {
            auto larger = new T[many * 2 + 64];
            larger[0 .. before] = room[0 .. before];
            room = larger;
        }
        return room[before .. many];
    }
}

unittest // what was put in stays when it grows, and a shorter one takes new things at its end
{
    Pile!int all;
    foreach (i; 0 .. 1000)
        all ~= i;
    all.shrink(3);
    all ~= [7, 8];
    assert(all[] == [0, 1, 2, 7, 8] && all.length == 5);
    all.shrink(0);
    assert(all[].length == 0 && all.extend(2).length == 2);
}

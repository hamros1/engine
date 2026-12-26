/// Ids that cannot be mixed up, names for assets, and handles that know when they are stale.
module engine.core.ids;

import engine.core.hash : stableHash;

/// The hash that a struct of this one number has by itself, for those that say how they are compared: a table keeps its order.
package size_t plainHash(T)(T number) pure nothrow @nogc @safe
{
    static struct Plain { T number; }
    return hashOf(Plain(number));
}

/// An id of one kind of thing: alias SpellId = Id!"spell". Zero means none.
struct Id(string kind, T = uint)
{
    T value;

    bool opCast(Target : bool)() const pure nothrow @nogc @safe
    {
        return value != 0;
    }

    /// Number by number: the compiler compares structs without this by a call for their bytes, and ids are compared more often than anything else.
    bool opEquals(const Id other) const pure nothrow @nogc @safe
    {
        return value == other.value;
    }

    size_t toHash() const pure nothrow @nogc @safe
    {
        return plainHash(value);
    }

    int opCmp(const Id other) const pure nothrow @nogc @safe
    {
        return (value > other.value) - (value < other.value);
    }
}

/// Names an asset by a hash of its path, so that nobody needs the asset store to mention one.
struct AssetId
{
    ulong hash;

    bool opCast(Target : bool)() const pure nothrow @nogc @safe
    {
        return hash != 0;
    }

    bool opEquals(const AssetId other) const pure nothrow @nogc @safe
    {
        return hash == other.hash;
    }

    size_t toHash() const pure nothrow @nogc @safe
    {
        return plainHash(hash);
    }
}

AssetId assetId(scope const(char)[] path) pure @safe
{
    if (!isAssetPath(path))
        throw new Exception("not an asset path: " ~ path.idup);
    return AssetId(stableHash(path));
}

/// Lower case, relative, separated by '/', without empty, "." or ".." parts.
bool isAssetPath(scope const(char)[] path) pure nothrow @nogc @safe
{
    size_t start = 0;
    foreach (i; 0 .. path.length + 1)
    {
        if (i == path.length || path[i] == '/')
        {
            const part = path[start .. i];
            if (part == "" || part == "." || part == "..")
                return false;
            start = i + 1;
            continue;
        }
        const c = path[i];
        const allowed = c >= 'a' && c <= 'z' || c >= '0' && c <= '9' || c == '_' || c == '-' || c == '.';
        if (!allowed)
            return false;
    }
    return true;
}

/// Refers to slot index of a store. The store raises the generation when it reuses the slot. A default
/// handle has generation 0, which no store hands out.
struct Handle(T)
{
    uint index;
    uint generation;

    bool opCast(Target : bool)() const pure nothrow @nogc @safe
    {
        return generation != 0;
    }
}

@safe pure unittest
{
    alias SpellId = Id!"test spell";
    alias UnitId = Id!"test unit";
    static assert(!is(SpellId == UnitId));
    static assert(!is(SpellId : UnitId));
    static assert(!__traits(compiles, SpellId(1) == UnitId(1)));
    assert(!SpellId.init);
    assert(SpellId(3) && SpellId(3) == SpellId(3) && SpellId(3) < SpellId(4));

    int[SpellId] byId;
    byId[SpellId(5)] = 1;
    assert(SpellId(5) in byId && SpellId(6) !in byId);
}

@safe pure unittest
{
    import std.exception : assertThrown;

    assert(assetId("models/human.mesh") == assetId("models/human.mesh"));
    assert(assetId("models/human.mesh") != assetId("models/horse.mesh"));
    foreach (bad; ["", "/a", "a/", "a//b", "../a", "a/./b", "A", "a\\b", "c:a", "a b"])
        assertThrown(assetId(bad), bad);
}

@safe pure unittest
{
    struct Mesh {}
    struct Sound {}
    static assert(!is(Handle!Mesh == Handle!Sound));
    assert(!Handle!Mesh.init && Handle!Mesh(0, 1));
}

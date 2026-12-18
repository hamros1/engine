/// WoW's buildings: one root file with materials and props, and a file for each group of rooms.
module engine.formats.wmo;

import engine.assets.model : Blend, Material, Model, Part, Placement, TextureSlot, TextureUse, Vertex;
import engine.core.bytes : ByteReader, WireException;
import engine.core.math : Mat4, Quat, Vec2, Vec3;
import engine.formats.foreign : at, chunks, modelPathOf, nameAt, need, pathOf, tagOf, vector;
import std.format : format;

string groupPathOf(string rootPath, uint group) pure @safe
{
    return format("%s_%03d.wmo", rootPath[0 .. $ - ".wmo".length], group);
}

uint groupCountOf(const(ubyte)[] root) pure @safe
{
    const count = at(need(chunks(root), "MOHD"), 4).get!uint;
    if (count > 512)
        throw new WireException("a building with too many groups");
    return count;
}

/// All groups as one model. Water, portals, lamps and baked light are left out.
Model readBuilding(const(ubyte)[] root, const(ubyte)[][] groups) pure @safe
{
    const parts = chunks(root);
    const names = need(parts, "MOTX");
    Model building;
    Material[] materials;
    auto stored = ByteReader(need(parts, "MOMT"));
    while (!stored.empty)
    {
        auto one = ByteReader(stored.take(64));
        const flags = one.get!uint;
        one.get!uint;
        const blend = one.get!uint, name = one.get!uint;
        if (blend > Blend.alpha)
            throw new WireException("a building with a way to blend that was not studied yet");
        Material material = {blend: cast(Blend) blend, unlit: (flags & 1) != 0, noFog: (flags & 2) != 0, twoSided: (flags & 4) != 0};
        material.texture = cast(ushort) building.textures.length;
        materials ~= material;
        building.textures ~= TextureUse(TextureSlot.file, pathOf(nameAt(names, name)), (flags & 0x40) == 0, (flags & 0x80) == 0);
        if (building.textures.length > 4096)
            throw new WireException("a building with too many materials");
    }
    foreach (group; groups)
        addGroup(group, materials, building);
    return building;
}

private void addGroup(const(ubyte)[] file, const Material[] materials, ref Model building) pure @safe
{
    const group = need(chunks(file), "MOGP");
    const parts = chunks(at(group, 68).take(group.length < 68 ? 0 : group.length - 68));
    const base = cast(uint) building.vertices.length, firstIndex = cast(uint) building.indices.length;

    auto positions = ByteReader(need(parts, "MOVT")), normals = ByteReader(need(parts, "MONR")), uvs = ByteReader(need(parts, "MOTV"));
    while (!positions.empty)
        building.vertices ~= Vertex(vector(positions), vector(normals), Vec2(uvs.get!float, uvs.get!float));
    auto indices = ByteReader(need(parts, "MOVI"));
    while (!indices.empty)
    {
        const index = base + indices.get!ushort;
        if (index >= building.vertices.length)
            throw new WireException("a triangle with a corner its group lacks");
        building.indices ~= index;
    }
    const count = building.indices.length - firstIndex;

    auto triangles = ByteReader(need(parts, "MOPY"));
    for (size_t i = firstIndex; !triangles.empty; i += 3)
    {
        const flags = triangles.get!ubyte;
        triangles.get!ubyte;
        if (i + 3 > building.indices.length)
            throw new WireException("flags for a triangle that does not exist");
        // 8: a hidden shape only for collision. 0x20: drawn. 4: detail that nobody bumps into.
        if (flags & 8 || flags & 0x20 && !(flags & 4))
            foreach (corner; 0 .. 3)
                building.solid ~= building.vertices[building.indices[i + corner]].position;
    }

    auto batches = ByteReader("MOBA" in parts ? need(parts, "MOBA") : null);
    while (!batches.empty)
    {
        auto one = ByteReader(batches.take(24));
        one.take(12);
        const first = one.get!uint, length = one.get!ushort;
        one.take(5);
        const material = one.get!ubyte;
        if (ulong(first) + length > count || length % 3 != 0 || material >= materials.length)
            throw new WireException("a batch outside its group");
        building.parts ~= Part(0, 0, firstIndex + first, length, materials[material]);
    }
}

/// The furniture: the first set, which always shows, and the chosen one. The id is made from the building's.
Placement[] propsOf(const(ubyte)[] root, const Placement building, uint set) pure @safe
{
    const parts = chunks(root);
    const names = need(parts, "MODN"), props = need(parts, "MODD");
    Placement[] result;
    foreach (chosen; set == 0 ? [0u] : [0u, set])
    {
        auto one = at(need(parts, "MODS"), size_t(chosen) * 32);
        one.take(20);
        const first = one.get!uint, count = one.get!uint;
        if (ulong(first) + count > props.length / 40)
            throw new WireException("a set of props outside its list");
        foreach (number; first .. first + count)
        {
            auto prop = at(props, size_t(number) * 40);
            const path = modelPathOf(nameAt(names, prop.get!uint & 0xFF_FFFF));
            const position = vector(prop);
            const turn = Quat(prop.get!float, prop.get!float, prop.get!float, prop.get!float);
            const size = prop.get!float;
            result ~= Placement(building.id ^ (number + 1) << 12, path,
                building.place * Mat4.transform(position, turn, Vec3(size, size, size)));
        }
    }
    return result;
}

version (unittest)
{
    import engine.core.bytes : ByteWriter;
    import std.exception : assertThrown;

    private void chunk(ref ByteWriter w, string tag, const(ubyte)[] content)
    {
        foreach_reverse (letter; tag)
            w.put(cast(ubyte) letter);
        w.put(cast(uint) content.length);
        w.raw(content);
    }

    private const(ubyte)[] packed(T...)(T values)
    {
        ByteWriter w;
        static foreach (value; values)
            static if (is(typeof(value) : const(char)[]))
                w.raw(cast(const(ubyte)[]) value);
            else
                w.put(value);
        return w.bytes.dup;
    }

    private immutable(ubyte)[] sampleRoot()
    {
        ByteWriter w;
        chunk(w, "MOHD", packed(1u, 1u) ~ new ubyte[56]);
        chunk(w, "MOTX", packed("X\0Wall.BLP\0"));
        chunk(w, "MOMT", packed(0x44u, 0u, 1u, 2u) ~ new ubyte[48]);
        chunk(w, "MODS", packed("Set_$DefaultGlobal\0\0", 0u, 1u, 0u, "Other\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0", 1u, 1u, 0u));
        chunk(w, "MODN", packed("A.MDX\0B.M2\0"));
        chunk(w, "MODD", packed(0u, 1f, 2f, 3f, 0f, 0f, 0f, 1f, 2f, 0u, 0x0100_0006u, 0f, 0f, 0f, 0f, 0f, 0f, 1f, 1f, 0u));
        return w.bytes.idup;
    }

    private immutable(ubyte)[] sampleGroup()
    {
        ByteWriter inner;
        inner.raw(new ubyte[68]);
        chunk(inner, "MOPY", packed(ubyte(0x24), ubyte(0), ubyte(0x08), ubyte(255)));
        chunk(inner, "MOVI", packed(ushort(0), ushort(1), ushort(2), ushort(2), ushort(1), ushort(0)));
        chunk(inner, "MOVT", packed(0f, 0f, 0f, 1f, 0f, 0f, 0f, 1f, 0f));
        chunk(inner, "MONR", packed(0f, 0f, 1f, 0f, 0f, 1f, 0f, 0f, 1f));
        chunk(inner, "MOTV", packed(0f, 0f, 1f, 0f, 0f, 1f));
        chunk(inner, "MOBA", new ubyte[12] ~ packed(0u, ushort(3), ushort(0), ushort(2), ubyte(0), ubyte(0)));
        ByteWriter w;
        chunk(w, "MVER", packed(17u));
        chunk(w, "MOGP", inner.bytes);
        return w.bytes.idup;
    }
}

unittest // two copies of one group: the second one's numbers continue after the first
{
    const building = readBuilding(sampleRoot, [sampleGroup, sampleGroup]);
    assert(building.vertices.length == 6 && building.indices == [0, 1, 2, 2, 1, 0, 3, 4, 5, 5, 4, 3]);
    assert(building.textures[0] == TextureUse(TextureSlot.file, "wall.blp", false, true));
    Material cutout = {blend: Blend.cutout, twoSided: true};
    assert(building.parts == [Part(0, 0, 0, 3, cutout), Part(0, 0, 6, 3, cutout)]);
    // the drawn triangle is marked as detail, the hidden one is solid
    assert(building.solid == [Vec3(0, 1, 0), Vec3(1, 0, 0), Vec3(0, 0, 0), Vec3(0, 1, 0), Vec3(1, 0, 0), Vec3(0, 0, 0)]);
    assert(groupCountOf(sampleRoot) == 1 && groupPathOf("a/b.wmo", 7) == "a/b_007.wmo");
}

unittest // props stand inside the building, wherever that is
{
    const building = Placement(5, "x.wmo", Mat4.transform(Vec3(100, 0, 0)));
    const first = propsOf(sampleRoot, building, 0);
    assert(first.length == 1 && first[0].path == "a.m2" && first[0].place.transformPoint(Vec3(1, 0, 0)) == Vec3(103, 2, 3));
    const both = propsOf(sampleRoot, building, 1);
    assert(both.length == 2 && both[1].path == "b.m2" && both[0].id != both[1].id);
    assertThrown!WireException(propsOf(sampleRoot, building, 2));
}

unittest // shortened files, except where a chunk that may be absent is cut off whole
{
    const root = sampleRoot, group = sampleGroup;
    foreach (length; 0 .. group.length)
        assertThrown!WireException(readBuilding(root, [group[0 .. length]]));
    foreach (i; 0 .. group.length)
    {
        auto damaged = group.dup;
        damaged[i] ^= 0xA5;
        try
        {
            const building = readBuilding(root, [damaged.idup]);
            foreach (index; building.indices)
                assert(index < building.vertices.length);
        }
        catch (WireException)
        {
        }
    }
}

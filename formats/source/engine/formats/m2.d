/// WoW's models without their movement: bodies, weapons and props. The triangles come from a second file, the skin.
module engine.formats.m2;

import engine.assets.model : Attachment, Blend, Material, Model, Part, TextureSlot, TextureUse, Vertex;
import engine.core.bytes : ByteReader, WireException;
import engine.core.math : Vec2, Vec3;
import engine.formats.foreign : at, modelPathOf, nameAt, pathOf, range, vector;

/// The skin with the most bones a draw, which is the only one we use.
string skinPathOf(string modelPath) pure @safe
{
    return modelPath[0 .. $ - ".m2".length] ~ "00.skin";
}

Model readM2(const(ubyte)[] file, const(ubyte)[] skin) pure @safe
{
    if (at(file, 0).take(4) != "MD20" || at(file, 4).get!uint != 264)
        throw new WireException("not a model of 3.3.5a");
    if (at(skin, 0).take(4) != "SKIN")
        throw new WireException("not a skin file");

    Model model;
    auto vertices = elements(file, 0x3C, 48);
    model.vertices.reserve(vertices.remaining / 48);
    while (!vertices.empty)
        model.vertices ~= readVertex(vertices);

    auto textures = elements(file, 0x50, 16);
    while (!textures.empty)
        model.textures ~= readTexture(file, textures);

    auto attachments = elements(file, 0xF0, 40);
    while (!attachments.empty)
    {
        auto one = ByteReader(attachments.take(40));
        const id = one.get!uint;
        const bone = one.get!ushort;
        one.get!ushort;
        model.attachments ~= Attachment(id, bone, vector(one));
    }

    Vec3[] points;
    auto solidPoints = elements(file, 0xE0, 12);
    while (!solidPoints.empty)
        points ~= vector(solidPoints);
    auto solid = elements(file, 0xD8, 2);
    while (!solid.empty)
        model.solid ~= pick(points, solid.get!ushort);
    if (model.solid.length % 3 != 0)
        throw new WireException("a solid triangle without three corners");

    readSkin(file, skin, model);
    return model;
}

private void readSkin(const(ubyte)[] file, const(ubyte)[] skin, ref Model model) pure @safe
{
    uint[] numbers;
    auto listed = elements(skin, 4, 2);
    while (!listed.empty)
    {
        const number = listed.get!ushort;
        if (number >= model.vertices.length)
            throw new WireException("a skin with a vertex the model lacks");
        numbers ~= number;
    }
    auto corners = elements(skin, 12, 2);
    while (!corners.empty)
        model.indices ~= pick(numbers, corners.get!ushort);

    static struct Section
    {
        ushort shape;
        uint first, count;
    }
    Section[] sections;
    auto stored = elements(skin, 28, 48);
    while (!stored.empty)
    {
        auto one = ByteReader(stored.take(48));
        const shape = one.get!ushort, level = one.get!ushort;
        one.take(4);
        const first = one.get!ushort + (uint(level) << 16), count = one.get!ushort;
        if (ulong(first) + count > model.indices.length || count % 3 != 0)
            throw new WireException("a section outside its triangles");
        sections ~= Section(shape, first, count);
    }

    Material[] materials;
    auto looks = elements(file, 0x70, 4);
    while (!looks.empty)
    {
        const flags = looks.get!ushort, blend = looks.get!ushort;
        if (blend > Blend.max)
            throw new WireException("an unknown way to blend");
        materials ~= Material(cast(Blend) blend, (flags & 1) != 0, (flags & 2) != 0, (flags & 4) != 0, (flags & 8) != 0,
            (flags & 16) != 0);
    }
    ushort[] lookup;
    auto looked = elements(file, 0x80, 2);
    while (!looked.empty)
        lookup ~= looked.get!ushort;

    auto batches = elements(skin, 36, 24);
    while (!batches.empty)
    {
        auto one = ByteReader(batches.take(24));
        one.take(4);
        const section = pick(sections, one.get!ushort);
        one.take(4);
        auto material = pick(materials, one.get!ushort);
        const layer = one.get!ushort;
        one.take(2);
        material.texture = pick(lookup, one.get!ushort);
        if (material.texture >= model.textures.length)
            throw new WireException("a batch with a texture the model lacks");
        model.parts ~= Part(section.shape, cast(ubyte)(layer > 255 ? 255 : layer), section.first, section.count, material);
    }
}

private Vertex readVertex(ref ByteReader reader) pure @safe
{
    Vertex vertex;
    vertex.position = vector(reader);
    vertex.weights = reader.take(4)[0 .. 4];
    vertex.bones = reader.take(4)[0 .. 4];
    vertex.normal = vector(reader);
    vertex.uv = Vec2(reader.get!float, reader.get!float);
    reader.take(8);
    return vertex;
}

private TextureUse readTexture(const(ubyte)[] file, ref ByteReader reader) pure @safe
{
    const kind = reader.get!uint, flags = reader.get!uint, length = reader.get!uint, offset = reader.get!uint;
    TextureUse use;
    use.slot = TextureSlot.other;
    foreach (slot; [TextureSlot.file, TextureSlot.body_, TextureSlot.item, TextureSlot.hair, TextureSlot.extraSkin,
        TextureSlot.creature1, TextureSlot.creature2, TextureSlot.creature3])
        if (kind == slot)
            use.slot = slot;
    if (use.slot == TextureSlot.file && length > 1)
        use.path = pathOf(nameAt(file, offset));
    use.repeatU = (flags & 1) != 0;
    use.repeatV = (flags & 2) != 0;
    return use;
}

/// A list is written as a count and an offset.
private ByteReader elements(const(ubyte)[] file, size_t header, size_t size) pure @safe
{
    auto reader = at(file, header);
    const count = reader.get!uint, offset = reader.get!uint;
    return ByteReader(range(file, offset, count, size));
}

private T pick(T)(const T[] list, size_t number) pure @safe
{
    if (number >= list.length)
        throw new WireException("a number outside its list");
    return list[number];
}

version (unittest)
{
    import engine.core.bytes : ByteWriter;
    import std.exception : assertThrown;

    /// A model of one triangle, with one named texture and a hand, and its skin.
    private immutable(ubyte)[][2] sample()
    {
        ByteWriter data;
        uint[2][uint] lists;
        void list(uint header, uint count)
        {
            lists[header] = [count, cast(uint)(0x130 + data.bytes.length)];
        }
        list(0x3C, 3);
        foreach (i; 0 .. 3)
        {
            foreach (value; [float(i), i * i, 0])
                data.put(value);
            data.raw([255, 0, 0, 0, 3, 0, 0, 0]);
            foreach (value; [0f, 0, 1, 0.25f, 0.5f, 0, 0])
                data.put(value);
        }
        const name = cast(uint)(0x130 + data.bytes.length);
        data.raw(cast(const(ubyte)[]) "A\\B.BLP\0");
        list(0x50, 2);
        foreach (value; [0u, 3u, 8u, name, 1u, 0u, 0u, 0u])
            data.put(value);
        list(0x70, 1);
        data.put(ushort(4));
        data.put(ushort(1));
        list(0x80, 1);
        data.put(ushort(0));
        list(0xF0, 1);
        data.put(1u);
        data.put(9u);
        foreach (value; [1f, 2, 3])
            data.put(value);
        data.raw(new ubyte[20]);

        ByteWriter file;
        file.raw(cast(const(ubyte)[]) "MD20");
        file.put(264u);
        while (file.bytes.length < 0x130)
        {
            const entry = lists.get(cast(uint) file.bytes.length, [0, 0]);
            if (entry[0])
                file.put(entry[1] ? entry[0] : 0);
            else
                file.put(0u);
            if (entry[0])
                file.put(entry[1]);
        }
        file.raw(data.bytes);

        ByteWriter skin;
        skin.raw(cast(const(ubyte)[]) "SKIN");
        foreach (value; [3u, 48u, 3u, 54u, 0u, 0u, 1u, 60u, 1u, 108u, 53u])
            skin.put(value);
        foreach (value; [2, 1, 0, 2, 1, 0])
            skin.put(cast(ushort) value);
        foreach (value; [401, 0, 0, 3, 0, 3])
            skin.put(cast(ushort) value);
        skin.raw(new ubyte[36]);
        skin.raw([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
        return [file.bytes.idup, skin.bytes.idup];
    }
}

unittest // every field that is read
{
    const files = sample;
    const model = readM2(files[0], files[1]);
    assert(model.vertices.length == 3 && model.vertices[2].position == Vec3(2, 4, 0));
    assert(model.vertices[1].weights == [255, 0, 0, 0] && model.vertices[1].bones == [3, 0, 0, 0]);
    assert(model.vertices[0].normal == Vec3(0, 0, 1) && model.vertices[0].uv == Vec2(0.25, 0.5));
    assert(model.indices == [0, 1, 2]);         // the skin numbers its vertices anew, here backwards
    assert(model.textures == [TextureUse(TextureSlot.file, "a/b.blp", true, true), TextureUse(TextureSlot.body_)]);
    assert(model.attachments == [Attachment(1, 9, Vec3(1, 2, 3))]);
    Material cutout = {blend: Blend.cutout, twoSided: true};
    assert(model.parts == [Part(401, 2, 0, 3, cutout)]);
    assert(skinPathOf("a/b.m2") == "a/b00.skin");
}

unittest // shortened and damaged files give an error or a model whose numbers are all in range
{
    const files = sample;
    foreach (length; 0 .. files[0].length)
        assertThrown!WireException(readM2(files[0][0 .. length], files[1]));
    foreach (length; 0 .. files[1].length)
        assertThrown!WireException(readM2(files[0], files[1][0 .. length]));
    foreach (which; 0 .. 2)
        foreach (i; 0 .. files[which].length)
        {
            immutable(ubyte)[][2] damaged = files;
            auto bytes = files[which].dup;
            bytes[i] ^= 0xA5;
            damaged[which] = bytes.idup;
            try
            {
                const model = readM2(damaged[0], damaged[1]);
                foreach (index; model.indices)
                    assert(index < model.vertices.length);
                foreach (part; model.parts)
                    assert(part.firstIndex + part.indexCount <= model.indices.length);
            }
            catch (WireException)
            {
            }
        }
}

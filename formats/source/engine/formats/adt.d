/// WoW's outdoor maps: which tiles exist, and each tile's ground, props and buildings.
module engine.formats.adt;

import engine.assets.model : Placement;
import engine.assets.terrain : alphaSide, Chunk, GroundLayer, pointsPerChunk, TerrainTile;
import engine.core.bytes : ByteReader, WireException;
import engine.core.math : Mat4, Quat, Vec3;
import engine.formats.foreign : at, chunks, modelPathOf, nameAt, need, pathOf, range, vector;
import std.conv : text;
import std.math : PI;

/// World positions are counted from the middle of 64 tiles of 533 1/3 yards.
private enum float mapCorner = 51_200.0f / 3;

struct MapIndex
{
    struct Tile
    {
        uint x, y;
    }

    Tile[] tiles;
    bool fineAlpha;         /// layers are mixed with 8 bits a point instead of 4
}

string indexPathOf(string map) pure @safe
{
    return text("world/maps/", map, "/", map, ".wdt");
}

string tilePathOf(string map, MapIndex.Tile tile) pure @safe
{
    return text("world/maps/", map, "/", map, "_", tile.x, "_", tile.y, ".adt");
}

MapIndex readWdt(const(ubyte)[] file) pure @safe
{
    const parts = chunks(file);
    const flags = at(need(parts, "MPHD"), 0).get!uint;
    if (flags & 1)
        throw new WireException("a map without ground, which is not supported yet");
    MapIndex index;
    index.fineAlpha = (flags & 4) != 0;
    auto entries = ByteReader(need(parts, "MAIN"));
    foreach (y; 0 .. 64)
        foreach (x; 0 .. 64)
        {
            if (entries.get!uint & 1)
                index.tiles ~= MapIndex.Tile(x, y);
            entries.get!uint;
        }
    return index;
}

/// The order of the offsets in a tile's header.
private enum Field
{
    chunkList, textures, models, modelNames, buildings, buildingNames, props, placedBuildings,
}

/// Buildings come with the set of props they show.
struct PlacedBuilding
{
    Placement placement;
    uint propSet;
}

struct ForeignTile
{
    TerrainTile tile;           /// buildings are in the list below instead
    PlacedBuilding[] buildings;
}

ForeignTile readAdt(const(ubyte)[] file, bool fineAlpha) pure @safe
{
    enum header = 20;       // after the version and the tag of the header
    const(ubyte)[] part(Field field)
    {
        const offset = at(file, header + 4 + field * 4).get!uint;        // the first field holds flags
        if (offset == 0)
            return null;
        auto reader = at(file, size_t(header) + offset + 4);
        return reader.take(reader.get!uint);
    }

    ForeignTile result;
    const textureNames = part(Field.textures);
    for (size_t offset = 0; offset < textureNames.length;)
    {
        const name = nameAt(textureNames, offset);
        offset += name.length + 1;
        result.tile.textures ~= pathOf(name);
    }

    const models = part(Field.models), modelOffsets = part(Field.modelNames);
    const buildings = part(Field.buildings), buildingOffsets = part(Field.buildingNames);
    auto props = ByteReader(part(Field.props));
    while (!props.empty)
    {
        auto one = ByteReader(props.take(36));
        const name = nameAt(models, at(modelOffsets, size_t(one.get!uint) * 4).get!uint);
        const id = one.get!uint;
        const position = vector(one), turn = vector(one);
        const size = one.get!ushort / 1024.0f;
        result.tile.props ~= Placement(id, modelPathOf(name), placeOf(position, turn, size));
    }
    auto placed = ByteReader(part(Field.placedBuildings));
    while (!placed.empty)
    {
        auto one = ByteReader(placed.take(64));
        const name = nameAt(buildings, at(buildingOffsets, size_t(one.get!uint) * 4).get!uint);
        const id = one.get!uint;
        const position = vector(one), turn = vector(one);
        one.take(24 + 2);
        result.buildings ~= PlacedBuilding(Placement(id, pathOf(name), placeOf(position, turn, 1)), one.get!ushort);
    }

    auto entries = ByteReader(part(Field.chunkList));
    foreach (i; 0 .. 256)
    {
        auto one = ByteReader(entries.take(16));
        result.tile.chunks ~= readChunk(file, one.get!uint, result.tile.textures.length, fineAlpha);
    }
    return result;
}

/// Positions are stored as (west to east, up, north to south) from the corner of the map, and turns in degrees.
private Mat4 placeOf(Vec3 stored, Vec3 degrees, float size) pure @safe
{
    static float radians(float d)
    {
        return d * float(PI) / 180;
    }
    const turn = Quat.around(Vec3(0, 0, 1), radians(degrees.y + 180)) * Quat.around(Vec3(0, 1, 0), radians(degrees.x))
        * Quat.around(Vec3(1, 0, 0), radians(degrees.z));
    return Mat4.transform(Vec3(mapCorner - stored.z, mapCorner - stored.x, stored.y), turn, Vec3(size, size, size));
}

private Chunk readChunk(const(ubyte)[] file, size_t start, size_t textures, bool fineAlpha) pure @safe
{
    if (at(file, start).take(4) != "KNCM")
        throw new WireException("no ground where the tile says it is");
    const body_ = start + 8;
    uint field(size_t offset)
    {
        return at(file, body_ + offset).get!uint;
    }

    Chunk chunk;
    const allColumns = (field(0) & 0x8000) != 0;
    chunk.holes = at(file, body_ + 0x3C).get!ushort;
    auto corner = at(file, body_ + 0x68);
    chunk.corner = vector(corner);
    auto heights = at(file, start + field(0x14) + 8);
    foreach (ref height; chunk.heights)
        height = heights.get!float;
    auto normals = at(file, start + field(0x18) + 8);
    foreach (ref normal; chunk.normals)
        normal = Vec3(normals.get!byte / 127.0f, normals.get!byte / 127.0f, normals.get!byte / 127.0f);

    const count = field(0x0C);
    if (count > 4)
        throw new WireException("more than four layers of ground");
    auto layers = ByteReader(range(file, start + field(0x1C) + 8, count, 16));
    const alphaStart = start + field(0x24) + 8;
    foreach (i; 0 .. count)
    {
        const texture = layers.get!uint, flags = layers.get!uint, offset = layers.get!uint;
        layers.get!uint;
        if (texture >= textures)
            throw new WireException("ground with a texture the tile lacks");
        GroundLayer layer;
        layer.texture = cast(ushort) texture;
        if (flags & 0x100)
            layer.alpha = readAlpha(at(file, alphaStart + offset), (flags & 0x200) != 0, fineAlpha, allColumns);
        else if (i > 0)
            throw new WireException("an upper layer that says nothing about where it is");
        chunk.layers ~= layer;
    }
    return chunk;
}

private const(ubyte)[] readAlpha(ByteReader stored, bool packed, bool fine, bool allColumns) pure @safe
{
    enum size = alphaSide * alphaSide;
    ubyte[] alpha;
    if (packed)
        while (alpha.length < size)
        {
            const head = stored.get!ubyte, length = head & 127;
            if (length == 0 || alpha.length + length > size)
                throw new WireException("a packed layer of the wrong size");
            if (head & 128)
            {
                const value = stored.get!ubyte;
                foreach (i; 0 .. length)
                    alpha ~= value;
            }
            else
                alpha ~= stored.take(length);
        }
    else if (fine)
        alpha = stored.take(size).dup;
    else
        foreach (two; stored.take(size / 2))
            alpha ~= [cast(ubyte)((two & 15) * 17), cast(ubyte)((two >> 4) * 17)];
    if (!allColumns)
    {
        foreach (row; 0 .. alphaSide)
            alpha[row * alphaSide + alphaSide - 1] = alpha[row * alphaSide + alphaSide - 2];
        alpha[$ - alphaSide .. $] = alpha[$ - 2 * alphaSide .. $ - alphaSide].dup;
    }
    return alpha;
}

version (unittest)
{
    import engine.core.bytes : ByteWriter;
    import std.exception : assertThrown;
}

unittest // the three ways to store a layer
{
    auto coarse = new ubyte[2048];
    coarse[] = 0xF1;
    const a = readAlpha(ByteReader(coarse), false, false, true);
    assert(a.length == 4096 && a[0] == 17 && a[1] == 255 && a[63] == 255);
    const b = readAlpha(ByteReader(coarse), false, false, false);
    assert(b[62] == 17 && b[63] == 17 && b[4095] == 17);        // the last column repeats the one before

    auto fine = new ubyte[4096];
    fine[4000] = 9;
    assert(readAlpha(ByteReader(fine), false, true, true)[4000] == 9);

    ubyte[] packed = [3, 10, 20, 30];       // three values as they are, then 4093 times the same
    foreach (i; 0 .. 32)
        packed ~= [255, 7];
    packed ~= [128 | 29, 8];
    const c = readAlpha(ByteReader(packed), true, true, true);
    assert(c.length == 4096 && c[0 .. 4] == [10, 20, 30, 7] && c[4066] == 7 && c[4067] == 8);
    assertThrown!WireException(readAlpha(ByteReader(packed[0 .. $ - 1]), true, true, true));
    assertThrown!WireException(readAlpha(ByteReader([0, 0]), true, true, true));
}

unittest // a placement with numbers worked out by hand
{
    import engine.core.math : length;

    const place = placeOf(Vec3(mapCorner - 50, 7, mapCorner - 100), Vec3(0, 90, 0), 2);
    assert(length(place.transformPoint(Vec3(0, 0, 0)) - Vec3(100, 50, 7)) < 0.01);
    // 90 + 180 degrees: the front points to -y
    assert(length(place.transformPoint(Vec3(1, 0, 0)) - Vec3(100, 48, 7)) < 0.01);
}

unittest // the index
{
    ByteWriter w;
    w.raw(cast(const(ubyte)[]) "DHPM");
    w.put(32u);
    w.put(4u);
    w.raw(new ubyte[28]);
    w.raw(cast(const(ubyte)[]) "NIAM");
    w.put(uint(64 * 64 * 8));
    foreach (i; 0 .. 4096)
        w.put(ulong(i == 64 * 2 + 5));
    const index = readWdt(w.bytes);
    assert(index.fineAlpha && index.tiles == [MapIndex.Tile(5, 2)]);
    assert(tilePathOf("arena", index.tiles[0]) == "world/maps/arena/arena_5_2.adt");
    assertThrown!WireException(readWdt(w.bytes[0 .. $ - 1]));
    assertThrown!WireException(readAdt(w.bytes, false));
}

version (unittest)
{
    /// A tile whose 256 entries all name the same chunk, with one prop and one building.
    private immutable(ubyte)[] sampleTile()
    {
        ByteWriter data;
        uint[8] offsets;
        void part(Field field, const(ubyte)[] content)
        {
            offsets[field] = cast(uint)(64 + data.bytes.length);
            data.raw([0, 0, 0, 0]);
            data.put(cast(uint) content.length);
            data.raw(content);
        }
        part(Field.textures, cast(const(ubyte)[]) "Grass.blp\0Mud.blp\0");
        part(Field.models, cast(const(ubyte)[]) "Tree.mdx\0");
        part(Field.modelNames, [0, 0, 0, 0]);
        part(Field.buildings, cast(const(ubyte)[]) "x\0Hut.wmo\0");
        part(Field.buildingNames, [2, 0, 0, 0]);

        ByteWriter prop;
        prop.put(0u);
        prop.put(77u);
        foreach (value; [mapCorner, 5f, mapCorner, 0, 180, 0])
            prop.put(value);
        prop.put(ushort(512));
        prop.put(ushort(0));
        part(Field.props, prop.bytes);

        ByteWriter building;
        building.put(0u);
        building.put(88u);
        foreach (value; [mapCorner, 6f, mapCorner, 0, 180, 0])
            building.put(value);
        building.raw(new ubyte[26]);
        building.put(ushort(3));
        building.put(0u);
        part(Field.placedBuildings, building.bytes);

        const chunkAt = cast(uint)(20 + 64 + data.bytes.length + 8 + 256 * 16);
        ByteWriter list;
        foreach (i; 0 .. 256)
            foreach (value; [chunkAt, 0u, 0u, 0u])
                list.put(value);
        part(Field.chunkList, list.bytes);

        ByteWriter w;
        w.raw(new ubyte[20]);
        w.put(0u);
        foreach (offset; offsets)
            w.put(offset);
        w.raw(new ubyte[64 - 36]);
        w.raw(data.bytes);
        assert(w.bytes.length == chunkAt);

        // Offsets inside a chunk count from its tag; each part begins with 8 bytes of its own.
        enum uint heightsAt = 136, normalsAt = heightsAt + 8 + 580, layersAt = normalsAt + 8 + 448, alphaAt = layersAt + 8 + 32;
        w.raw(cast(const(ubyte)[]) "KNCM");
        w.put(0u);
        foreach (field; 0 .. 32)
            switch (field)
            {
            case 0x0C / 4: w.put(2u); break;
            case 0x14 / 4: w.put(heightsAt); break;
            case 0x18 / 4: w.put(normalsAt); break;
            case 0x1C / 4: w.put(layersAt); break;
            case 0x24 / 4: w.put(alphaAt); break;
            case 0x3C / 4: w.put(0b10u); break;
            case 0x68 / 4: w.put(100f); break;
            case 0x6C / 4: w.put(200f); break;
            case 0x70 / 4: w.put(30f); break;
            default: w.put(0u); break;
            }
        w.put(0uL);
        foreach (i; 0 .. pointsPerChunk)
            w.put(float(i));
        w.put(0uL);
        foreach (i; 0 .. pointsPerChunk)
            w.raw([0, 0, 127]);
        w.raw(new ubyte[13]);
        w.put(0uL);
        foreach (value; [1u, 0, 0, 0, 0, 0x100, 0, 0])
            w.put(value);
        w.put(0uL);
        auto alpha = new ubyte[2048];
        alpha[] = 0x33;
        w.raw(alpha);
        return w.bytes.idup;
    }
}

unittest // a whole tile made by hand, and the same one cut short or damaged
{
    import engine.core.math : length;

    const whole = sampleTile;
    const result = readAdt(whole, false);
    assert(result.tile.textures == ["grass.blp", "mud.blp"] && result.tile.chunks.length == 256);
    const prop = result.tile.props[0], building = result.buildings[0];
    assert(prop.id == 77 && prop.path == "tree.m2" && length(prop.place.transformPoint(Vec3(1, 0, 0)) - Vec3(0.5, 0, 5)) < 0.01);
    assert(building.placement.id == 88 && building.placement.path == "hut.wmo" && building.propSet == 3);
    const chunk = result.tile.chunks[255];
    assert(chunk.corner == Vec3(100, 200, 30) && chunk.heights[144] == 144 && chunk.normals[144] == Vec3(0, 0, 1));
    assert(chunk.isHole(0, 2) && !chunk.isHole(0, 0));
    assert(chunk.layers.length == 2 && chunk.layers[0].texture == 1 && chunk.layers[0].alpha.length == 0);
    assert(chunk.layers[1].texture == 0 && chunk.layers[1].alpha.length == 4096 && chunk.layers[1].alpha[9] == 51);

    for (size_t length_ = 0; length_ < whole.length; length_ += 7)
        assertThrown!WireException(readAdt(whole[0 .. length_], false));
    for (size_t i = 0; i < whole.length; i += 3)
    {
        auto damaged = whole.dup;
        damaged[i] ^= 0xA5;
        try
            readAdt(damaged.idup, false);
        catch (WireException)
        {
        }
    }
}

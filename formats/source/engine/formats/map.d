/// Follows a map to everything that stands on it.
module engine.formats.map;

import engine.assets.files : FileSource;
import engine.assets.model : Model, Placement, TextureSlot;
import engine.assets.terrain : TerrainTile;
import engine.assets.texture : TextureData;
import engine.formats.adt : indexPathOf, readAdt, readWdt, tilePathOf;
import engine.formats.blp : readBlp;
import engine.formats.m2 : readM2, skinPathOf;
import engine.formats.wmo : groupCountOf, groupPathOf, propsOf, readBuilding;

struct WholeMap
{
    TerrainTile[] tiles;
    Placement[] placements;         /// props and buildings, each once
    Model[string] models;
    TextureData[string] textures;
}

Model readModel(FileSource files, string path)
{
    import std.algorithm : endsWith;

    if (path.endsWith(".m2"))
        return readM2(files.read(path), files.read(skinPathOf(path)));
    const root = files.read(path);
    const(ubyte)[][] groups;
    foreach (group; 0 .. groupCountOf(root))
        groups ~= files.read(groupPathOf(path, group));
    return readBuilding(root, groups);
}

WholeMap readMap(FileSource files, string name)
{
    WholeMap map;
    bool[uint] seen;
    void place(const Placement placement)
    {
        if (placement.id in seen)
            return;
        seen[placement.id] = true;
        map.placements ~= placement;
        if (placement.path !in map.models)
            map.models[placement.path] = readModel(files, placement.path);
    }
    void need(string path)
    {
        if (path !in map.textures)
            map.textures[path] = readBlp(files.read(path));
    }

    const index = readWdt(files.read(indexPathOf(name)));
    foreach (at; index.tiles)
    {
        auto foreign = readAdt(files.read(tilePathOf(name, at)), index.fineAlpha);
        foreach (prop; foreign.tile.props)
            place(prop);
        foreach (building; foreign.buildings)
        {
            place(building.placement);
            foreach (prop; propsOf(files.read(building.placement.path), building.placement, building.propSet))
                place(prop);
        }
        foreach (path; foreign.tile.textures)
            need(path);
        map.tiles ~= foreign.tile;
    }
    foreach (model; map.models)
        foreach (use; model.textures)
            if (use.slot == TextureSlot.file && use.path != "")
                need(use.path);
    return map;
}

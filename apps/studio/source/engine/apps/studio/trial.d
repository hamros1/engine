/// Studio's loose, cooked assets. No access to the developer's game installation.
module engine.apps.studio.trial;

import engine.apps.studio.tables : load;
import engine.apps.studio.world : Fighter, Place;
import engine.assets.cooked : Mesh, readMesh;
import engine.assets.files : FileSource, MemorySource;
import engine.assets.model : TextureSlot;
import engine.assets.texture : PixelFormat, TextureData;
import engine.client.view.motions : MotionDef, MotionSet;
import engine.client.view.stage : noWeapon;
import engine.core.math : Mat4, normalized, Quat, Vec3;
import engine.core.table : Key, MaxLength, Numbered, Ref, Table;
import engine.game.collision : CollisionMap;
import engine.game.defs : ClassDef, ClassId;
import engine.render.renderer : Renderer;
import engine.scene.frame : AssetId, Fill, Instance, Sky;
import std.math : PI;

@Table("bodies") struct BodyDef
{
    @Key @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    @MaxLength(80) string mesh;
    float eyes = 0, circle = 0;
    ubyte grey;
}

/// A row can lay the same module end to end along either axis, e.g. a floor or wall.
@Table("scenery") struct SceneryDef
{
    @Key @Numbered uint id;
    @MaxLength(80) string mesh;
    Vec3 origin, scale = Vec3(1, 1, 1);
    float turn = 0;
    ubyte grey;
    ubyte columns = 1, rows = 1;
    float across = 0, along = 0;
}

@Table("daylight") struct DaylightDef
{
    @Key @Numbered uint id;
    Vec3 direction, sun, ambient, horizon, zenith;
    float fogStart = 0, fogEnd = 0;

    Sky sky() const
    {
        import engine.core.math : lerp;

        Sky result = {towardsSun: normalized(direction), sun: sun, ambient: ambient, fogStart: fogStart, fogEnd: fogEnd};
        foreach (i, ref band; result.bands)
            band = lerp(zenith, horizon, float(i) / (result.bands.length - 1));
        return result;
    }
}

struct Trial
{
    ClassDef[] classes;
    BodyDef[] bodies;
    SceneryDef[] scenery;
    DaylightDef[] daylight;
}

Trial trialIn(string root)
{
    auto rows = load!Trial(root, ["data/trial/rules", "data/trial/look", "data/trial/map"]);
    if (rows.daylight.length != 1 || rows.bodies.length == 0 || rows.scenery.length == 0)
        throw new Exception("incomplete trial");
    return rows;
}

FileSource trialFiles(string root)
{
    import std.file : dirEntries, read, SpanMode;
    import std.path : baseName, buildPath;

    immutable(ubyte)[][string] files;
    foreach (entry; dirEntries(buildPath(root, "data/trial/files"), SpanMode.shallow))
        if (entry.isFile)
            files[baseName(entry.name)] = cast(immutable(ubyte)[]) read(entry.name);
    return new MemorySource(files);
}

private Fill matte(Renderer renderer, string path, const Mesh mesh, ubyte grey)
{
    const id = AssetId.of(path ~ " matte");
    renderer.add(id, TextureData(PixelFormat.rgba8, 1, 1, [[grey, grey, grey, ubyte(255)]]), false, false);
    renderer.add(AssetId.of(path), mesh.model, [id]);
    return Fill(TextureSlot.other, id);
}

Place court(Renderer renderer, FileSource files, CollisionMap collision, const SceneryDef[] rows)
{
    Place place;
    place.collision = collision;
    Fill[string] fills;
    foreach (ref row; rows)
    {
        if (row.mesh !in fills)
            fills[row.mesh] = matte(renderer, row.mesh, readMesh(files.read(row.mesh)), row.grey);
        const turn = Quat.around(Vec3(0, 0, 1), row.turn * (PI / 180));
        foreach (x; 0 .. row.columns)
            foreach (y; 0 .. row.rows)
            {
                const position = row.origin + Vec3(x * row.across, y * row.along, 0);
                Instance piece = {model: AssetId.of(row.mesh), place: Mat4.transform(position, turn, row.scale), fills: [fills[row.mesh]]};
                place.instances ~= piece;
            }
    }
    return place;
}

Fighter* loadBody(Renderer renderer, FileSource files, const MotionDef[] motions, const ref BodyDef def)
{
    auto mesh = readMesh(files.read(def.mesh));
    auto fighter = new Fighter;
    fighter.model = AssetId.of(def.mesh);
    fighter.fills = [matte(renderer, def.mesh, mesh, def.grey)];
    fighter.weapons[] = noWeapon;
    fighter.bones = mesh.bones;
    fighter.motions = MotionSet(motions, mesh.clips);
    fighter.eyes = def.eyes;
    fighter.circle = def.circle;
    return fighter;
}

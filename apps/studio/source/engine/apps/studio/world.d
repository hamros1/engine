/// Loads a map and a fighter from the developer's own WoW files, for the renderer and for the rules of movement.
module engine.apps.studio.world;

import engine.assets.animation : Bone, Clip;
import engine.assets.files : FileSource;
import engine.assets.model : Attachment, Model, Part, TextureSlot, TextureUse, Vertex;
import engine.assets.terrain : cellTriangles, TerrainTile;
import engine.assets.texture : PixelFormat, TextureData;
import engine.client.view.marks : circleRadius;
import engine.client.view.motions : MotionDef, MotionSet;
import engine.client.sounds : SoundingBody;
import engine.client.view.stage : Look;
import engine.core.math : cross, Mat4, normalized, Quat, Vec3;
import engine.apps.studio.tables : OutfitDef;
import engine.formats.armour : Outfit, Point, Slot, Wardrobe;
import engine.formats.body_ : Looks, readBody;
import engine.formats.dbc : Dbc;
import engine.formats.light : lightAt, noon;
import engine.formats.map : readMap, readModel, WholeMap;
import engine.formats.motion : clipPathOf, readBones, readClips;
import engine.game.collision : CollisionMap, Triangle;
import engine.game.defs : Hand;
import engine.render.renderer : Renderer;
import engine.scene.frame : AssetId, Fill, Instance, Sky;
import std.algorithm : canFind, map;
import std.array : array;
import std.conv : text;

/// The same picture can be wanted with and without repeating, so that is part of its name.
private AssetId pictureId(string path, bool repeatU, bool repeatV)
{
    return AssetId.of(path ~ (repeatU ? "|u" : "|") ~ (repeatV ? "v" : ""));
}

private void addModel(Renderer renderer, string path, const Model model, const TextureData[string] textures)
{
    AssetId[] pictures;
    foreach (use; model.textures)
    {
        const id = pictureId(use.path, use.repeatU, use.repeatV);
        pictures ~= id;
        if (auto data = use.path in textures)
            renderer.add(id, *data, use.repeatU, use.repeatV);
    }
    renderer.add(AssetId.of(path), model, pictures);
}

struct Place
{
    Instance[] instances;
    CollisionMap collision;
}

/// Draw the actual collision surface of a development map, including both sides of walls.
Place showCollision(Renderer renderer, CollisionMap map)
{
    Model model;
    foreach (ref triangle; map.surface)
    {
        const normal = normalized(cross(triangle.b - triangle.a, triangle.c - triangle.a));
        foreach (p; [triangle.a, triangle.b, triangle.c])
        {
            model.indices ~= cast(uint) model.vertices.length;
            model.vertices ~= Vertex(p, normal);
        }
    }
    Part part = {indexCount: cast(uint) model.indices.length};
    part.material.twoSided = true;
    model.parts = [part];
    model.textures = [TextureUse(TextureSlot.other)];
    const grey = AssetId.of("collision grey"), surface = AssetId.of("collision surface");
    // Ours, a single matte material for inspecting collision.
    renderer.add(grey, TextureData(PixelFormat.rgba8, 1, 1, [cast(ubyte[])[160, 160, 160, 255]]), false, false);
    renderer.add(surface, model, [grey]);
    Instance ground = {model: surface, place: Mat4.transform(Vec3.init), fills: [Fill(TextureSlot.other, grey)]};
    return Place([ground], map);
}

Place loadPlace(Renderer renderer, FileSource files, string name)
{
    const whole = readMap(files, name);
    foreach (path, ref model; whole.models)
        addModel(renderer, path, model, whole.textures);
    foreach (tile; whole.tiles)
        foreach (path; tile.textures)
            renderer.add(pictureId(path, true, true), whole.textures[path], true, true);
    renderer.setGround(whole.tiles, path => pictureId(path, true, true));
    Place place;
    foreach (placement; whole.placements)
    {
        Instance instance = {model: AssetId.of(placement.path), place: placement.place};
        place.instances ~= instance;
    }
    place.collision = new CollisionMap(solidOf(whole), []);
    return place;
}

/// Ground, buildings and props, as far as they block the way. Water is left out.
package Triangle[] solidOf(const ref WholeMap whole)
{
    Triangle[] triangles;
    foreach (placement; whole.placements)
    {
        const solid = whole.models[placement.path].solid;
        for (size_t i = 0; i < solid.length; i += 3)
            triangles ~= Triangle(placement.place.transformPoint(solid[i]), placement.place.transformPoint(solid[i + 1]),
                placement.place.transformPoint(solid[i + 2]));
    }
    foreach (tile; whole.tiles)
        foreach (ref chunk; tile.chunks)
            if (chunk.layers.length > 0)
                foreach (row; 0 .. 8)
                    foreach (column; 0 .. 8)
                        if (!chunk.isHole(row, column))
                        {
                            const corners = cellTriangles(row, column);
                            foreach (i; 0 .. 4)
                                triangles ~= Triangle(chunk.point(corners[i * 3]), chunk.point(corners[i * 3 + 1]),
                                    chunk.point(corners[i * 3 + 2]));
                        }
    return triangles;
}

/// Both arenas have no light of their own, so they get the first set of the world's, number 12, at noon.
Sky skyOf(FileSource files)
{
    const colours = Dbc(files.read("dbfilesclient/lightintband.dbc")), numbers = Dbc(files.read("dbfilesclient/lightfloatband.dbc"));
    const light = lightAt(colours, numbers, 12, noon);
    return Sky(light.towardsSun, light.sun, light.ambient, light.sky, light.fogStart, light.fogEnd);
}

/// A body that can move, with what it wears and holds.
struct Fighter
{
    package AssetId model;
    private const(ushort)[] shapes;
    package const(Fill)[] fills;
    package const(Attachment)[] attachments;
    private Instance[] attached;    /// their places are not used
    private uint[] points;          /// where each of them is, as an attachment
    const(Bone)[] bones;
    MotionSet motions;
    package uint[Hand.max + 1] weapons;
    private uint armour;            /// WoW's number for the material on the chest
    float eyes = 0;                 /// the height that the camera looks from
    float circle = 0;               /// the radius of the circle under it

    package void attach(uint point, Instance item)
    {
        points ~= point;
        attached ~= item;
    }

    bool holds(Point hand) const
    {
        return points.canFind(hand);
    }

    Look look() const return
    {
        Look result = {bones: bones, motions: &motions, weapons: weapons};
        result.holds = [holds(Point.rightHand), holds(Point.leftHand)];
        return result;
    }

    SoundingBody sounding() const
    {
        return SoundingBody(weapons, armour);
    }

    /// Where its name belongs, over the head: WoW's point 18, which follows the bones.
    Vec3 nameAt(Vec3 feet, float hips, const(Mat4)[] matrices) const
    {
        foreach (ref point; attachments)
            if (point.id == 18)
                return (Mat4.transform(feet, Quat.around(Vec3(0, 0, 1), hips)) * matrices[point.bone]).transformPoint(point.position);
        return feet + Vec3(0, 0, eyes + 0.4f);
    }

    /// The body and what hangs on it, standing there with these bones.
    Instance[] instances(Vec3 feet, float hips, const(Mat4)[] matrices) const
    {
        const place = Mat4.transform(feet, Quat.around(Vec3(0, 0, 1), hips));
        Instance body_ = {model: model, place: place, shapes: shapes, fills: fills, bones: matrices};
        Instance[] all = [body_];
        foreach (i, ref thing; attached)
            foreach (ref point; attachments)
                if (point.id == points[i])
                {
                    Instance one = {model: thing.model, fills: thing.fills};
                    one.place = place * matrices[point.bone] * Mat4.transform(point.position);
                    all ~= one;
                }
        return all;
    }
}

/// A human who wears that outfit, or nothing when there is no such.
Fighter loadFighter(Renderer renderer, FileSource files, const MotionDef[] defs, const OutfitDef[] outfits, string outfitName)
{
    Outfit outfit;
    const wardrobe = Wardrobe(files);
    foreach (def; outfits)
        if (def.outfit == outfitName)
            outfit[def.slot] = wardrobe[def.item];

    enum path = "character/human/male/humanmale.m2";
    const Looks looks = {race: 1, sex: 0, skin: 0, face: 1, hairStyle: 4, hairColour: 3, beard: 0};
    auto body_ = readBody(files, looks, outfit);
    const model = readModel(files, path);
    addModel(renderer, path, model, null);

    Fill filled(TextureSlot slot, const TextureData picture, string name, bool repeat)
    {
        const id = AssetId.of(outfitName ~ " " ~ name);
        renderer.add(id, picture, repeat, repeat);
        return Fill(slot, id);
    }
    const file = files.read(path);
    const clips = readClips(file, defs.map!(def => uint(def.clip)).array,
        (number, variation) => files.read(clipPathOf(path, number, variation)));

    Fighter fighter;
    fighter.model = AssetId.of(path);
    fighter.shapes = body_.shapes;
    auto fills = [filled(TextureSlot.body_, body_.skin, "skin", false), filled(TextureSlot.hair, body_.hair, "hair", true)];
    if (body_.cape.levels.length)
        fills ~= filled(TextureSlot.item, body_.cape, "cape", false);
    fighter.fills = fills;
    fighter.attachments = model.attachments;
    fighter.bones = readBones(file);
    foreach (point; model.attachments)
        if (point.id == 17)             // WoW's point for the breath, at the mouth. The rest is WoW's too
            fighter.eyes = point.position.z + 0.0972f;
    fighter.circle = circleOf(files, path);
    fighter.motions = MotionSet(defs, clips);
    fighter.weapons = [outfit[Slot.mainHand].weapon, outfit[Slot.offHand].weapon];
    fighter.armour = outfit[Slot.chest].material;
    foreach (i, ref thing; body_.attached)
    {
        const name = text(outfitName, " thing ", i);
        TextureData[string] own;
        foreach (use; thing.model.textures)
            if (use.slot == TextureSlot.file && use.path != "" && use.path !in own)
                own[use.path] = readPicture(files, use.path);
        addModel(renderer, name, thing.model, own);
        Instance one = {model: AssetId.of(name), fills: [filled(TextureSlot.item, thing.picture, text("picture ", i), true)]};
        fighter.attach(thing.point, one);
    }
    return fighter;
}

/// From the box that CreatureModelData gives the model.
private float circleOf(FileSource files, string path)
{
    import std.path : stripExtension;
    import std.string : replace, toLower;

    const table = Dbc(files.read("dbfilesclient/creaturemodeldata.dbc"));
    foreach (row; 0 .. table.rows)
        if (table.text(row, 2).toLower.replace("\\", "/").stripExtension == path.stripExtension)
            return circleRadius(table.get!float(row, 20) - table.get!float(row, 17), table.get!float(row, 21) - table.get!float(row, 18), 1);
    throw new Exception("CreatureModelData has no row for " ~ path);
}

private TextureData readPicture(FileSource files, string path)
{
    import engine.formats.blp : readBlp;

    return readBlp(files.read(path));
}

unittest // running from the middle of Nagrand Arena in every direction: nobody gets through a wall or falls through the floor
{
    import engine.core.flags : Flags;
    import engine.core.math : length;
    import engine.assets.content : Content;
    import engine.formats.client : clientFiles;
    import engine.game.control : Button, MoveInput, OwnState, predict;
    import engine.game.defs : MovementDef;
    import engine.game.unit : Medium;
    import engine.platform.files : localSetting, OpenFile;
    import std.math : PI;
    import std.stdio : writeln;

    static struct Movement
    {
        MovementDef[] movement;
    }
    const folder = localSetting("../..", "wow");
    if (folder == "")
    {
        writeln("SKIPPED: walking through Nagrand Arena needs the client's folder in local/wow.txt");
        return;
    }
    const whole = readMap(clientFiles(name => &new OpenFile(folder ~ "/" ~ name).readAt), "pvpzone05");
    const solid = new CollisionMap(solidOf(whole), []);
    const rules = Content.named("../..").load!Movement.movement[0];
    const centre = Vec3(4055, 2921, 14);
    foreach (direction; 0 .. 32)
    {
        OwnState state;
        state.body_.position = centre;
        float lowest = float.infinity, farthest = 0;
        foreach (step; 0 .. 60 * 15)
        {
            const facing = direction * 2 * PI / 32;
            predict(solid, rules, state, MoveInput(step + 1, Flags!Button(Button.forward), facing));
            lowest = state.body_.position.z < lowest ? state.body_.position.z : lowest;
            const off = length(state.body_.position - centre);
            farthest = off > farthest ? off : farthest;
        }
        // the gates' passages end 68 yards out, and the floor there is the lowest, at 11
        assert(farthest > 25 && farthest < 70 && lowest > 10.9 && state.body_.medium == Medium.ground);
    }
}

/// Loads a map and a fighter from the developer's own WoW files, for the renderer and for the rules of movement.
module engine.apps.studio.world;

import engine.assets.animation : Bone, Clip;
import engine.assets.files : FileSource;
import engine.assets.model : Attachment, Model, TextureSlot;
import engine.assets.terrain : cellTriangles, TerrainTile;
import engine.assets.texture : TextureData;
import engine.client.view.motions : MotionSet, MotionTables;
import engine.core.math : Mat4, Quat, Vec3;
import engine.core.tabletext : loadTables;
import engine.formats.body_ : Body, Looks, readBody;
import engine.formats.dbc : Dbc;
import engine.formats.held : readHeld;
import engine.formats.light : lightAt, noon;
import engine.formats.map : readMap, readModel, WholeMap;
import engine.formats.motion : clipPathOf, readBones, readClips;
import engine.game.collision : CollisionMap, Triangle;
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
private Triangle[] solidOf(const ref WholeMap whole)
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

/// A body that can move, with something in its hands.
struct Fighter
{
    private AssetId model;
    private const(ushort)[] shapes;
    private const(Fill)[] fills;
    private const(Attachment)[] attachments;
    private Instance[] held;        /// their places are not used
    private uint[] hands;           /// where each of them is, as an attachment
    const(Bone)[] bones;
    MotionSet motions;

    bool holds(uint hand) const
    {
        return hands.canFind(hand);
    }

    /// The body and what it holds, standing there with these bones.
    Instance[] instances(Vec3 feet, float hips, const(Mat4)[] matrices) const
    {
        const place = Mat4.transform(feet, Quat.around(Vec3(0, 0, 1), hips));
        Instance body_ = {model: model, place: place, shapes: shapes, fills: fills, bones: matrices};
        Instance[] all = [body_];
        foreach (i, ref thing; held)
            foreach (ref point; attachments)
                if (point.id == hands[i])
                {
                    Instance one = {model: thing.model, fills: thing.fills};
                    one.place = place * matrices[point.bone] * Mat4.transform(point.position);
                    all ~= one;
                }
        return all;
    }
}

/// WoW's numbers for the points where things are held.
enum uint rightHand = 1, leftHand = 2;

/// A human with WoW's item of that number in the right hand and another in the left. 0 for an empty hand.
Fighter loadFighter(Renderer renderer, FileSource files, string root, uint right, uint left)
{
    import engine.platform.files : readTextFile;
    import std.path : buildPath;

    enum path = "character/human/male/humanmale.m2";
    const Looks looks = {race: 1, sex: 0, skin: 0, face: 1, hairStyle: 4, hairColour: 3, beard: 0};
    const body_ = readBody(files, looks);
    const model = readModel(files, path);
    addModel(renderer, path, model, null);
    renderer.add(AssetId.of("skin"), body_.skin, false, false);
    renderer.add(AssetId.of("hair"), body_.hair, true, true);

    const file = files.read(path);
    const defs = loadTables!MotionTables(["motions": readTextFile(buildPath(root, "data/look/motions.txt"))]).motions;
    const clips = readClips(file, defs.map!(def => uint(def.clip)).array,
        (number, variation) => files.read(clipPathOf(path, number, variation)));

    Fighter fighter;
    fighter.model = AssetId.of(path);
    fighter.shapes = body_.shapes;
    fighter.fills = [Fill(TextureSlot.body_, AssetId.of("skin")), Fill(TextureSlot.hair, AssetId.of("hair"))];
    fighter.attachments = model.attachments;
    fighter.bones = readBones(file);
    fighter.motions = MotionSet(defs, clips);
    foreach (i, item; [right, left])
        if (item)
        {
            const thing = readHeld(files, item);
            const name = text("item ", item);
            TextureData[string] own;
            foreach (use; thing.model.textures)
                if (use.slot == TextureSlot.file && use.path != "" && use.path !in own)
                    own[use.path] = readPicture(files, use.path);
            addModel(renderer, name, thing.model, own);
            renderer.add(AssetId.of(name ~ " picture"), thing.picture, true, true);
            Instance one = {model: AssetId.of(name), fills: [Fill(TextureSlot.item, AssetId.of(name ~ " picture"))]};
            fighter.held ~= one;
            fighter.hands ~= i == 0 ? rightHand : leftHand;
        }
    return fighter;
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
    import engine.formats.client : clientFiles;
    import engine.game.control : Button, MoveInput, OwnState, predict;
    import engine.game.defs : MovementDef;
    import engine.game.unit : Medium;
    import engine.platform.files : localSetting, OpenFile, readTextFile;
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
    const rules = loadTables!Movement(["movement": readTextFile("../../data/baseline/movement.txt")]).movement[0];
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

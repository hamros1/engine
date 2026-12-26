/// Bodies, places and daylight as rows, with meshes of our own format.
module engine.apps.studio.scenery;

import engine.client.view.bodies : BodyChange, BodyChangeDef;
import engine.client.view.bodycut : cut, wholeBody;
import engine.client.view.clothing : ClothesDef, ClothesSignDef, coloursOf, dyesOf;
import engine.client.view.drift : DriftDef;
import engine.client.view.fighter : Fighter;
import engine.apps.studio.raising : raise;
import engine.apps.studio.shapes : PieceDef, ThingDef;
import engine.apps.studio.world : Place;
import engine.assets.cooked : Mesh, Meshes, readMesh;
import engine.assets.dyeing : dyedLines;
import engine.assets.files : FileSource;
import engine.assets.model : TextureSlot;
import engine.assets.texture : PixelFormat, TextureData;
import engine.client.view.motions : ClassMotionDef, Motion, MotionDef, MotionSet;
import engine.client.view.shadows : ShadowBody, ShadowDef;
import engine.client.view.stage : noWeapon;
import engine.client.view.bulk : Bulk, bulkOf, isGround;
import engine.core.math : Mat4, normalized, Quat, Vec3, Vec4;
import engine.core.table : Key, MaxLength, Numbered, Optional, Ref, Table;
import engine.formats.armour : Point;
import engine.game.collision : CollisionMap;
import engine.game.defs : ClassDef, ClassId, Hand;
import engine.game.forging : ForgeColourDef;
import engine.game.looks : LookDef, LookId;
import engine.render.renderer : Renderer;
import engine.scene.frame : AssetId, Fill, Instance, Sky;
import std.algorithm : any, map;
import std.array : array;
import std.conv : text;
import std.math : PI;

@Table("bodies") struct BodyDef
{
    @Key @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    @Optional @Ref!LookDef LookId look;     /// of somebody with a body of their own, who fights as this class
    Motion stance;                          /// theirs. Without one they stand at ease until they attack
    @MaxLength(80) string mesh;
    float eyes = 0, circle = 0;
    float size = 1;                 /// of the whole body, against its mesh. A picture, like everything here
    Vec3 colour;                    /// of a mesh that brings none of its own
}

@Table("held_items") struct HeldItemDef
{
    @Key @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    Hand hand;
    @MaxLength(80) string mesh;
    uint kind;                 /// WoW weapon subclass, as in weapon_motions
    bool forearm;              /// ours: it grows out of the arm. The mesh runs along +X, from the elbow to the hand and on
    Vec3 colour;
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
    float ink = 0;              /// as in Sky
    bool night;                 /// as in Sky
    Vec3 moonrise;              /// as in Sky
    Vec3 lamps;                 /// the colour of the light of every lamp

    Sky sky() const
    {
        import engine.core.math : lerp;

        Sky result = {towardsSun: normalized(direction), sun: sun, ambient: ambient, fogStart: fogStart, fogEnd: fogEnd, ink: ink, night: night, moonrise: moonrise, lampLight: lamps};
        foreach (i, ref band; result.bands)
            band = lerp(zenith, horizon, float(i) / (result.bands.length - 1));
        return result;
    }
}

/// A set that uses the developer's WoW files has no rows in these.
struct SceneryTables
{
    ClassDef[] classes;         /// this and the next only because the others name their rows
    LookDef[] looks;
    BodyDef[] bodies;
    HeldItemDef[] heldItems;
    ClassMotionDef[] classMotions;
    SceneryDef[] scenery;
    DaylightDef[] daylight;
    PieceDef[] pieces;
    ThingDef[] things;
    DriftDef[] drift;
}

/// What stands in one place. What each thing is built from is the same in every place, long, and read once.
struct PlaceTables
{
    SceneryDef[] scenery;
    DaylightDef[] daylight;
    ThingDef[] things;
    DriftDef[] drift;
}

/// In the colours that the mesh brings, or else in the one of its row.
private Fill matte(Renderer renderer, string path, const Mesh mesh, Vec3 colour)
{
    const own = mesh.colours.levels.length > 0;
    const id = AssetId.of(own ? coloursOf(path) : text(path, " ", colour));
    if (!renderer)
        return Fill(TextureSlot.other, id);
    static ubyte part(float share) { return cast(ubyte)(share * 255 + 0.5f); }
    renderer.add(id, own ? mesh.colours : TextureData(PixelFormat.rgba8, 1, 1,
        [[part(colour.x), part(colour.y), part(colour.z), ubyte(255)]]), false, false);
    if (!renderer.holds(AssetId.of(path)))
        renderer.add(AssetId.of(path), mesh.model, [id]);
    return Fill(TextureSlot.other, id);
}

/// The meshes of one row, where they stand.
Instance[] placed(const ref SceneryDef row, const ref Bulk bulk)
{
    Instance[] all;
    const turn = Quat.around(Vec3(0, 0, 1), row.turn * (PI / 180));
    foreach (x; 0 .. row.columns)
        foreach (y; 0 .. row.rows)
        {
            const position = row.origin + Vec3(x * row.across, y * row.along, 0);
            Instance one = {model: AssetId.of(row.mesh), place: Mat4.transform(position, turn, row.scale)};
            one.givesWay = !isGround(bulk, one.place);
            all ~= one;
        }
    return all;
}

/// What stands in a place, and its measures. Without a renderer nothing of it can be drawn, and everything else is the same: so tests have what the game has.
Place placeOf(Renderer renderer, FileSource files, const CollisionMap collision, const PlaceTables scene, const PieceDef[] pieces)
{
    Place place;
    place.collision = collision;
    Fill[string] fills;
    foreach (ref row; scene.scenery)
    {
        if (row.mesh !in fills)
        {
            const mesh = readMesh(files.read(row.mesh));
            fills[row.mesh] = matte(renderer, row.mesh, mesh, Vec3(1, 1, 1) * (row.grey / 255f));
            place.bulks[AssetId.of(row.mesh)] = bulkOf(mesh.model);
        }
        foreach (piece; placed(row, place.bulks[AssetId.of(row.mesh)]))
        {
            piece.fills = [fills[row.mesh]];
            place.instances ~= piece;
        }
    }
    const(Vec4)[] lamps;
    place.instances ~= raise(renderer, pieces, scene.things, lamps, place.bulks);
    if (scene.daylight.length)
        place.sky = scene.daylight[0].sky;
    place.sky.lamps = lamps;
    place.drift = scene.drift;
    return place;
}

/// The clothes that anybody can put on. Each moves with the bones of whoever wears it.
void loadClothes(Renderer renderer, Meshes meshes, const ClothesDef[] clothes, const ClothesSignDef[] signs, const ForgeColourDef[] dyes, const ref Fighter anybody)
{
    const colours = dyes.map!((ref const row) => row.value).array;
    foreach (path; clothes.map!((ref const row) => row.mesh).array ~ signs.map!((ref const row) => row.mesh).array)
    {
        const mesh = meshes.read(path);
        if (mesh.bones.length != anybody.bones.length || !mesh.colours.levels.length)
            throw new Exception(text(path, " needs colours of its own and the joints of the bodies"));
        matte(renderer, path, mesh, Vec3.init);
        renderer.add(AssetId.of(dyesOf(path)), dyedLines(mesh, colours), false, false);
    }
}

Fighter* loadBody(Renderer renderer, Meshes meshes, const MotionDef[] motions, const ref BodyDef def,
    const HeldItemDef[] items, const BodyChangeDef[] changes, const ClassMotionDef[] own)
{
    return assemble(meshes, motions, def, items, (name, mesh, colour) => matte(renderer, name, mesh, colour), changes, own);
}

/// The bodies that rise behind whoever has earned them. They hold nothing.
ShadowBody[] loadShadows(Renderer renderer, Meshes meshes, const MotionDef[] motions, const ShadowDef[] rows)
{
    ShadowBody[] all;
    foreach (ref row; rows)
    {
        BodyDef def = {mesh: row.mesh, eyes: row.eyes};
        all ~= ShadowBody(row, loadBody(renderer, meshes, motions, def, null, null, null));
    }
    return all;
}

package Fighter* assemble(Meshes meshes, const MotionDef[] motions, const ref BodyDef def,
    const HeldItemDef[] items, scope Fill delegate(string, const Mesh, Vec3) upload, const BodyChangeDef[] changes = null, const ClassMotionDef[] own = null)
{
    auto mesh = meshes.read(def.mesh);
    auto fighter = new Fighter;
    fighter.handPoints = [Point.rightHand, Point.leftHand];
    fighter.model = AssetId.of(def.mesh);
    fighter.attachments = mesh.model.attachments;
    fighter.weapons[] = noWeapon;
    fighter.bones = mesh.bones;
    fighter.fit.measure(fighter.bones, mesh.model, fighter.shapes, fighter.handPoints);
    int[2] hands = [-1, -1];
    foreach (ref at; fighter.attachments)
        foreach (i, point; fighter.handPoints)
            if (at.id == point)
                hands[i] = at.bone;
    if (hands[0] >= 0 && hands[1] >= 0)
    {
        mesh.model.cut(mesh.bones, hands, fighter.fit.knees, fighter.fit.ankles);
        fighter.shapes = [wholeBody];
        fighter.isCut = true;
    }
    fighter.fills = [upload(def.mesh, mesh, def.colour)];
    foreach (ref item; items)
    {
        if (item.class_ != def.class_)
            continue;
        const point = item.hand == Hand.main ? Point.rightHand : Point.leftHand;
        if (fighter.holds(point) || !fighter.attachments.any!(a => a.id == point))
            throw new Exception(text("occupied or missing hand for ", item.mesh));
        auto weapon = meshes.read(item.mesh);
        if (weapon.bones.length || item.kind == noWeapon)
            throw new Exception(text("expected a rigid weapon for ", item.mesh));
        Instance held = {model: AssetId.of(item.mesh), fills: [upload(item.mesh, weapon, item.colour)]};
        fighter.attach(point, held, weapon.model.vertices, item.forearm);
        fighter.weapons[item.hand] = item.kind;
    }
    fighter.motions = MotionSet(motions, mesh.clips);
    foreach (ref row; own)
        if (row.class_ == def.class_ && !def.look)          // people with a body of their own are not played, and move like everybody
            fighter.motions.take(row, meshes.clipsOf(row.mesh, def.mesh, mesh.bones));
    mesh.colours = TextureData.init;        // a change is in the colour of its row, whatever the mesh brings
    foreach (ref row; changes)
        if (row.mesh.length)
            fighter.changes ~= BodyChange(row.spell, row.size, [upload(row.mesh, meshes.read(row.mesh), row.colour)], AssetId.of(row.mesh));
        else
            fighter.changes ~= BodyChange(row.spell, row.size, [upload(def.mesh, mesh, row.colour)]);
    fighter.size = def.size;
    fighter.eyes = def.eyes;
    fighter.circle = def.circle;
    return fighter;
}

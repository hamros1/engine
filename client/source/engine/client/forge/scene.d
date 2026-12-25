/// How the three strikes look: the smith holds the piece on his anvil with the tongs, before his fire, and the hammer is one's own. The piece is the chosen
/// clothes themselves, flat and glowing. Each strike makes them larger, and at the end they lie there black. A picture that takes the whole screen.
module engine.client.forge.scene;

import engine.assets.animation : BoneRole, find;
import engine.client.forge.strikes : Strikes;
import engine.client.ink;
import engine.client.lettering : chance;
import engine.client.titles : drawTitle;
import engine.client.view.bentpose : Bend, bent, Legs;
import engine.client.view.bodypose : BodyPose, sample;
import engine.client.view.clothing : clothed, reachOf, Worn;
import engine.client.view.finishstage : wornBy;
import engine.client.view.motions : Motion;
import engine.client.view.presentation : Presentation;
import engine.core.math : cross, dot, length, lerp, Mat4, normalized, Quat, Vec2, Vec3, Vec4;
import engine.core.table : Key, MaxLength, Numbered, Table;
import engine.game.colouring : Colouring;
import engine.game.itemdefs : ItemPlace;
import engine.game.unit : UnitId;
import engine.scene.flat : DrawList, FlatVertex, Quad;
import engine.scene.frame : AssetId, Frame, Instance;
import std.algorithm : canFind, clamp, filter, max, min;
import std.array : array;
import std.math : asin, atan2, cos, PI, sin;

/// Where somebody forges. Places are in the space of the thing that the anvil belongs to, in yards.
@Table("forge_scenes") struct ForgeSceneDef
{
    @Key @Numbered uint id;
    @MaxLength(24) string thing;            /// that has the anvil. This and the next three are of thing_pieces
    @MaxLength(24) string hides;            /// another one, which is not seen meanwhile: what lies on the anvil otherwise
    @MaxLength(24) string hammer;           /// from the hand along +x, with the head at its end
    @MaxLength(24) string tongs;            /// one yard along +x, from the hand to the piece
    Vec3 anvil;                             /// the middle of its top
    Vec3 along;                             /// the way that the piece lies on it, from its foot to its collar
    float size = 1;                         /// yards from one end of the finished piece to the other, but it is never larger than on a body
    Vec3 eye, sees;                         /// where the camera is, and what it looks at
    float view = 60;                        /// degrees, from corner to corner
    Vec3 stands, looks;                     /// where the smith has his feet, and a place that he looks at
    Motion motion;                          /// how he stands there: this clip,
    uint motionMs;                          /// so far into it
    float nod = 0;                          /// and his head so many degrees further down
    bool left;                              /// the hand that has the tongs
    Vec3 grip;                              /// where one's own hands hold the hammer when it hits
}

/// Whether the strikes have the screen now.
bool isForging(const Presentation shown)
{
    return shown.hud.windows.forge.strikes.isOn;
}

/// Puts it over the picture of the world. Others: what stands there without the people. Where nobody has a forge the world stays, and only the words are seen.
void showForge(ref Frame frame, Presentation shown, UnitId own, const(Instance)[] others, float aspect)
{
    auto forge = shown.hud.windows.forge;
    if (!forge.strikes.isOn)
        return;
    const strikes = &forge.strikes, quiet = shown.hud.unquiet <= 0;
    if (forge.strikes.isNews)
        forge.strikes.flashes = !quiet && shown.visuals.drama.blacken(130);         // never two within three seconds
    const stage = stageOf(shown, others);
    if (!stage.row)
        return;
    const row = stage.row;
    const sky = frame.sky, black = strikes.flashes && strikes.isDone && strikes.age < 0.13f, flash = quiet ? 0 : strikes.flash;
    frame = Frame.init;
    frame.sky = sky;
    frame.black = black;
    frame.lines = flash * 0.9f;
    frame.linesNumber = cast(uint)(strikes.landed * 10 + strikes.age * 12);

    const eye = stage.at(row.eye), sees = stage.at(row.sees), way = normalized(sees - eye);
    const nearer = 0.10f * strikes.landed + 0.10f * flash;
    frame.camera.position = eye + way * nearer + Vec3(0, 0, 0.035f * flash * sin(strikes.age * 95));
    frame.camera.yaw = atan2(way.y, way.x) + 0.012f * flash * sin(strikes.age * 70);
    frame.camera.pitch = asin(way.z);
    frame.camera.fieldOfView = row.view * (PI / 180) * clamp((16 / 9f) / aspect, 1.0f, 1.4f);

    const up = Vec3(0, 0, 1), anvil = stage.at(row.anvil), along = normalized(stage.way(row.along));
    forge.hitAt = anvil + up * 0.1f;
    Instance[] all;
    // the piece
    const place = Colouring.of(forge.colouring).place;
    const piece = lying(shown, own, forge.look, forge.colouring, strikes, anvil + up * 0.05f, along, row.size);
    all ~= piece.parts;
    // whoever holds it
    if (forge.smith)
        all ~= holding(shown, UnitId(forge.smith), stage, piece.half * 0.8f, along, anvil, flash);
    // the hammer. It swings about the hands, which are where they have to be for its head to hit
    if (!strikes.isDone || black)
    {
        const hits = anvil + up * (0.05f + piece.thick), grip = stage.at(row.grip), reach = hits - grip;
        const ahead = normalized(reach), side = normalized(cross(up, ahead)), over = cross(ahead, side);
        const lift = 0.42f * strikes.raised + (quiet || strikes.raised != 1 ? 0 : 0.02f * sin(strikes.age * 3));
        const x = ahead * cos(lift) + over * sin(lift), z = over * cos(lift) - ahead * sin(lift);
        Instance one = {model: AssetId.of("thing " ~ row.hammer), place: basis(x * length(reach), side, z, grip)};
        all ~= one;
    }
    if (strikes.heat > 0)                   // it lights up whoever is near
        frame.sky.lamps = sky.lamps ~ Vec4(anvil.x, anvil.y, anvil.z + 0.35f, 1.4f + 1.2f * strikes.heat);
    foreach (ref one; all)
    {
        one.person = true;
        one.white = black;
    }
    frame.instances = others.filter!(one => !row.hides.length || one.model != AssetId.of("thing " ~ row.hides)).array ~ all;
}

/// The words, the sparks, and black paper torn above and below.
DrawList overForge(Presentation shown, const Mat4 projection, Vec2 window)
{
    FlatVertex[] paint;
    Quad[] pictures;
    const forge = shown.hud.windows.forge;
    const strikes = &forge.strikes;
    const one = window.y / 900, quiet = shown.hud.unquiet <= 0;
    if (strikes.flashes && strikes.isDone && strikes.age < 0.13f)
        return DrawList.init;
    const comes = strikes.landed || quiet ? 1 : min(1, strikes.age / 0.18f);
    const at = sparksAt(shown, projection, window), flash = strikes.flash;
    if (flash > 0 && !quiet)
    {
        const count = 14 + 6 * strikes.landed, out_ = 1 - flash;
        foreach (i; 0 .. count)
        {
            const x = (chance(strikes.landed * 97 + i) - 0.5f) * 2, rise = 60 + 330 * chance(strikes.landed * 53 + i);
            const from = at + Vec2(x * (60 + 560 * out_), -rise * out_ * (1.5f - out_)) * one;
            stroke(paint, from, from + Vec2(x * 60, -34 + 60 * out_) * (one * flash), (5 + 6 * chance(i * 7)) * one * flash, i % 3 ? Vec4(1, 0.72f, 0.22f, 1) : paper);
        }
        star(paint, at, Vec2(190, 112) * (one * flash * flash), 11, 11 + strikes.landed, black);
        star(paint, at, Vec2(162, 90) * (one * flash * flash), 11, 11 + strikes.landed, paper);
    }
    const high = 84 * comes * one;
    foreach (upper; [true, false])
    {
        const box = upper ? Vec4(-60 * one, -80 * one, window.x + 60 * one, high) : Vec4(-60 * one, window.y - high, window.x + 60 * one, window.y + 80 * one);
        Strip(box, 0, 26 * one, upper ? 43 : 91).draw(paint, black);
    }
    const middle = window.x / 2;
    if (strikes.isDone)
        drawTitle(paint, pictures, forge.nameOfPiece, true, null, Vec2(middle, window.y - 190 * one), 62 * one, 91, quiet ? 1 : min(1, strikes.age / 0.35f));
    else if (strikes.raised == 1 || flash > 0)
        write(paint, forge.strikeWords, Vec2(window.x * 0.2f, window.y - 180 * one), 52 * one * (1 + 0.25f * flash), 0, paper, 41 + strikes.landed);
    foreach (i; 0 .. Strikes.most)
    {
        const lit = i < strikes.landed;
        star(paint, Vec2(middle + (i - 1) * 62 * one, window.y - 44 * one), Vec2(22, 22) * (one * (lit && i + 1 == strikes.landed ? 1 + flash : 1)), 7, 5 + cast(uint) i, lit ? Vec4(1, 0.72f, 0.22f, 1) : mixed(black, paper, 0.25f));
    }
    return DrawList(pictures, paint, 0, 0);
}

private:

/// A row and where its thing stands here.
struct ForgeStage
{
    const(ForgeSceneDef)* row;
    Mat4 place;

    Vec3 at(Vec3 inside) const { return place.transformPoint(inside); }
    Vec3 way(Vec3 inside) const { return at(inside) - at(Vec3.init); }
}

/// That of the nearest to whoever forges.
ForgeStage stageOf(const Presentation shown, const Instance[] others)
{
    ForgeStage best;
    float least = float.max;
    const smith = shown.hud.windows.forge.smith;
    if (!smith)
        return best;
    const feet = shown.hud.windows.forge.smithAt;
    foreach (ref row; shown.looks.goods.scenes)
        foreach (ref one; others)
            if (one.model == AssetId.of("thing " ~ row.thing))
            {
                const stage = ForgeStage(&row, one.place), far = length(stage.at(row.stands) - feet);
                if (far < least)
                {
                    least = far;
                    best = stage;
                }
            }
    return best;
}

/// Where the piece is on the screen.
Vec2 sparksAt(Presentation shown, const Mat4 projection, Vec2 window)
{
    const at = shown.hud.windows.forge.hitAt, seen = projection * Vec4(at.x, at.y, at.z, 1);
    return seen.w > 0.1f ? Vec2((seen.x / seen.w + 1) / 2 * window.x, (1 - seen.y / seen.w) / 2 * window.y) : Vec2(window.x / 2, window.y * 0.6f);
}

/// What takes x, y and z to these.
Mat4 basis(Vec3 x, Vec3 y, Vec3 z, Vec3 at)
{
    Mat4 all;
    all.m = [x.x, x.y, x.z, 0, y.x, y.y, y.z, 0, z.x, z.y, z.z, 0, at.x, at.y, at.z, 1];
    return all;
}

struct Lying
{
    Instance[] parts;
    float half = 0, thick = 0;      /// of its length, and how high it is: yards
}

/// The clothes that are forged, as they are on one's own body, but laid on their back and beaten flat. First they are narrow and thick.
Lying lying(Presentation shown, UnitId own, uint look, uint colouring, const Strikes* strikes, Vec3 middle, Vec3 along, float size)
{
    Lying all;
    const fighter = &shown.bodyOf(own);
    auto matrices = new Mat4[fighter.bones.length];     // the body at rest, with its arms away from it: so one sees the sleeves
    const garments = shown.looks.goods.garments, place = Colouring.of(colouring).place;
    const reach = reachOf(place), low = reach[0] * fighter.eyes, high = reach[1] * fighter.eyes;
    const whole = min(1.0f, size / (high - low)), grown = strikes.grown;
    const long_ = whole * (0.55f + 0.45f * grown), wide = whole * (0.40f + 0.60f * grown), thick = lerp(0.34f, 0.10f, grown);
    // what one sees of a mantle is its back
    const up = Vec3(0, 0, 1), out_ = place == ItemPlace.back ? -up : up, across = cross(along, out_);
    const turned = basis(out_ * thick, across * wide, along * long_, middle) * Mat4.transform(Vec3(place == ItemPlace.back ? 0.3f : 0, 0, -(low + high) / 2));   // a mantle hangs behind the body
    all.half = (high - low) / 2 * long_;
    all.thick = 0.16f * thick;
    const heat = strikes.heat;
    foreach (part; clothed(fighter.instances(Vec3.init, 0, matrices, false), *fighter, Worn(garments, [look], colouring ? [colouring] : null)))
    {
        if (!garments.canFind!(one => one.model == part.model))
            continue;
        part.place = turned * part.place;
        part.dyedTo = -float.max;           // black until it is worn
        if (heat > 0)
        {
            const hot = heat > 0.6f ? lerp(Vec3(1, 0.42f, 0.08f), Vec3(1, 0.86f, 0.45f), min(1, (heat - 0.6f) / 0.5f)) : lerp(Vec3(0.12f, 0.02f, 0.04f), Vec3(1, 0.42f, 0.08f), heat / 0.6f);
            part.shade = Vec4(hot.x, hot.y, hot.z, 1);
        }
        all.parts ~= part;
    }
    return all;
}

/// The smith in his own body, and the tongs from his hand to the end of the piece. A strike goes through his arm.
Instance[] holding(Presentation shown, UnitId smith, const ref ForgeStage stage, float half, Vec3 along, Vec3 anvil, float flash)
{
    const row = stage.row, fighter = &shown.bodyOf(smith);
    const clip = &fighter.motions.entries[row.motion].variations[0];
    BodyPose pose;
    sample(*clip, row.motionMs % max(1, clip.length), pose);
    Mat4[] matrices;
    const legs = Legs(fighter.bones);
    Bend bend = {sink: 0.02f + 0.05f * flash, forward: 4 + 5 * flash, nod: row.nod};
    bent(fighter.bones, legs, pose, 0, 0, bend, matrices);
    const feet = stage.at(row.stands), way = stage.at(row.looks) - feet, facing = atan2(way.y, way.x);
    auto parts = clothed(fighter.instances(feet, facing, matrices, false, fighter.size), *fighter, wornBy(shown, smith));
    const finger = fighter.bones.find(row.left ? BoneRole.leftFinger : BoneRole.rightFinger);
    if (finger < 0 || !parts.length)
        return parts;
    const hand = parts[0].place.transformPoint(matrices[finger].transformPoint(fighter.bones[finger].pivot));
    const end = anvil + Vec3(0, 0, 0.06f) + along * (dot(hand - anvil, along) < 0 ? -half : half);
    const reach = end - hand, over = normalized(cross(reach, cross(Vec3(0, 0, 1), reach)));
    Instance tongs = {model: AssetId.of("thing " ~ row.tongs), place: basis(reach, normalized(cross(over, reach)), over, hand)};
    return parts ~ tongs;
}

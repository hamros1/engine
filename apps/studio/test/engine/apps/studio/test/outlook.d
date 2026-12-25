/// How much of the picture is covered by what stands before the player, on every map and from every place where somebody starts.
module engine.apps.studio.test.outlook;

import engine.apps.studio.scenery : placedMeshes = placed, SceneryTables;
import engine.apps.studio.shapes : build, Look, placed;
import engine.assets.content : Content;
import engine.assets.cooked : readMesh;
import engine.client.camera : FollowCamera;
import engine.client.view.thinning : Bulk, bulkOf, freeBefore, isGround, Others, Standing, Thinning;
import engine.core.math : dot, length, Vec3, Vec4;
import engine.game.collision : CollisionMap;
import engine.game.mapdata : buildCollision, MapTables;
import engine.scene.frame : AssetId, Frame, Instance;
import std.algorithm : max, min;
import std.conv : text;
import std.math : PI;

package enum float eyes = 1.9f, aspect = 16 / 9.0f;

package struct Stage
{
    const(Instance)[] instances;
    Bulk[AssetId] bulks;
    const CollisionMap collision;
    Vec3[] places;
    float[] facings;
    string[] names;
}

package Stage stageOf(const Content content, string name)
{
    const place = content.at(name);
    const scene = place.load!SceneryTables;
    const tables = place.load!MapTables;
    Instance[] instances;
    Bulk[AssetId] bulks;
    foreach (ref row; scene.scenery)
    {
        const id = AssetId.of(row.mesh);
        if (id !in bulks)
            bulks[id] = bulkOf(readMesh(content.files.read(row.mesh)).model);
        instances ~= placedMeshes(row, bulks[id]);
    }
    foreach (ref row; scene.things)
    {
        const id = AssetId.of("thing " ~ row.thing);
        if (id !in bulks)
        {
            Look[] looks;
            Vec4[] lamps;
            bulks[id] = bulkOf(build(scene.pieces, row.thing, looks, lamps));
        }
        instances ~= placed(row, bulks[id]);
    }
    Vec3[] places;
    float[] facings;
    string[] names;
    foreach (ref marker; tables.markers)
    {
        places ~= marker.position;
        facings ~= marker.facing * (PI / 180);
        names ~= marker.name;
    }
    return Stage(instances, bulks, buildCollision(tables), places, facings, names);
}

/// Shares of the picture, and of the inner half of its width and height, before the body: covered whole, and by dots. The ground and hills do not count, nor
/// what is lower than half a yard over the feet.
private struct Covered
{
    float whole = 0, dots = 0, innerWhole = 0, innerDots = 0;
}

/// Seen from behind the body, with somebody at each other place within 40 yards: creatures that one fights, or players. 16 by 12 points of the picture.
private Covered covered(const ref Stage stage, size_t at, float yards, float pitch, bool players = false)
{
    const feet = stage.places[at];
    auto camera = FollowCamera(eyes, 2);
    camera.zoom(yards - 20);
    camera.pass(10);
    camera.turn(0, (pitch + 10) * (PI / 180));
    Frame frame;
    frame.camera = camera.place(stage.collision, feet, stage.facings[at], aspect);
    frame.follows = length(frame.camera.position - (feet + Vec3(0, 0, eyes)));
    frame.instances = stage.instances;
    Others others;
    foreach (i, place; stage.places)
        if (i != at && length(place - feet) <= 40)
            (players ? others.players : others.fought) ~= Standing(place, eyes);
    Thinning thinning;
    thinning.show(frame, stage.instances.length, stage.bulks, 10, aspect, others);
    enum wide = 16, high = 12;
    const(Instance)[] left;
    foreach (ref one; frame.instances)
        if (one.thin < 1 && !isGround(stage.bulks[one.model], one.place))
            left ~= one;
    const low = feet.z + 0.5f;
    Covered share;
    foreach (column; 0 .. wide)
        foreach (row; 0 .. high)
        {
            const eye = frame.camera.position;
            const way = frame.camera.towards((column + 0.5f) / wide * 2 - 1, (row + 0.5f) / high * 2 - 1, aspect);
            const ahead = way * (1 / dot(way, frame.camera.forward));
            const most = ahead.z < 0 ? min(frame.follows - 1, (low - eye.z) / ahead.z) : frame.follows - 1;
            if (most <= frame.clear)
                continue;
            bool whole, dots;
            foreach (ref one; left)
                if ((one.thin == 0 ? !whole : !dots) && freeBefore(eye + ahead * frame.clear, eye + ahead * most, stage.bulks[one.model], one.place) <= 1)
                    (one.thin == 0 ? whole : dots) = true;
            const inner = column >= wide / 4 && column < wide * 3 / 4 && row >= high / 4 && row < high * 3 / 4;
            enum float each = 1.0f / (wide * high);
            share.whole += whole * each;
            share.dots += (dots && !whole) * each;
            share.innerWhole += (inner && whole) * each * 4;
            share.innerDots += (inner && dots && !whole) * each * 4;
        }
    return share;
}

/// As much as now, rounded up. From 9 and 20 yards one fights, so there it is little. Ours.
private void check(const Covered share, int yards, string where)
{
    const whole = yards <= 20 ? 0.35f : yards <= 32 ? 0.42f : 0.68f, inner = yards <= 20 ? 0.2f : yards <= 32 ? 0.32f : 0.45f;
    assert(share.whole <= whole && share.innerWhole <= inner, text(where, " from ", yards, " yards is covered: ", share));
    assert(yards > 20 || share.innerDots <= (yards == 9 ? 0.3f : 0.45f), text(where, " from ", yards, " yards is dotted: ", share));
}

/// With a player at every other place more stays: whatever one of them may hide behind. As much as now, rounded up. Ours.
private void checkHiding(const Covered share, int yards, string where)
{
    const whole = yards <= 20 ? 0.45f : 0.68f, inner = yards <= 20 ? 0.45f : yards <= 32 ? 0.6f : 0.72f;
    assert(share.whole <= whole && share.innerWhole <= inner, text(where, " from ", yards, " yards, with players, is covered: ", share));
}

unittest // Nowhere does what stands there cover much of the picture before the body
{
    bool[string] seen;
    foreach (set; ["free", "wow"])
    {
        const content = Content.named("../..", set);
        foreach (name; content.mapNames)
        {
            if (name in seen)
                continue;
            seen[name] = true;
            const stage = stageOf(content, name);
            foreach (at; 0 .. stage.places.length)
                foreach (yards; [9, 20, 32, 50])
                    foreach (pitch; [-10, -30])
                    {
                        check(covered(stage, at, yards, pitch), yards, text(name, " at ", stage.names[at]));
                        checkHiding(covered(stage, at, yards, pitch, true), yards, text(name, " at ", stage.names[at]));
                    }
        }
    }
}

unittest // Under the eaves of the empty shrine, and on the bridge of the village, a player saw next to nothing
{
    const content = Content.named("../..", "free");
    auto shrine = stageOf(content, "empty_shrine");
    shrine.places ~= Vec3(7.6f, 0, 0);
    shrine.facings ~= PI;
    const under = covered(shrine, shrine.places.length - 1, 20, -10.5f);
    assert(under.whole == 0 && under.dots == 0, text(under));
    auto village = stageOf(content, "tomoshibi");
    village.places ~= Vec3(-10, 0, 0.5f);
    village.facings ~= 0;
    foreach (yards; [14, 20])
    {
        const bridge = covered(village, village.places.length - 1, yards, -10);
        assert(bridge.innerWhole <= 0.2f && bridge.innerDots <= 0.05f, text(yards, bridge));
    }
}

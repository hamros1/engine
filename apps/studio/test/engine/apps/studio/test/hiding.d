/// Whom one sees behind a pillar: a creature, and no player.
module engine.apps.studio.test.hiding;

import engine.apps.studio.scenery : placeOf, PlaceTables, SceneryTables;
import engine.apps.studio.screen : hudOf;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.outlook : aspect, eyes, Stage, stageOf;
import engine.apps.studio.test.tooltips : testFonts;
import engine.apps.studio.workshop : Workshop;
import engine.apps.studio.world : Place;
import engine.assets.content : Content;
import engine.client.builder.rows : BuildRows;
import engine.client.camera : FollowCamera;
import engine.client.view.bulk : freeBefore, isGround;
import engine.client.view.thinning : Others, Standing, Thinning;
import engine.core.math : dot, length, Vec3;
import engine.core.placing : NumberedPiece, Piece, Placing;
import engine.game.builtmap : BuiltMap;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.world : World;
import engine.scene.effects : Triangles;
import engine.scene.frame : AssetId, Camera, Frame, frontOf, levelOf;
import std.algorithm : max;
import std.conv : text;
import std.math : abs, atan2, cos, PI, sin;

/// How many of nine points of somebody one sees: eyes, middle and shins, and beside them. Lens: as it is, or as if everything close before the camera were drawn.
package struct Seen
{
    int now, bare;
    bool inPicture;
    bool core = true;           /// the head and the middle, between the shoulders
}

package Frame frameOf(const ref Stage stage, Vec3 own, float facing, float yards, float pitch, Standing who, bool creature, Thinning* used = null)
{
    auto camera = FollowCamera(eyes, 2);
    camera.zoom(yards - 20);
    camera.pass(10);
    camera.turn(0, (pitch + 10) * (PI / 180));
    Frame frame;
    frame.camera = camera.place(stage.collision, own, facing, aspect);
    frame.follows = length(frame.camera.position - (own + Vec3(0, 0, eyes)));
    frame.instances = stage.instances;
    Others others = {feet: own, map: stage.collision, step: 1};     // the step of movement.txt
    (creature ? others.fought : others.players) ~= who;
    Thinning thinning;
    thinning.show(frame, stage.instances.length, stage.bulks, 10, aspect, others);
    if (used)
        *used = thinning;
    return frame;
}

package Seen seen(const ref Stage stage, Vec3 own, float facing, float yards, float pitch, Standing who, bool creature)
{
    const frame = frameOf(stage, own, facing, yards, pitch, who, creature);
    const eye = frame.camera.position, level = levelOf(frame.camera);
    Seen all;
    foreach (high; [1, 0.5f, 0.15f])
        foreach (wide; [-0.4f, 0, 0.4f])
        {
            const to = who.feet + Vec3(0, 0, who.eyes * high) + frame.camera.right * wide, way = to - eye;
            const ahead = dot(way, frame.camera.forward);
            const edge = frame.camera.towards(1, 1, aspect), deep = dot(edge, frame.camera.forward);
            all.inPicture = all.inPicture || ahead > 0 && abs(dot(way, frame.camera.right)) / ahead < dot(edge, frame.camera.right) / deep
                && abs(dot(way, frame.camera.up)) / ahead < dot(edge, frame.camera.up) / deep;
            bool now, bare;
            foreach (ref one; frame.instances)
            {
                const free = freeBefore(eye, to, stage.bulks[one.model], one.place);
                if (free > 1)
                    continue;
                if (one.thin == 0)
                    bare = true;
                float part = one.givesWay && ahead > 0 ? frame.clear / ahead : 0;
                if (one.onlyBehind)             // of a ledge only what is behind the back goes
                    part = max(part, (frontOf(frame) - dot(eye, level)) / max(dot(way, level), 1e-3f));
                if ((one.thin == 0 || one.onlyBehind) && part < 1 && freeBefore(eye + way * part, to, stage.bulks[one.model], one.place) <= 1)
                    now = true;
            }
            all.now += !now;
            all.core = all.core && !(now && wide == 0 && high > 0.4f);
            all.bare += !bare;
        }
    return all;
}

/// A pillar, by its middle and how far it reaches.
private struct Pillar { string map; Vec3 middle; float wide; }
private enum Pillar[] pillars = [Pillar("court", Vec3(-6, 6, 0), 1.5f), Pillar("old_crossing", Vec3(-9, 9, 0), 1.25f)];

unittest // An enemy behind a pillar stays hidden from whoever stands 8 yards before it, from every distance. Narai is seen there, and one's own body behind it as well
{
    const content = Content.named("../..", "free");
    foreach (pillar; pillars)
    {
        const stage = stageOf(content, pillar.map);
        const before = pillar.middle - Vec3(8, 0, 0), behind = pillar.middle + Vec3(pillar.wide + 0.6f, 0, 0);
        foreach (yards; [9, 20, 32, 50])
        {
            const player = seen(stage, before, 0, yards, -10, Standing(behind, eyes), false);
            const narai = seen(stage, before, 0, yards, -10, Standing(behind + Vec3(1, 0, 0), 1.8f * 2.4f), true);
            const both = seen(stage, behind, 0, yards, -10, Standing(behind + Vec3(1, 0, 0), eyes), false);
            assert(player.inPicture && player.now == 0, text(pillar.map, " from ", yards, ": ", player));
            assert(narai.inPicture && narai.now == 9, text(pillar.map, " from ", yards, ": ", narai));
            assert(both.now == 9, text(pillar.map, " from ", yards, ": ", both));
        }
    }
}

unittest // What is close before the camera is not drawn, also when somebody hides behind it. It shows nobody whom one could not see from the same place by looking around
{
    const content = Content.named("../..", "free");
    size_t only, views;
    foreach (pillar; pillars)
    {
        const stage = stageOf(content, pillar.map);
        foreach (round; 0 .. 6)
        {
            const way = Vec3(cos(round * PI / 3), sin(round * PI / 3), 0);
            const own = pillar.middle + way * 4, hidden = Standing(pillar.middle - way * (pillar.wide + 0.6f), eyes);
            bool plain, close;
            foreach (yaw; 0 .. 36)
            {
                const all = seen(stage, own, yaw * PI / 18, 20, -10, hidden, false);
                plain = plain || all.inPicture && all.bare > 0;
                close = close || all.inPicture && all.bare == 0 && all.now > 0;
                views += all.inPicture && all.bare == 0 && all.now > 0;
            }
            only += close && !plain;
        }
    }
    assert(views > 0 && only == 0, text(views, " ", only));
}

unittest // What blocks between oneself and whom one looks at never vanishes: before a creature dots of it stay, before a player all of it. A review found houses gone
// that still blocked: from a veranda of the village to a post, in a duel around a house, and a piece of the wall around the training ground like an open gate
{
    static struct Case { Vec3 own, other; bool creature; }
    const content = Content.named("../..", "free");
    const stage = stageOf(content, "tomoshibi");
    foreach (at, one; [Case(Vec3(-44, 8.9f, 0), Vec3(-44, 48, 0), true), Case(Vec3(-33.8f, 12.4f, 0), Vec3(-19.9f, 12.3f, 0), false),
            Case(Vec3(-44, 33, 0), Vec3(-44, 48, 0), true)])
        foreach (yards; [9, 20, 32, 50])
        {
            const way = one.other - one.own, facing = atan2(way.y, way.x);
            const frame = frameOf(stage, one.own, facing, yards, -10, Standing(one.other, eyes), one.creature);
            size_t blocks;
            float most = 0;
            foreach (ref thing; frame.instances)
                if (!isGround(stage.bulks[thing.model], thing.place)
                    && freeBefore(one.own + Vec3(0, 0, eyes), one.other + Vec3(0, 0, eyes), stage.bulks[thing.model], thing.place) <= 1)
                {
                    blocks++;
                    most = max(most, thing.thin);
                    assert(thing.givesWay);         // so its foot is drawn
                }
            assert(blocks > 0 && (one.creature ? most > 0.9f && most < 0.92f : most == 0), text("case ", at + 1, " from ", yards, ": ", blocks, " ", most));
            // The foot is what is lower than half a yard over the ground of one's own body
            assert(abs(frame.clearAbove - 0.5f) < 0.001f, text(frame.clearAbove));
        }
}

unittest // The bridge of the village was dots for whoever ran up to it. Before it all of it is drawn. On it and beyond it at most what is nearer than the own body opens, and never what is ahead
{
    const content = Content.named("../..", "free");
    const stage = stageOf(content, "tomoshibi");
    float thinnestOf(string thing, Vec3 middle, Vec3 own, Vec3 other, float yards)     // of what is ahead too
    {
        const way = other - own;
        float most = 0;
        size_t found;
        foreach (ref one; frameOf(stage, own, atan2(way.y, way.x), yards, -10, Standing(other, eyes), true).instances)
            if (one.model == AssetId.of("thing " ~ thing) && length(one.place.transformPoint(Vec3(0, 0, 0)) - middle) < 3)
            {
                found++;
                if (!one.onlyBehind || own.x <= -19)
                    most = max(most, one.thin);
            }
        assert(found, thing);
        return most;
    }
    foreach (yards; [9, 20, 32, 50])
        foreach (x; [-26, -22, -19, -16, -12])
        {
            const at = Vec3(x, 0, 0), over = stage.collision.below(at + Vec3(0, 0, 2.5f), 0.05f, 3);
            const feet = at + Vec3(0, 0, 2.5f - over.drop - 0.05f);
            foreach (other; [Vec3(-4, 0, 0), Vec3(0, 2, 0)])
                assert(thinnestOf("bridge", Vec3(-12, 0, 0), feet, other, yards) == 0, text(feet, " ", yards));
        }
}

unittest // Stalls, the smithy and the roof of the shrine are no bridges. A review found the stall kept whole for whoever went past the anvil towards it
{
    static struct Case { string thing; Vec3 middle; float up; }
    const content = Content.named("../..", "free");
    const stage = stageOf(content, "tomoshibi");
    size_t gone;
    foreach (one; [Case("stall_fruit", Vec3(13, 8.6f, 0), 0), Case("stall", Vec3(-1.5f, -8.6f, 0), 0), Case("stall_noodles", Vec3(11, -8.6f, 0), 0),
            Case("smithy", Vec3(4.8f, -9.5f, 0), 0), Case("shrine", Vec3(53.6f, -6.2f, 0), 6)])
        foreach (far; [4, 7, 10])
            foreach (side; 0 .. 24)
            {
                const way = Vec3(cos(side * PI / 12), sin(side * PI / 12), 0);
                const at = one.middle + way * far + Vec3(0, 0, one.up + 2), under = stage.collision.below(at, 0.05f, 3);
                if (!under.found)
                    continue;
                const other = one.middle - way * far + Vec3(0, 0, one.up);
                foreach (ref thing; frameOf(stage, at - Vec3(0, 0, under.drop + 0.05f), atan2(-way.y, -way.x), 20, -10, Standing(other, eyes), true).instances)
                    if (thing.model == AssetId.of("thing " ~ one.thing) && thing.thin > 0)
                    {
                        gone++;
                        assert(!thing.onlyBehind, text(one.thing, " from ", at));
                    }
            }
    assert(gone > 100, text(gone));         // so they were asked
}

unittest // One's own body is always seen: with the back to a house where a duel was fought, inside the slope beside a road, under the gate of the village, and from 200 places
{
    const content = Content.named("../..", "free");
    static struct Spot { string map; Vec3 at; float facing; }
    foreach (spot; [Spot("tomoshibi", Vec3(-33.8f, 12.4f, 0), 0), Spot("old_road", Vec3(35.1f, -11.1f, 0), PI / 2), Spot("tomoshibi", Vec3(-39, 0, 0), 0)])
    {
        const stage = stageOf(content, spot.map);
        foreach (yards; [9, 20, 32, 50])
        {
            const all = seen(stage, spot.at, spot.facing, yards, -10, Standing(spot.at, eyes), false);
            const away = frameOf(stage, spot.at, spot.facing, yards, -10, Standing(spot.at, eyes), false).follows;
            assert(all.now >= 6 && away > 4.9f, text(spot, " from ", yards, ": ", all, " ", away));
        }
    }
    const village = stageOf(content, "tomoshibi");
    size_t places;
    foreach (x; -6 .. 3)
        foreach (y; -4 .. 5)
        {
            const at = Vec3(x * 8.1f, y * 7.7f, 0.05f), chest = at + Vec3(0, 0, 1);
            if (village.collision.isClear(chest, at - Vec3(0, 0, 1)) || !village.collision.isClear(chest, at + Vec3(0, 0, 30))
                || !village.collision.isClear(chest - Vec3(0.5f, 0, 0), chest + Vec3(0.5f, 0, 0)) || !village.collision.isClear(chest - Vec3(0, 0.5f, 0), chest + Vec3(0, 0.5f, 0)))
                continue;
            foreach (turn; 0 .. 4)
            {
                places++;
                const all = seen(village, at, turn * PI / 2, 20, -10, Standing(at, eyes), false);
                assert(all.now >= 3, text(at, " ", turn, ": ", all));
            }
        }
    assert(places >= 200, text(places));
}

unittest // What players build is cut before the lens like everything else, also once it is moved, made larger or taken away: 20 behind the body that is all up to 8.4 yards ahead.
// A pillar 1 yard thick stands 5 ahead, then 30. At 12 and 3 aside it reaches to about 11, and ten times as large, 7 aside, to 7
{
    const content = Content.named("../..", "free"), island = content.at("inner_world"), looks = content.load!LookTables;
    const rows = island.load!BuildRows;
    const ground = buildCollision(island.load!MapTables);
    auto hud = hudOf(looks, content);
    hud.resize(1600, 900, testFonts(looks));
    const pieces = content.load!SceneryTables.pieces;
    auto workshop = new Workshop(null, null, island, pieces, ground, new BuiltMap(ground, rows.world));
    auto builder = workshop.alone(hud, () => World.init);
    Place place = placeOf(null, content.files, ground, island.load!PlaceTables, pieces);
    workshop.measure(place);
    foreach (ref look; rows.thingLooks)
        assert(AssetId.of("thing " ~ look.shape) in place.bulks, look.shape);
    Thinning thinning;
    Frame shown()
    {
        Frame frame = {camera: Camera(Vec3(0, 0, 3)), follows: 20, instances: place.instances};
        Triangles effects;
        builder.show(frame, effects);
        thinning.show(frame, place.instances.length, place.bulks, 10, aspect);
        return frame;
    }
    size_t cut()
    {
        size_t all;
        foreach (ref one; shown.instances[place.instances.length .. $])
            all += one.cutOpen;
        return all;
    }
    enum uint pillar = 16;
    Piece at(int x, ushort size = 100) { return Piece(pillar, Placing([x * 100, 0, 0], [0, 0, 0], size)); }
    assert(cut == 0);
    const number = builder.site.place([at(5)])[0];
    assert(cut == 1);
    builder.site.change([NumberedPiece(number, at(30))]);
    assert(cut == 0 && !thinning.shows(Vec3(40, 0, 2)) && thinning.shows(Vec3(20, 0, 2)));
    builder.site.change([NumberedPiece(number, at(12))]);
    // Now it is before the own body, whose front is at 20.4: nothing of it is left but its foot, and one sees and clicks past it
    const over = shown.instances[place.instances.length];
    assert(over.cutOpen && over.onlyBehind && over.thin == 1 && thinning.shows(Vec3(40, 0, 2)));
    builder.site.change([NumberedPiece(number, Piece(pillar, Placing([1200, 300, 0], [0, 0, 0])))]);
    assert(cut == 0);
    builder.site.change([NumberedPiece(number, Piece(pillar, Placing([1200, 700, 0], [0, 0, 0], 1000)))]);
    assert(cut == 1);
    builder.site.remove([number]);
    assert(cut == 0);
}

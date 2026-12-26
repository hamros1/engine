/// The 60 shapes that players build with and the three moods, as the rows make them.
module engine.apps.studio.test.worldshapes;

import engine.apps.studio.shapes : build, Look, moodColours, PieceDef;
import engine.assets.content : Content;
import engine.client.builder.rows : BuildRows;
import engine.core.math : Vec3, Vec4;
import std.algorithm : canFind, count, countUntil, filter, map, max, min, startsWith, uniq;
import std.array : array;
import std.conv : text;
import std.math : abs;

private struct Shapes
{
    PieceDef[] pieces;
}

private Vec3[2] boxOf(const PieceDef[] rows, string name, out size_t triangles)
{
    Look[] looks;
    Vec4[] lamps;
    const model = build(rows, name, looks, lamps);
    triangles = model.indices.length / 3;
    Vec3[2] box = [Vec3(1000, 1000, 1000), Vec3(-1000, -1000, -1000)];
    foreach (ref vertex; model.vertices)
    {
        const at = vertex.position;
        box[0] = Vec3(min(box[0].x, at.x), min(box[0].y, at.y), min(box[0].z, at.z));
        box[1] = Vec3(max(box[1].x, at.x), max(box[1].y, at.y), max(box[1].z, at.z));
    }
    return box;
}

unittest // Sixty things. Every part of them has a colour of the mood, so that none stands out when the mood changes, and none is too much to draw a thousand times
{
    const rows = Content.named("../..", "free").load!Shapes.pieces;
    const names = rows.map!(row => row.thing).filter!(name => name.startsWith("world_")).uniq.array;
    assert(names.length == 60, text(names.length));
    size_t all;
    foreach (name; names)
    {
        size_t triangles;
        const box = boxOf(rows, name, triangles);
        assert(triangles > 20 && triangles < 4000, text(name, " ", triangles));
        all += triangles;
        Look[] looks;
        Vec4[] lamps;
        build(rows, name, looks, lamps);
        assert(looks.length && !looks.canFind!(look => !look.ofMood), name);
    }
    assert(all < 60 * 1200, text(all));
}

unittest // Built all at once, on several threads, each is what it is alone. A thing without lamps has none, and of one that nobody wrote down it is said
{
    import engine.apps.studio.raising : forge;
    import std.exception : assertThrown;

    const rows = Content.named("../..", "free").load!Shapes.pieces;
    const names = rows.map!(row => row.thing).filter!(name => name.startsWith("world_")).uniq.array;
    const all = forge(null, rows, names);
    assert(all.length == 60);
    foreach (name; names)
    {
        const alone = forge(null, rows, [name])[name];
        assert(alone == all[name] && alone.bulk.corners.length, name);
    }
    assert(all["world_stone_lantern"].lamps.length && !all["world_wall"].lamps.length);
    assertThrown(forge(null, rows, ["world_wall", "world_nothing"]));
}

unittest // What a house is made of fits on a grid of a quarter of a yard: from edge to edge as wide as its place, up to a trim of a thumb
{
    const rows = Content.named("../..", "free").load!Shapes.pieces;
    size_t triangles;
    foreach (one; [
        Fit("world_short_beam", Vec3(2, 0.25f, 0.25f)), Fit("world_long_beam", Vec3(4, 0.25f, 0.25f)), Fit("world_post", Vec3(0.25f, 0.25f, 3)),
        Fit("world_small_plate", Vec3(2, 2, 0.25f)), Fit("world_large_plate", Vec3(4, 4, 0.25f)), Fit("world_wall", Vec3(4, 0.25f, 3)),
        Fit("world_window_wall", Vec3(4, 0.25f, 3)), Fit("world_doorway", Vec3(4, 0.25f, 3)), Fit("world_half_wall", Vec3(4, 0.25f, 1.25f))])
    {
        const box = boxOf(rows, one.name, triangles);
        assert(abs(box[1].x - box[0].x - one.size.x) < 0.15f && abs(box[1].y - box[0].y - one.size.y) < 0.2f && abs(box[1].z - one.size.z) < 0.1f && abs(box[0].z) < 0.05f,
            text(one.name, " ", box));
        assert(abs(box[0].x + box[1].x) < 0.05f, one.name);
    }
}

private struct Fit
{
    string name;
    Vec3 size;
}

unittest // Each mood has its twelve colours and what glows, a sky and something in the air
{
    const place = Content.named("../..", "free").at("inner_world");
    const rows = place.load!BuildRows;
    assert(rows.moodLooks.length == 3 && rows.rules[0].colours == moodColours);
    foreach (ref look; rows.moodLooks)
    {
        const all = rows.colours.filter!(row => row.mood == look.mood).array;
        assert(all.length == moodColours + 1);
        foreach (i, ref row; all)
            assert(row.place == i + 1, row.title);
        assert(all[2].colour.x > all[1].colour.x + 0.15f);         // pale timber is never as dark as dark timber
        assert(place.namesIn("daylight").canFind(look.daylight) && place.namesIn("drift").canFind(look.daylight));
    }
}

unittest // Every thing has one look, and its shape fits the box by which it is chosen and snaps, up to what hangs over: tiles, eaves and the like
{
    const content = Content.named("../..", "free");
    const rows = content.at("inner_world").load!BuildRows;
    const pieces = content.load!Shapes.pieces;
    assert(rows.things.length == 60 && rows.thingLooks.length == 60 && rows.world.problem is null);
    enum thin = 0.1f;                                   // a mat or a strip of paper is thinner than the quarter yard of the grid
    string wrong;
    foreach (ref thing; rows.things)
    {
        assert(rows.thingLooks.count!(look => look.thing == thing.id) == 1);
        const look = &rows.thingLooks[rows.thingLooks.countUntil!(look => look.thing == thing.id)];
        assert(look.colour >= 1 && look.colour <= moodColours, look.title);
        size_t triangles;
        const box = boxOf(pieces, look.shape, triangles);
        const name = text(look.title, " ", box, " ", thing.size);
        const fits = max(-box[0].x, box[1].x) < thing.size.x / 2 + 0.7f && max(-box[0].y, box[1].y) < thing.size.y / 2 + 0.7f && box[1].z < thing.size.z * 1.1f + 0.35f;
        const fills = box[1].x - box[0].x > thing.size.x * 0.6f && box[1].y - box[0].y > thing.size.y * 0.6f - thin && box[1].z > thing.size.z * 0.6f - thin;
        if (!fits || !fills)
            wrong ~= name ~ "\n";
    }
    assert(!wrong.length, wrong);
}

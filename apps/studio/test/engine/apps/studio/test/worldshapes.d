/// The 60 shapes that players build with and the three moods, as the rows make them.
module engine.apps.studio.test.worldshapes;

import engine.apps.studio.moods : MoodColourDef, paletteOf;
import engine.apps.studio.scenery : DaylightDef;
import engine.apps.studio.shapes : build, Look, moodColours, PieceDef;
import engine.assets.content : Content;
import engine.core.math : Vec3, Vec4;
import std.algorithm : canFind, count, filter, map, max, min, startsWith, uniq;
import std.array : array;
import std.conv : text;
import std.math : abs;

private struct Shapes
{
    PieceDef[] pieces;
}

private struct Colours
{
    DaylightDef[] daylight;
    MoodColourDef[] colours;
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

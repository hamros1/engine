/// Gives the renderer the things of a place, and says where each of them stands. The shapes are built on several threads at once: they are most of the time
/// that it takes to come into a place.
module engine.apps.studio.raising;

import engine.apps.studio.colours : gather;
import engine.apps.studio.foliage : dabs;
import engine.apps.studio.handmade : plain;
import engine.apps.studio.shapes : build, Look, PieceDef, ThingDef;
import engine.assets.model : Model;
import engine.assets.texture : PixelFormat, TextureData;
import engine.client.view.bulk : Bulk, bulkOf, isGround;
import engine.core.math : Mat4, Quat, Vec3, Vec4;
import engine.platform.crew : together;
import engine.render.renderer : Renderer;
import engine.scene.frame : AssetId, Instance;
import core.memory : GC;
import std.math : PI;

/// The name of the picture with the colours of the mood that shows. Another mood is another picture of the same name.
enum moodPicture = AssetId.of("mood colours");

/// So many yards away all leaves of a crown are drawn, and further away fewer. Ours
private enum float wholeUntil = 22;

/// What is known of a thing once it is built.
struct Raised
{
    const(Vec4)[] lamps;    /// where they are on it
    Bulk bulk;
}

private struct Shape
{
    Model model;
    Look[] looks;
    ubyte[] colours;
    Raised raised;
}

/// Everything about a thing that needs no renderer. Rows are its own.
private Shape shapeOf(const PieceDef[] rows, string thing)
{
    Shape one;
    Vec4[] lamps;
    one.model = build(rows, thing, one.looks, lamps);
    one.raised.lamps = lamps;
    if (const simple = plain(rows, thing))
    {
        Look[] others;
        Vec4[] same;
        one.raised.bulk = bulkOf(build(simple, thing, others, same, false));
    }
    else
        one.raised.bulk = bulkOf(one.model);
    one.colours = gather(one.model, one.looks);
    return one;
}

/// Gives the renderer the models of these things, each by the name "thing " and its own, and says what is known of each. Every name stands here once.
/// Without a renderer nothing is given to it, and everything else is the same.
Raised[string] forge(Renderer renderer, const PieceDef[] pieces, const string[] things)
{
    PieceDef[][string] rows;
    foreach (thing; things)
        rows[thing] = null;
    foreach (ref piece; pieces)
        if (auto own = piece.thing in rows)
            *own ~= piece;
    GC.disable();           // what is made here stays, and looking for what does not takes longer than making it
    scope (exit)
        GC.enable();
    auto shapes = new Shape[things.length];
    together(things.length, (i) { shapes[i] = shapeOf(rows[things[i]], things[i]); });
    Raised[string] all;
    foreach (i, thing; things)
    {
        all[thing] = shapes[i].raised;
        if (renderer)
            give(renderer, thing, shapes[i]);
    }
    return all;
}

private void give(Renderer renderer, string thing, const ref Shape shape)
{
    const own = AssetId.of("colours of " ~ thing);
    if (shape.colours.length)
        renderer.add(own, TextureData(PixelFormat.rgba8, cast(uint)(shape.colours.length / 4), 1, [shape.colours]), false, false);
    AssetId[] pictures;
    foreach (look; shape.looks)
    {
        pictures ~= look.ofMood ? moodPicture : look.leaves ? AssetId.of("dabs") : own;
        if (look.leaves && !renderer.holds(pictures[$ - 1]))
            renderer.add(pictures[$ - 1], dabs, false, false);
    }
    renderer.add(AssetId.of("thing " ~ thing), shape.model, pictures, wholeUntil);
}

/// Everything that the map names, and where its lamps are.
Instance[] raise(Renderer renderer, const PieceDef[] pieces, const ThingDef[] rows, out const(Vec4)[] lamps, ref Bulk[AssetId] bulks)
{
    string[] things;
    bool[string] named;
    foreach (ref row; rows)
        if (row.thing !in named)
        {
            named[row.thing] = true;
            things ~= row.thing;
        }
    const known = forge(renderer, pieces, things);
    foreach (thing; things)
        bulks[AssetId.of("thing " ~ thing)] = known[thing].bulk;
    Instance[] instances;
    Vec4[] all;
    foreach (ref row; rows)
        foreach (one; placed(row, known[row.thing].bulk))
        {
            instances ~= one;
            foreach (lamp; known[row.thing].lamps)
            {
                const at = one.place.transformPoint(Vec3(lamp.x, lamp.y, lamp.z));
                all ~= Vec4(at.x, at.y, at.z, lamp.w * row.scale);
            }
        }
    lamps = all;
    return instances;
}

/// The things of one row, where they stand.
Instance[] placed(const ref ThingDef row, const ref Bulk bulk)
{
    Instance[] all;
    foreach (x; 0 .. row.columns)
        foreach (y; 0 .. row.rows)
        {
            const position = row.position + Vec3(x * row.across, y * row.along, 0);
            const place = Mat4.transform(position, Quat.around(Vec3(0, 0, 1), row.turn * (PI / 180)), Vec3(1, 1, 1) * row.scale);
            Instance one = {model: AssetId.of("thing " ~ row.thing), place: place, givesWay: !isGround(bulk, place)};
            all ~= one;
        }
    return all;
}

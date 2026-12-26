/// What Studio gives to whoever builds a world: the things as models, a picture of each, and how the world looks in its mood.
module engine.apps.studio.workshop;

import engine.apps.studio.moods : lineOf, paint;
import engine.apps.studio.portraits : portrait;
import engine.apps.studio.scenery : DaylightDef;
import engine.apps.studio.raising : forge;
import engine.apps.studio.shapes : PieceDef;
import engine.apps.studio.world : Place;
import engine.assets.content : Content;
import engine.assets.texture : PixelFormat, TextureData;
import engine.client.builder : Builder;
import engine.client.builder.rows : BuildRows;
import engine.client.builder.served : ServedSite;
import engine.client.builder.site : AloneSite, Site;
import engine.client.builder.window : pictureOf;
import engine.client.hud : Hud;
import engine.client.input.bindings : Chord, Modifier;
import engine.client.view.drift : DriftDef;
import engine.client.view.bulk : Bulk;
import engine.core.math : lerp, Mat4, Vec3, Vec4;
import engine.core.placing : matrixOf, NumberedPiece, Piece, scaleOf;
import engine.game.builtmap : BuiltMap;
import engine.game.collision : CollisionMap;
import engine.game.world : World;
import engine.gpu.gpu : Gpu;
import engine.render.renderer : Renderer;
import engine.scene.frame : AssetId, Frame, Instance, Sky;
import std.algorithm : canFind, countUntil;

private struct Views
{
    DaylightDef[] daylight;
    DriftDef[] drift;
}

final class Workshop
{
    private Gpu gpu;
    private Renderer renderer;
    private const CollisionMap ground;
    private BuiltMap solid;
    private const BuildRows rows;
    private const Views views;
    private const string[] skies, drifts;
    private const(Vec4)[][uint] lamps;      /// of each thing, in its own space
    private uint shown;                     /// the mood that everything is painted in, and its light and what is in its air:
    private Sky sky;
    private DriftDef[] drift;
    private Bulk[AssetId] bulks;                /// the measures of each thing, for what is close before the camera
    private const(Piece)[][] pictured;      /// each blueprint, as its picture shows it

    ref const(BuildRows) rowsOf() const { return rows; }

    /// Pieces are what every thing is built from. Ground is the map without anything that was built, and solid the same with it.
    this(Gpu gpu, Renderer renderer, const Content place, const PieceDef[] pieces, const CollisionMap ground, BuiltMap solid)
    {
        this.ground = ground;
        this.solid = solid;
        this.gpu = gpu;
        this.renderer = renderer;
        const all = place.load!BuildRows;
        rows = all;
        views = place.load!Views;
        skies = place.namesIn("daylight");
        drifts = place.namesIn("drift");
        if (const wrong = all.world.problem)
            throw new Exception(wrong);
        paint(renderer, all.colours, 1);
        string[] shapes;
        foreach (ref look; all.thingLooks)
            if (!shapes.canFind(look.shape))
                shapes ~= look.shape;
        const known = forge(renderer, pieces, shapes);
        foreach (ref look; all.thingLooks)
        {
            lamps[look.thing.value] = known[look.shape].lamps;
            bulks[AssetId.of("thing " ~ look.shape)] = known[look.shape].bulk;
        }
    }

    /// A world that is there only as long as this program. Whoever stands where something changes makes room for it.
    Builder alone(Hud hud, World delegate() people)
    {
        return builderOf(hud, new AloneSite(rows.world), {
            auto world = people();
            foreach (ref unit; world.units)
                solid.settle(world.rules.movement, unit.body_);
        });
    }

    /// One that lives on a server, which also says where everybody stands.
    Builder served(Hud hud, ServedSite site)
    {
        site.makeRoom(rows.rules[0].blueprints);
        return builderOf(hud, site, {});
    }

    private Builder builderOf(Hud hud, Site site, void delegate() settle)
    {
        auto builder = new Builder(hud.building, rows, site, ground, &hud.colour,
            (key) => key.mouse.length ? key.mouse : hud.bindings.label(Chord(key.key, modifiers: key.control ? Modifier.control : 0)));
        builder.changed = (change) {
            solid.put(change);
            solid.commit();
            settle();
            solid.forgetSettled();
        };
        return builder;
    }

    /// The light, the sky and the colours of its mood, and the light of every lamp that somebody has placed.
    void follow(Builder builder, ref Place place, ref Frame frame)
    {
        const mood = builder.site.mood;
        if (mood && mood != shown)
        {
            shown = mood;
            const look = &rows.moodLooks[rows.moodLooks.countUntil!(row => row.mood.value == mood)];
            paint(renderer, rows.colours, mood);
            sky = views.daylight[skies.countUntil(look.daylight)].sky;
            const at = drifts.countUntil(look.daylight);
            drift = at < 0 ? null : views.drift[at .. at + 1].dup;
            addPictures(sky);
            pictured = null;
        }
        addBlueprints(builder, sky);
        place.sky = sky;                    // each time: whoever comes back stands in a new place
        measure(place);
        place.drift = drift;
        frame.sky = place.sky;
        frame.sky.lamps = lampsOf(builder.site.pieces) ~ place.sky.lamps;
    }

    /// Adds the measures of all that one can build here, to what the place has itself.
    void measure(ref Place place)
    {
        foreach (id, bulk; bulks)
            if (id !in place.bulks)
                place.bulks[id] = bulk;
    }

    private const(Vec4)[] lampsOf(const NumberedPiece[] pieces) const
    {
        Vec4[] all;
        foreach (ref one; pieces)
            if (const own = one.piece.thing in lamps)
                foreach (lamp; *own)
                {
                    const at = matrixOf(one.piece.placing).transformPoint(Vec3(lamp.x, lamp.y, lamp.z));
                    all ~= Vec4(at.x, at.y, at.z, lamp.w * scaleOf(one.piece.placing));
                }
        return all;
    }

    /// Of those that have changed since the last time.
    private void addBlueprints(Builder builder, const Sky sky)
    {
        const all = builder.site.blueprints;
        pictured.length = all.length;
        foreach (i, ref one; all)
        {
            if (one.pieces is pictured[i])
                continue;
            pictured[i] = one.pieces;
            if (!one.pieces.length)
                continue;
            const box = builder.tool.boxOf(one.pieces);
            addPicture(pictureOf(i), builder.drawn(one.pieces), box.low, box.high, sky);
        }
    }

    private void addPicture(AssetId name, const(Instance)[] what, Vec3 low, Vec3 high, const Sky sky)
    {
        enum side = 128;                    // pixels
        Sky light = sky;
        const pixels = portrait(gpu, renderer, what, low, high, light, lerp(sky.bands[$ - 1], Vec3(0.5f, 0.5f, 0.55f), 0.25f), side);
        renderer.add(name, TextureData(PixelFormat.rgba8, side, side, [pixels]), false, false);
    }

    private void addPictures(const Sky sky)
    {
        foreach (ref look; rows.thingLooks)
        {
            const thing = &rows.things[rows.things.countUntil!((ref const row) => row.id == look.thing)];
            const half = Vec3(thing.size.x / 2, thing.size.y / 2, 0);
            const Instance[1] one = [Instance(AssetId.of("thing " ~ look.shape), Mat4.init, dye: lineOf(look.colour - 1))];
            addPicture(pictureOf(look.shape), one[], half * -1, half + Vec3(0, 0, thing.size.z), sky);
        }
    }
}

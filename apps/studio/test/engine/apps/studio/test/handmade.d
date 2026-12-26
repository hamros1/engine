/// The village as if made by hand: it looks different and stands where it stood. The numbers follow from data/look/thing_pieces.txt.
module engine.apps.studio.test.handmade;

import engine.apps.studio.scenery : SceneryTables;
import engine.apps.studio.shapes : build, Look, PieceDef, PieceKind;
import engine.assets.content : Content;
import engine.assets.model : Model;
import engine.core.math : Vec3, Vec4;
import std.algorithm : canFind, count, filter, max, min, startsWith;
import std.conv : text;
import std.math : abs, hypot;

private SceneryTables village()
{
    return Content.named("../..", "free").at("tomoshibi").load!SceneryTables;
}

private Model made(const PieceDef[] rows, string thing, out Vec4[] lamps)
{
    Look[] looks;
    return build(rows, thing, looks, lamps);
}

/// How far a thing reaches from its middle between two heights: that is what one would run into.
private float reach(const Model model, float low, float high)
{
    float far = 0;
    foreach (ref vertex; model.vertices)
        if (vertex.position.z >= low && vertex.position.z <= high)
            far = max(far, hypot(vertex.position.x, vertex.position.y));
    return far;
}

unittest // A lamp and a trunk are as wide where one walks as those before, to a tenth of a yard, so that nobody is misled about what is solid
{
    const scene = village;
    Vec4[] lamps;
    const lamp = made(scene.pieces, "stone_lantern", lamps), tree = made(scene.pieces, "cherry", lamps);
    foreach (name; ["stone_lamp_leaning", "stone_lamp_mossy", "stone_lamp_bare"])
    {
        const other = made(scene.pieces, name, lamps);
        assert(lamps.length == 1 && abs(reach(other, 0, 0.35f) - reach(lamp, 0, 0.35f)) < 0.1f, text(name, " ", reach(other, 0, 0.35f)));
        assert(abs(reach(other, 1.2f, 1.6f) - reach(lamp, 1.2f, 1.6f)) < 0.16f, text(name, " ", reach(other, 1.2f, 1.6f)));     // it leans 4 degrees: 0.11 at 1.5
    }
    foreach (name; ["cherry_wide", "cherry_tall", "cherry_split"])
    {
        const far = reach(made(scene.pieces, name, lamps), 0.05f, 0.8f);
        // the old trunk is 1.2 wide at its foot and leans 0.63 over 3 yards: 0.7 up it reaches 0.55 + 0.15
        assert(reach(tree, 0, 0.005f) == 0.6f && abs(far - 0.7f) < 0.13f, text(name, " ", far));
    }
    foreach (name; ["pine_bowed", "pine_straight"])     // 0.45 is solid. A trunk of 0.425 that leans 0.25 over 3.2 yards reaches at most 0.15 past that below two yards
    {
        const far = reach(made(scene.pieces, name, lamps), 0, 2);
        assert(far > 0.35f && far < 0.6f, text(name, " ", far));
    }
}

unittest // The feet of the gate: 4.6 yards to each side and 1.5 wide, as they were. One lantern is out, and two of three burn
{
    const scene = village;
    Vec4[] lamps;
    const gate = made(scene.pieces, "shrine_gate", lamps);
    assert(lamps.length == 2 && lamps[0].y * lamps[1].y < 0, text(lamps));
    foreach (ref vertex; gate.vertices)
        if (vertex.position.z < 2.5f)               // two yards where it stands
            assert(abs(abs(vertex.position.y) - 4.6f) <= 0.85f && abs(vertex.position.x) <= 0.75f + 0.05f, text(vertex.position));
        else if (vertex.position.z < 3.6f)          // nothing hangs lower than 2.9 yards over the ground
            assert(abs(vertex.position.y) > 3.6f, text(vertex.position));
}

unittest // The steps are hollow where people walk, by a tenth of a yard at most, and nowhere higher than the plain ones. 20 steps rise 6 yards
{
    const scene = village;
    Vec4[] lamps;
    const steps = made(scene.pieces, "shrine_stairs", lamps);
    float deepest = 0;
    foreach (ref vertex; steps.vertices)
    {
        const at = vertex.position;
        if (abs(at.y) > 3.8f || vertex.normal.z < 0.5f)       // the walls beside them, a little crooked, what is not trodden on
            continue;
        // the plain step here, and the one before it, for the edge belongs to both
        const step = cast(int)((at.x + 6) / 0.6f + 0.001f);
        assert(at.z <= -0.15f + 0.3f * (step + 1) + 0.03f, text(at));
        const over = (at.z + 0.15f) / 0.3f, whole = cast(int)(over + 0.999f);
        if (abs(at.y) < 1.2f && whole - over < 0.4f)
            deepest = max(deepest, (whole - over) * 0.3f);
    }
    assert(deepest > 0.05f && deepest <= 0.106f, text(deepest));
}

unittest // Only the village is made by hand: no other map has such a thing, and the corners of what is not say nothing to the shader about strokes
{
    const scene = village;
    bool byHand(string thing) { return scene.pieces.canFind!(piece => piece.thing == thing && piece.brush > 0); }
    foreach (map; ["court", "old_road", "empty_shrine", "old_crossing"])
        foreach (ref thing; Content.named("../..", "free").at(map).load!SceneryTables.things)
            assert(!byHand(thing.thing), map ~ " " ~ thing.thing);
    foreach (ref thing; scene.things)
    {
        Vec4[] lamps;
        if (!byHand(thing.thing))
            foreach (ref vertex; made(scene.pieces, thing.thing, lamps).vertices)
                assert(vertex.bones == [0, 0, 0, 0] && vertex.weights[3] == 255, thing.thing);
    }
    // no two that stand opposite are alike
    size_t pairs;
    foreach (ref thing; scene.things)
        if (thing.thing.startsWith("house") || thing.thing.startsWith("street_lamp"))
            foreach (ref other; scene.things)
                if (thing.position.y > 0 && abs(other.position.x - thing.position.x) < 1 && abs(other.position.y + thing.position.y) < 1
                    && (other.thing.startsWith("house") || other.thing.startsWith("street_lamp")))
                {
                    pairs++;
                    assert(other.thing != thing.thing, text(thing.thing, thing.position));
                }
    assert(pairs == 5, text(pairs));        // two of houses, three of lamps
    foreach (ref thing; scene.things)
        if (thing.thing.startsWith("stone_lamp_"))
            assert(scene.things.count!(other => other.thing == thing.thing) == 1, thing.thing);
}

unittest // What people run into in the street is where the solid things are. The numbers are those of map_solids.txt
{
    const scene = village;
    Vec4[] lamps;
    // the feet of the gate are 1.5 wide and 4.6 to each side; nothing hangs lower than 2.9 over the street
    foreach (ref vertex; made(scene.pieces, "main_gate", lamps).vertices)
        if (vertex.position.z < 2.5f)
            assert(abs(abs(vertex.position.y) - 4.6f) <= 0.85f && abs(vertex.position.x) <= 0.75f, text(vertex.position));
        else if (vertex.position.z < 2.9f)
            assert(abs(vertex.position.y) > 3.6f, text(vertex.position));
    assert(lamps.length == 2);
    // a post is 0.4 wide with a foot a little wider, and has one light
    foreach (name; ["street_lamp_leaning", "street_lamp_mended"])
        assert(reach(made(scene.pieces, name, lamps), 0, 1.8f) < 0.45f && lamps.length == 1, name);
    // all three houses are as wide and as deep as each other: nobody finds a wall where the last house had none
    foreach (name; ["house", "house_mended", "house_overgrown"])
    {
        Vec3 low = Vec3(0, 0, 0), high = low;
        foreach (ref vertex; made(scene.pieces, name, lamps).vertices)
            if (vertex.position.z < 2 && vertex.position.x > -5.4f)     // ivy hangs over one corner
            {
                low = Vec3(min(low.x, vertex.position.x), min(low.y, vertex.position.y), 0);
                high = Vec3(max(high.x, vertex.position.x), max(high.y, vertex.position.y), 0);
            }
        assert(low.x < -5.25f && abs(high.x - 5.3f) < 0.05f && abs(low.y + 5.04f) < 0.05f && abs(high.y - 3.8f) < 0.05f, text(name, low, high));
    }
}

unittest // One walks on the boards of the bridge and on the steps out of the stream, and neither above nor in them. The heights are those of the ramps of map_solids.txt
{
    const scene = village;
    Vec4[] lamps;
    immutable float[5] knots = [1.7f, 1.597f, 1.289f, 0.776f, 0];       // each 1.75 yards from the middle of the bridge
    size_t many;
    foreach (ref vertex; made(scene.pieces, "bridge", lamps).vertices)
    {
        const at = vertex.position, far = abs(at.x) / 1.75f;
        if (vertex.normal.z < 0.8f || abs(at.y) > 1.6f || far >= 4 || at.z < 0.3f)      // the posts under it are further out
            continue;
        const step = cast(size_t) far, under = knots[step] + (knots[step + 1] - knots[step]) * (far - step);
        many++;
        assert(abs(at.z - under) < 0.2f, text(at, " ", under));
    }
    assert(many > 100, text(many));
    // shore_1 to 4: 3.2 yards long, 2 high. The middle of a step is on the ramp, and its edges are half a step, 0.14, and what they overlap away from it
    struct Way { string ground; Vec3 middle; float side, wide; }
    foreach (ref way; [Way("west_ground", Vec3(21.6f, 22, 0), -1, 5), Way("west_ground", Vec3(21.6f, -8, 0), -1, 3), Way("east_ground", Vec3(-22.6f, -22, 0), 1, 5), Way("east_ground", Vec3(-22.6f, 8, 0), 1, 3)])
    {
        many = 0;
        foreach (ref vertex; made(scene.pieces, way.ground, lamps).vertices)
        {
            const at = vertex.position - way.middle;
            if (vertex.normal.z < 0.9f || abs(at.x) > 1.6f || abs(at.y) > way.wide / 2 - 0.5f)
                continue;
            many++;
            assert(abs(at.z - (-1 + way.side * at.x / 1.6f)) < 0.24f, text(way, at));
        }
        assert(many > 20, text(way, many));
    }
}

unittest // Grass grows where nobody fights, is lower than a knee, and stands beside the ways and never on them. The ring is swept
{
    const scene = village;
    struct Place { string ground; Vec3 middle; }
    size_t blades;
    foreach (ref place; [Place("west_ground", Vec3(-36, 0, 0)), Place("east_ground", Vec3(13, 0, 0)), Place("upper_ground", Vec3(54, 0, 6)), Place("north_ground", Vec3(20, 64, 0)), Place("post_ground", Vec3(-28, 56, 0))])
        foreach (ref piece; scene.pieces.filter!(piece => piece.thing == place.ground && piece.kind == PieceKind.column && piece.sides == 3))
        {
            const at = piece.centre + place.middle;
            blades++;
            assert(piece.size.z <= 0.45f, text(place, piece.size));
            assert(at.y > 40 || at.x > 47.3f || abs(at.y) > 4.2f, text(place, at));        // the way from the west gate to the shrine, the corner of whose floor is at 47.3
            assert(!(at.x > 0 && at.x < 40 && at.y > 44 && at.y < 84), text(place, at));                    // the ring
            assert(!(at.x > -45 && at.x < -10 && at.y > 47 && at.y < 73), text(place, at));                 // where one strikes the posts
        }
    assert(blades > 800, text(blades));
    assert(!scene.pieces.canFind!(piece => piece.thing == "ring_floor" && piece.centre.z > 0));
}

unittest // The walls of what stands at the square and at the shrine are where map_solids.txt has them, to a tenth of a yard: half of 11.6 by 8.6, of 11 by 9, of 11 by 11, and of 4.1 by 1.9
{
    const scene = village;
    struct Wall { string thing; float x, y, low, high; }
    foreach (ref wall; [Wall("tall_house", 5.8f, 4.3f, 0, 0.45f), Wall("shrine", 5.5f, 4.5f, 0, 0.85f), Wall("pagoda_weathered", 5.5f, 5.5f, 0, 0.9f),
            Wall("stall", 2.05f, 0.95f, 0.5f, 1.1f), Wall("stall_fruit", 2.05f, 0.95f, 0.5f, 1.1f), Wall("stall_noodles", 2.05f, 0.95f, 0.5f, 1.1f)])
    {
        Vec4[] lamps;
        float x = 0, y = 0;
        foreach (ref vertex; made(scene.pieces, wall.thing, lamps).vertices)
            if (vertex.position.z >= wall.low && vertex.position.z <= wall.high && vertex.position.y > -wall.y - 0.01f)     // its steps are before it
            {
                x = max(x, abs(vertex.position.x));
                y = max(y, vertex.position.y);
            }
        // a post of a stand is at its corner and a little outside
        const over = wall.thing.startsWith("stall") ? 0.2f : 0.1f;
        assert(abs(x - wall.x) < over && abs(y - wall.y) < over, text(wall, " ", x, " ", y));
    }
}

unittest // What it costs: at most 4,000 triangles for a tree and 9,000 for a house, a gate or the ground, and 270,000 for all that is made by hand. That was 200,000 while only the gate and the street were
{
    const scene = village;
    size_t all;
    foreach (ref thing; scene.things)
        if (scene.pieces.canFind!(piece => piece.thing == thing.thing && piece.brush > 0))
        {
            Vec4[] lamps;
            const many = made(scene.pieces, thing.thing, lamps).indices.length / 3;
            const tree = scene.pieces.canFind!(piece => piece.thing == thing.thing && piece.kind == PieceKind.blossom) && !thing.thing.startsWith("house");
            assert(many <= (tree ? 4000 : 9000), text(thing.thing, " ", many));
            all += many;
        }
    assert(all < 270_000 && all > 150_000, text(all));
}

unittest // What asks whether something is in the way sees a crown as balls: 5 clumps of three layers, and no card
{
    import engine.apps.studio.handmade : plain;

    const scene = village;
    const rows = plain(scene.pieces, "cherry_tall");
    assert(rows.count!(piece => piece.kind == PieceKind.ball) == 15 && !rows.canFind!(piece => piece.kind == PieceKind.blossom || piece.crook > 0));
}

unittest // What people have left lying is not in a stand, at the hearth or in a stone, and each of the two that lie beside a stand has a yard of room. Stand 1 ends at 13 + 2.05, the crates are at 16.1; the hearth begins at 4.8 - 1.45, the umbrella is at 1.9
{
    import engine.game.mapdata : MapTables, SolidKind;
    import std.math : cos, PI, sin;

    const solids = Content.named("../..", "free").at("tomoshibi").load!MapTables.solids;
    size_t beside;
    foreach (ref thing; village.things)
    {
        const close = ["fruit_crates", "paper_umbrella"].canFind(thing.thing);
        if (!close && !["water_bucket", "fishing_rod", "worn_practice_sword", "washing_line", "broom"].canFind(thing.thing))
            continue;
        beside += close;
        foreach (ref solid; solids)
        {
            if (solid.kind == SolidKind.ramp || solid.size.x > 5 || solid.size.y > 5 || solid.size.z > 2)       // ground, houses, walls and posts
                continue;
            const turn = -solid.turn * PI / 180;
            const x = thing.position.x - solid.centre.x, y = thing.position.y - solid.centre.y;
            const room = hypot(max(0, abs(x * cos(turn) - y * sin(turn)) - solid.size.x / 2), max(0, abs(x * sin(turn) + y * cos(turn)) - solid.size.y / 2));
            assert(room > (close ? 1 : 0.5), text(thing.thing, " ", solid.centre, " ", room));
        }
    }
    assert(beside == 2);
}

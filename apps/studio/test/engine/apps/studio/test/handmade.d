/// The gate of the shrine as if made by hand: it looks different and stands where it stood. The numbers follow from data/look/thing_pieces.txt.
module engine.apps.studio.test.handmade;

import engine.apps.studio.scenery : SceneryTables;
import engine.apps.studio.shapes : build, Look, PieceDef, PieceKind;
import engine.assets.content : Content;
import engine.assets.model : Model;
import engine.core.math : Vec3, Vec4;
import std.algorithm : canFind, count, filter, max, min;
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

unittest // Everything near the gate is made by hand and nothing else is: only their corners say something to the shader about strokes
{
    const scene = village;
    size_t byHand;
    foreach (ref thing; scene.things)
    {
        const hand = scene.pieces.canFind!(piece => piece.thing == thing.thing && piece.brush > 0);
        byHand += hand;
        assert(!hand || thing.position.x >= 22 && thing.position.x <= 54, thing.thing);
        Vec4[] lamps;
        if (!hand)
            foreach (ref vertex; made(scene.pieces, thing.thing, lamps).vertices)
                assert(vertex.bones == [0, 0, 0, 0] && vertex.weights[3] == 255, thing.thing);
    }
    // the gate, 3 lamps, 3 trees, the stairs, 3 pieces of wall, 2 groups of slabs and the ground of the upper place
    assert(byHand == 14, text(byHand));
    // no two that stand opposite are alike
    foreach (kind; ["stone_lamp_", "cherry_"])
        foreach (ref thing; scene.things)
            if (thing.thing.length > kind.length && thing.thing[0 .. kind.length] == kind)
                assert(scene.things.count!(other => other.thing == thing.thing) == 1, thing.thing);
}

unittest // What it costs: at most 4,000 triangles for a tree, and 60,000 for the whole place at the gate
{
    const scene = village;
    size_t all;
    foreach (ref thing; scene.things)
        if (scene.pieces.canFind!(piece => piece.thing == thing.thing && piece.brush > 0))
        {
            Vec4[] lamps;
            const many = made(scene.pieces, thing.thing, lamps).indices.length / 3;
            assert(many <= 4000 || !scene.pieces.canFind!(piece => piece.thing == thing.thing && piece.kind == PieceKind.blossom), text(thing.thing, " ", many));
            all += many;
        }
    assert(all < 60_000 && all > 10_000, text(all));
}

unittest // What asks whether something is in the way sees a crown as balls: 5 clumps of three layers, and no card
{
    import engine.apps.studio.handmade : plain;

    const scene = village;
    const rows = plain(scene.pieces, "cherry_tall");
    assert(rows.count!(piece => piece.kind == PieceKind.ball) == 15 && !rows.canFind!(piece => piece.kind == PieceKind.blossom || piece.crook > 0));
}

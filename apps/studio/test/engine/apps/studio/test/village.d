/// The village as people walk through it: the real rows, the real movement. The numbers follow from data/maps/tomoshibi.
module engine.apps.studio.test.village;

import engine.apps.studio.scenery : SceneryTables;
import engine.apps.studio.shapes : build, Look, PieceKind;
import engine.assets.content : Content;
import engine.core.flags : Flags;
import engine.core.math : length, Vec3, Vec4;
import engine.game.collision : CollisionMap;
import engine.game.control : Button, MoveInput, OwnState, predict;
import engine.game.defs : MovementDef;
import engine.game.mapdata : buildCollision, MapTables, SolidKind, standingAt;
import engine.game.unit : Medium;
import std.algorithm : any, canFind, count, filter;
import std.conv : text;
import std.math : abs, PI;

private struct Movement
{
    MovementDef[] movement;
}

private struct Village
{
    MapTables rows;
    CollisionMap map;
    MovementDef movement;

    static Village open()
    {
        const content = Content.named("../..", "free");
        Village village;
        village.rows = content.at("tomoshibi").load!MapTables;
        village.map = buildCollision(village.rows);
        village.movement = content.load!Movement.movement[0];
        return village;
    }

    OwnState at(Vec3 position)
    {
        OwnState state;
        state.body_.position = position;
        state.body_.medium = Medium.ground;
        return state;
    }

    void run(ref OwnState state, float facing, uint steps, scope bool delegate() stop = null)
    {
        foreach (_; 0 .. steps)
        {
            predict(map, movement, state, MoveInput(state.lastInput + 1, Flags!Button(Button.forward), facing));
            if (stop && stop())
                return;
        }
    }
}

unittest // Straight ahead from the gate: over the bridge, up the stairs and to the upper place. 80 yards at 7 a second are 11.4 s
{
    auto village = Village.open;
    auto state = village.at(standingAt(village.rows, "gate").position);
    float overStream = 0, lowest = 0;
    village.run(state, 0, 60 * 13, {
        const at = state.body_.position;
        if (abs(at.x + 12) < 0.2f)
            overStream = at.z;
        lowest = at.z < lowest ? at.z : lowest;
        return at.x > 40;
    });
    assert(state.body_.position.x > 40 && abs(state.body_.position.z - 6) < 0.05f, text(state.body_.position));
    assert(abs(overStream - 1.7f) < 0.05f && lowest > -0.1f, text(overStream, " ", lowest));
}

unittest // Whoever falls into the stream walks out on one of the four slopes, two to each side. Between them nobody comes up the bank
{
    auto village = Village.open;
    float[2] after(float y, bool west)
    {
        auto state = village.at(Vec3(-12, y, -1.8f));
        village.run(state, west ? float(PI) : 0, 60 * 3 / 2);
        return [state.body_.position.x, state.body_.position.z];
    }
    foreach (y; [22, -8])
        assert(after(y, true)[0] < -17 && abs(after(y, true)[1]) < 0.3f, text(y, after(y, true)));
    foreach (y; [-22, 8])
        assert(after(y, false)[0] > -7 && abs(after(y, false)[1]) < 0.3f, text(y, after(y, false)));
    foreach (y; [-30, -14, 14, 30])
        assert(after(y, true)[1] < -1.9f && after(y, false)[1] < -1.9f, text(y));
}

unittest // Whoever wades along the stream passes under the bridge. Its deck begins 2.476 yards over the bed and a body is 2.0278 high. 20 yards at 8.5 a second are 2.4 s
{
    auto village = Village.open;
    foreach (way; [1, -1])
    {
        auto state = village.at(Vec3(-12, -10 * way, -2));
        village.run(state, float(way * PI / 2), 60 * 3);
        assert(state.body_.position.y * way > 10 && abs(state.body_.position.z + 2) < 0.05f, text(state.body_.position));
    }
}

unittest // Nobody wades through a post of the bridge: the first is met 1.9 yards from its middle, and with 0.25 of it and a body of 0.3 or more nobody is nearer than half a yard
{
    auto village = Village.open;
    foreach (x; [-14.6f, -9.4f])
        foreach (way; [1, -1])
        {
            auto state = village.at(Vec3(x, -6 * way, -2));
            foreach (step; 0 .. 60 * 4)
            {
                village.run(state, float(way * PI / 2), 1);
                foreach (y; [-1.9f, 1.9f])
                    assert(length(Vec3(state.body_.position.x - x, state.body_.position.y - y, 0)) > 0.5f, text(state.body_.position));
            }
        }
}

unittest // The rails stop the feet over their whole length, and sight only where they are drawn. A head is 2.0278 over the feet
{
    auto village = Village.open;
    bool sees(Vec3 one, Vec3 other) { return village.map.isClear(one, other); }
    enum head = 2.0278f;
    foreach (side; [1, -1])
    {
        // at both feet of the bridge, one on it and one on the ground beside it: the handrail is drawn at 1.6 there
        foreach (x; [-18.4f, -5.6f])
        {
            assert(sees(Vec3(x, 1.8f * side, 0.2f + head), Vec3(x, 3 * side, head)) && sees(Vec3(x, 3 * side, head), Vec3(x, 1.8f * side, 0.2f + head)), text(x));
            assert(!sees(Vec3(x, 1.8f * side, 1), Vec3(x, 3 * side, 1)), text(x));           // and through the drawn rail nobody sees
        }
        // in the middle it is drawn up to 2.85: hidden at 2.7, and over it at 3
        assert(!sees(Vec3(-12, 1.8f * side, 2.7f), Vec3(-12, 3 * side, 2.7f)) && sees(Vec3(-12, 1.8f * side, 3), Vec3(-12, 3 * side, 3)));
        // nobody runs over it, and nobody jumps over at the ends, where it is drawn low
        foreach (x; [-18.4f, -15, -12, -9, -5.6f])
        {
            const under = village.map.below(Vec3(x, 0, 3), 0.05f, 6);
            auto state = village.at(Vec3(x, 0, 3 - 0.05f - under.drop));
            foreach (step; 0 .. 60 * 4)
            {
                const buttons = step % 60 || abs(x + 12) < 6 ? Flags!Button(Button.forward) : Flags!Button(Button.forward, Button.jump);
                predict(village.map, village.movement, state, MoveInput(state.lastInput + 1, buttons, side * float(PI) / 2));
                assert(abs(state.body_.position.y) < 2.35f, text(state.body_.position));
            }
        }
    }
}

unittest // Nobody gets out: a minute in each of 24 directions from the square, and from the upper place, jumping all the way
{
    auto village = Village.open;
    foreach (start; [Vec3(9, 0, 0), Vec3(46, 0, 6), Vec3(-30, 0, 0), Vec3(24, 40, 0), Vec3(20, 64, 0), Vec3(-28, 56, 0)])
        foreach (direction; 0 .. 24)
        {
            auto state = village.at(start);
            foreach (step; 0 .. 60 * 20)
            {
                auto buttons = Flags!Button(Button.forward);
                if (step % 60 == 0)
                    buttons = Flags!Button(Button.forward, Button.jump);
                predict(village.map, village.movement, state, MoveInput(state.lastInput + 1, buttons, direction * 2 * PI / 24));
            }
            const at = state.body_.position;
            const west = at.x < -7.1f, north = at.y >= 36;  // the training posts, and the ring
            assert(north ? at.x > (at.y < 75.1f ? -47.1f : -7.1f) && at.x < 47.1f && at.y < 91.1f && (!west || at.y < 75.1f) : at.x > -55.1f && at.x < 74 && at.y > -36, text(start, " ", direction, " ", at));
            assert(at.z > -2.1f && at.z < 8.5f, text(start, " ", direction, " ", at));
            const inRing = at.x > 0 && at.x < 40 && at.y > 44 && at.y < 84;
            assert(inRing == (start.y == 64), text(start, " ", direction, " ", at));     // nobody goes through the fence, either way
        }
}

unittest // Everybody arrives on firm ground, and the drawn things are where the solid ones are
{
    auto village = Village.open;
    foreach (ref marker; village.rows.markers)
    {
        auto state = village.at(marker.position);
        predict(village.map, village.movement, state, MoveInput(1));
        assert(state.body_.medium == Medium.ground && length(state.body_.position - marker.position) < 0.05f, marker.name);
    }
    const scene = Content.named("../..", "free").at("tomoshibi").load!SceneryTables;
    size_t lamps;
    string[] built;
    foreach (ref row; scene.things)
    {
        Look[] looks;
        Vec4[] own;
        if (!built.canFind(row.thing))
            assert(build(scene.pieces, row.thing, looks, own).indices.length);
        built ~= row.thing;
        lamps += own.length;
        if (!["house", "tall_house", "pagoda", "shrine", "cherry", "pine", "stall", "rock", "banner", "lantern_post", "stone_lantern", "wooden_post",
            "house_mended", "house_overgrown", "street_lamp_leaning", "street_lamp_mended", "pine_bowed", "pine_straight", "stone_lamp_leaning", "stone_lamp_mossy", "stone_lamp_bare", "cherry_wide", "cherry_tall", "cherry_split", "stall_fruit", "stall_noodles", "pagoda_weathered"].canFind(row.thing))
            continue;
        if (row.position.x < -56)                               // behind the west wall, where nobody comes, as above
            continue;
        // something solid begins within a yard of its middle
        assert(village.rows.solids.any!(solid => length(solid.centre - row.position) < 1), text(row.thing, " ", row.position));
    }
    assert(lamps >= 10 && scene.daylight.length == 1 && scene.daylight[0].night);
    assert(village.rows.solids.count!(solid => solid.kind == SolidKind.column) > 20);
}

unittest // From the street between the houses to the fence, and through it one sees both who fight
{
    auto village = Village.open;
    auto state = village.at(Vec3(24, 5, 0));
    village.run(state, float(PI / 2), 60 * 8);              // north, 39 yards at 7 a second
    const at = state.body_.position;
    assert(at.y > 43 && at.y < 44 && abs(at.z) < 0.1f, text(at));
    foreach (name; ["ringWest", "ringEast"])
        assert(village.map.isClear(at + Vec3(0, 0, 1.8f), standingAt(village.rows, name).position + Vec3(0, 0, 1.2f)), name);
}

unittest // From before the ring through the gap in the wall to the posts. From the way in it is 34 yards to them, and one sees all three
{
    auto village = Village.open;
    auto state = village.at(Vec3(24, 40, 0));
    village.run(state, float(PI), 60 * 12, () => state.body_.position.x < -10);         // west, 34 yards at 7 a second are 4.9 s
    const at = state.body_.position;
    assert(at.x < -10 && at.x > -11 && abs(at.y - 40) < 0.1f && abs(at.z) < 0.1f, text(at));
    foreach (name; ["left_post", "chanting_post", "right_post"])
        assert(village.map.isClear(at + Vec3(0, 0, 1.8f), standingAt(village.rows, name).position + Vec3(0, 0, 1.2f)), name);
}

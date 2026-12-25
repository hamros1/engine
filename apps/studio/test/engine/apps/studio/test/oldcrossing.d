/// The place for six against six: what is drawn is what is solid, nobody climbs a ledge from below, and computers find the point.
module engine.apps.studio.test.oldcrossing;

import engine.apps.studio.scenery : SceneryTables;
import engine.apps.studio.shapes : build, Look;
import engine.assets.content : Content;
import engine.core.flags : Flags;
import engine.core.math : Mat4, Quat, Vec3, Vec4;
import engine.core.time : ticksPerSecond;
import engine.game.control : Button, MoveInput, OwnState, predict;
import engine.game.defs : ClassId, ModeId, Tables;
import engine.game.holding : isThere, objectiveOf;
import engine.game.mapdata : buildCollision, MapTables, SolidKind, standingAt;
import engine.game.partner : Partner;
import engine.game.rules : Rules;
import engine.game.step : Command, step;
import engine.game.unit : Body, Medium, UnitId;
import engine.game.world : World;
import std.algorithm : max, min;
import std.conv : text;
import std.math : abs, PI, sqrt;

private enum hold = ModeId(4);

private OwnState at(Vec3 position)
{
    OwnState state;
    state.body_.position = position;
    state.body_.medium = Medium.air;
    return state;
}

unittest // What stops people is as the plan has it, to the yard. How the place looks may change, and this may not
{
    import std.algorithm : canFind;

    struct Solid { SolidKind kind; Vec3 centre, size; }
    enum box = SolidKind.box, column = SolidKind.column;
    Solid[] wanted = [Solid(box, Vec3(0, 0, -1), Vec3(120, 72, 1))];
    foreach (x; [-1, 1])
    {
        wanted ~= [Solid(box, Vec3(52 * x, 0, 0), Vec3(16, 72, 5)), Solid(box, Vec3(60.5f * x, 0, 0), Vec3(1, 74, 12)), Solid(box, Vec3(0, 36.5f * x, 0), Vec3(120, 1, 12)),
            Solid(box, Vec3(26 * x, 0, 0), Vec3(1.5f, 8, 4)), Solid(column, Vec3(0, 25 * x, 0), Vec3(4, 4, 6))];
        foreach (y; [-1, 1])
            wanted ~= [Solid(box, Vec3(12 * x, 15 * y, 0), Vec3(12, 1.5f, 4)), Solid(column, Vec3(9 * x, 9 * y, 0), Vec3(2.5f, 2.5f, 6)), Solid(column, Vec3(30 * x, 22 * y, 0), Vec3(3, 3, 8))];
    }
    foreach (set; ["wow", "free"])
    {
        const rows = Content.named("../..", set).at("old_crossing").load!MapTables;
        assert(rows.solids.length == 23 && wanted.length == 23);
        foreach (ref solid; rows.solids)
            assert(wanted.canFind(Solid(solid.kind, solid.centre, solid.size)), text(solid.id));
        assert(standingAt(rows, "west").position == Vec3(-52, 0, 5) && standingAt(rows, "east").position == Vec3(52, 0, 5) && standingAt(rows, "point").position == Vec3(0, 0, 0));
    }
}

/// Every corner of everything that is drawn there, in the world.
private Vec3[] drawn(const ref SceneryTables scene)
{
    Vec3[] all;
    foreach (ref row; scene.things)
    {
        Look[] looks;
        Vec4[] lamps;
        const model = build(scene.pieces, row.thing, looks, lamps);
        foreach (x; 0 .. row.columns)
            foreach (y; 0 .. row.rows)
            {
                const place = Mat4.transform(row.position + Vec3(x * row.across, y * row.along, 0), Quat.around(Vec3(0, 0, 1), row.turn * (PI / 180)), Vec3(1, 1, 1) * row.scale);
                foreach (ref vertex; model.vertices)
                    all ~= place.transformPoint(vertex.position);
            }
    }
    return all;
}

unittest // What looks solid is solid, and what is solid is drawn: nothing stands further than a tenth of a yard from a solid thing but the rope over everybody's head
{
    enum near = 0.1f + 1e-3f, floor_ = 0.0041f + 1e-4f, overhead = 3.8f;
    const place = Content.named("../..", "free").at("old_crossing");
    const scene = place.load!SceneryTables;
    const solids = place.load!MapTables.solids;
    const all = drawn(scene);
    auto low = new Vec3[solids.length], high = new Vec3[solids.length];
    low[] = Vec3(1e9f, 1e9f, 1e9f);
    high[] = Vec3(-1e9f, -1e9f, -1e9f);
    foreach (at; all)
    {
        bool known = at.z <= floor_ || at.z > overhead && abs(at.x) < 9.5f && abs(at.y) < 9.5f;
        foreach (i, ref solid; solids)
        {
            const from = at - solid.centre;
            const inside = solid.kind == SolidKind.column ? sqrt(from.x * from.x + from.y * from.y) <= solid.size.x / 2 + near
                : abs(from.x) <= solid.size.x / 2 + near && abs(from.y) <= solid.size.y / 2 + near;
            if (!inside || from.z < -near || from.z > solid.size.z + near)
                continue;
            known = true;
            static foreach (axis; ["x", "y", "z"])
            {
                mixin("low[i].", axis, " = min(low[i].", axis, ", at.", axis, ");");
                mixin("high[i].", axis, " = max(high[i].", axis, ", at.", axis, ");");
            }
        }
        // the circle under a target and that of the point lie on the floor, and would vanish under anything thicker
        assert(known || abs(at.x) >= 60 || abs(at.y) >= 36, text(at));
    }
    enum missing = 0.2f;
    foreach (i, ref solid; solids)
    {
        const half = Vec3(solid.size.x / 2, solid.size.y / 2, 0);
        const from = low[i] - (solid.centre - half), to = high[i] - (solid.centre + half + Vec3(0, 0, solid.size.z));
        assert(max(from.x, from.y, from.z) <= missing && min(to.x, to.y, to.z) >= -missing, text(solid.id, from, to));
    }
}

unittest // Behind the walls nothing hides the fight from a camera 50 yards away: beside them it is as high as they are, and 20 yards behind them 19
{
    const scene = Content.named("../..", "free").at("old_crossing").load!SceneryTables;
    foreach (at; drawn(scene))
    {
        const behind = max(abs(at.x) - 61, abs(at.y) - 37);
        if (behind > 0)
            assert(at.z <= 13.2f + 0.29f * min(behind, 20) + 0.85f * max(behind - 20, 0), text(at));
    }
}

unittest // from the start straight down to the point: 52 yards with a wall of 8 in between. Nobody comes up the ledge again, by jumping twice anywhere along it
{
    const content = Content.named("../..", "free");
    const rows = content.at("old_crossing").load!MapTables, map = buildCollision(rows);
    const movement = new Rules(content.load!Tables).movement;
    foreach (y; [-30, -11, 0, 11, 30])
    {
        auto state = at(Vec3(-40, y, 0));
        float highest = 0;
        foreach (i; 1 .. 60 * 8)
        {
            Flags!Button buttons;
            buttons.add(Button.forward);
            if (i % 40 == 0 || i % 40 == 15)
                buttons.add(Button.jump);
            predict(map, movement, state, MoveInput(i, buttons, PI));
            highest = state.body_.position.z > highest ? state.body_.position.z : highest;
        }
        assert(highest > 2 && highest < 5 && state.body_.position.x > -44, text(y, " ", highest, " ", state.body_.position));
    }
}

unittest // six computers without a mind of their own walk from their seats to the point and stay there, from both sides
{
    const content = Content.named("../..", "free");
    const rows = content.at("old_crossing").load!MapTables;
    foreach (name; ["west", "east"])
    {
        auto world = new World(new Rules(content.load!Tables), buildCollision(rows), hold, 1);
        world.holding.at = standingAt(rows, "point").position;
        Partner[] partners;
        foreach (i; 0 .. 6)
        {
            Body start = standingAt(rows, name);
            start.position.y += (i + 1) / 2 * (i % 2 ? 2 : -2);
            world.spawn(ClassId(5), 80, 0, start);
            partners ~= Partner(true);
        }
        foreach (_; 0 .. 480 + 12 * ticksPerSecond)
        {
            Command[] commands;
            foreach (i, ref partner; partners)
                commands ~= partner.think(world, UnitId(cast(uint) i + 1));
            step(world, commands);
        }
        foreach (ref unit; world.units)
            assert(isThere(world, *objectiveOf(world), unit), text(name, " ", unit.id.value, " ", unit.body_.position));
        assert(world.holding.holder == 0);
    }
}

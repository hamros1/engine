/// The place for six against six: what is drawn is what is solid, nobody climbs a ledge from below, and computers find the point.
module engine.apps.studio.test.oldcrossing;

import engine.apps.studio.scenery : SceneryTables;
import engine.apps.studio.shapes : PieceKind;
import engine.assets.content : Content;
import engine.core.flags : Flags;
import engine.core.math : length, Vec3;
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
import std.algorithm : any;
import std.conv : text;
import std.math : PI;

private enum hold = ModeId(4);

private OwnState at(Vec3 position)
{
    OwnState state;
    state.body_.position = position;
    state.body_.medium = Medium.air;
    return state;
}

unittest // every solid thing is drawn where it is, in every set of content
{
    foreach (set; ["wow", "free"])
    {
        const place = Content.named("../..", set).at("old_crossing");
        const scene = place.load!SceneryTables;
        assert(scene.things.length == 1 && scene.things[0].position == Vec3.init);
        foreach (ref solid; place.load!MapTables.solids)
            assert(scene.pieces.any!((ref const piece) => piece.thing == scene.things[0].thing && piece.centre == solid.centre && piece.size == solid.size
                && piece.kind == (solid.kind == SolidKind.column ? PieceKind.column : PieceKind.box)), text(solid.id));
        // the circle under a target and that of the point lie on what is solid, and would vanish under anything thicker
        foreach (ref piece; scene.pieces)
            if (piece.thing == scene.things[0].thing && piece.centre.z < 0 && piece.centre.z + piece.size.z > 0)
                assert(piece.centre.z + piece.size.z <= 0.0041f, text(piece.id));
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

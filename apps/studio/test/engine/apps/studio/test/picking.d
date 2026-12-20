/// World clicks between rendered frames, through the same controls as the two windows.
module engine.apps.studio.test.picking;

import engine.apps.studio.fight : Fight;
import engine.apps.studio.test.online : Pair;
import engine.client.targeting : Candidate, PickFrame, Targeting;
import engine.client.view.moves : Moves;
import engine.core.input : InputEvent, MouseButton;
import engine.core.math : dot, Vec3;
import engine.game.control : OwnState;
import engine.game.defs : ClassId;
import engine.game.unit : UnitId;
import engine.scene.frame : Camera, Frame;
import std.math : tan;

private enum other = UnitId(2);
private enum float aspect = 16f / 9;

private float[2] pixel(Camera camera, Vec3 at)
{
    const to = at - camera.position;
    const half = dot(camera.forward, to) * tan(camera.height(aspect) / 2);
    return [800 + 450 * dot(camera.right, to) / half, 450 - 450 * dot(camera.up, to) / half];
}

private void mouse(Fight fight, bool down, float[2] at, MouseButton button = MouseButton.left)
{
    InputEvent event = {kind: down ? InputEvent.Kind.buttonDown : InputEvent.Kind.buttonUp,
        button: button, x: at[0], y: at[1]};
    assert(fight.handle(event));
}

private Pair players()
{
    return new Pair(false, ClassId(3), ClassId(4), 10, "free");
}

unittest // Between press and release the enemy moves, the camera turns and the window resizes.
{
    auto pair = players();
    auto fight = pair.windows[0];
    auto world = pair.connections[0].view.world;
    Frame frame;
    auto target = &world.unit(other).body_.position;
    target.y += 3;
    fight.advance(0, [1600, 900]);
    fight.show(frame, null, aspect);
    auto point = pixel(frame.camera, *target + Vec3(0, 0, 1));
    target.y -= 3;
    mouse(fight, true, point, MouseButton.right);
    InputEvent turn = {kind: InputEvent.Kind.turn, x: 400}; // quarter turn
    fight.handle(turn);
    fight.advance(0, [960, 1080]);
    fight.show(frame, null, 960f / 1080);
    mouse(fight, false, [0, 0], MouseButton.right);
    assert(!fight.screen.hasTarget);
    pair.run(1);
    assert(fight.screen.hasTarget && world.unit(UnitId(1)).attacking == other);

    mouse(fight, true, [5, 5]);
    mouse(fight, false, point);
    pair.run(1);
    assert(!fight.screen.hasTarget);
}

unittest // At a quarter wave the real shake lifts the camera by 0.04583 yd. A ray just
         // above the front foot from that camera passes below it from the resting one.
{
    auto pair = players();
    auto fight = pair.windows[0];
    auto world = pair.connections[0].view.world;
    Frame resting, shaken;
    fight.show(resting, null, aspect);
    fight.visuals.shake.start(150, 0.05f, 20);
    fight.visuals.shake.advance(0.0125f);
    fight.show(shaken, null, aspect);
    const feet = world.unit(other).body_.position;
    const point = pixel(shaken.camera, feet + Vec3(-0.5f, 0, 0.01f));
    auto view = PickFrame(resting.camera, [1600, 900], aspect, [Candidate(other, feet, true, true)]);
    const x = point[0] / 800 - 1, y = 1 - point[1] / 450;
    assert(!view.at(x, y, world));
    view.camera = shaken.camera;
    assert(view.at(x, y, world) == other);
    mouse(fight, true, point);
    fight.visuals.shake.advance(0.15f);
    fight.show(resting, null, aspect);
    mouse(fight, false, point);
    pair.run(1);
    assert(fight.screen.hasTarget);
}

unittest // A click before any render or after losing focus cannot select a body.
{
    auto pair = players();
    auto fight = pair.windows[0];
    mouse(fight, true, [800, 450]);
    mouse(fight, false, [800, 450]);
    pair.run(1);
    assert(!fight.screen.hasTarget);
    Frame frame;
    fight.show(frame, null, aspect);
    auto feet = pair.connections[0].view.world.unit(other).body_.position;
    auto point = pixel(frame.camera, feet + Vec3(0, 0, 1));
    mouse(fight, true, point);
    fight.handle(InputEvent(InputEvent.Kind.focusLost));
    mouse(fight, false, point);
    pair.run(1);
    assert(!fight.screen.hasTarget);
}

unittest // The old slot is reused both before release and before the next command step.
{
    auto pair = players();
    auto world = pair.connections[0].view.world;
    Camera camera = {position: Vec3(0, -3, 1)};
    auto view = PickFrame(camera, [1600, 900], aspect, [Candidate(other, Vec3(4, -3, 0), true, true)]);
    Targeting selecting;
    selecting.pressed = view.saved();
    const third = UnitId(3);
    const enters = Moves([UnitId(1), UnitId.init, other]);
    selecting.renumber(enters);
    selecting.picked = selecting.pressed.at(0, 0, world);
    assert(selecting.picked == third && view.candidates[0].id == other);
    selecting.renumber(Moves([UnitId(1), third]));
    assert(selecting.picked == other);
    selecting.renumber(Moves([UnitId(1), UnitId.init]));
    assert(!selecting.picked && !selecting.pressed.at(0, 0, world));
    view.camera.position = Vec3(2, 6, 1);
    view.candidates[0].feet = Vec3(10, 6, 0);
    assert(!view.at(0, 0, world)); // pillar at (6,6)
}

unittest // Between frames the owner passes a pillar. Only placing a camera there could
         // shorten its boom and start a glide. Clicking must leave the next frame identical.
{
    Camera follow(bool click)
    {
        auto pair = players();
        auto link = pair.connections[0];
        auto fight = pair.windows[0];
        Frame frame;
        fight.show(frame, null, aspect);
        if (click)
        {
            mouse(fight, true, [5, 5]);
            mouse(fight, false, [5, 5]);
        }
        OwnState state = link.client.world.own.state;
        const before = state.body_.position;
        state.body_.position = Vec3(9, 6, 0);
        link.client.world.own.reset(state);
        pair.run(1);
        assert(link.view.world.unit(UnitId(1)).body_.position.x == 9);
        state = link.client.world.own.state;
        state.body_.position = before;
        link.client.world.own.reset(state);
        pair.run(1);
        fight.show(frame, null, aspect);
        return frame.camera;
    }
    assert(follow(false) == follow(true));
}

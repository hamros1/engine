/// World clicks between rendered frames, through the same controls as the two windows.
module engine.apps.studio.test.picking;

import engine.apps.studio.fight : Fight;
import engine.apps.studio.test.online : Pair;
import engine.client.targeting : Candidate, PickFrame, Targeting;
import engine.client.view.moves : Moves;
import engine.core.input : InputEvent, Key, MouseButton;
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
    fight.play.actions.controls.camera.zoom(-11);           // from 9 yards the two rays are far enough apart
    fight.play.actions.controls.camera.pass(1);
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
    selecting.pressed = view.at(0, 0, world);
    const third = UnitId(3);
    const enters = Moves([UnitId(1), UnitId.init, other]);
    selecting.renumber(enters);
    selecting.picked = selecting.pressed;
    assert(selecting.picked == third && view.candidates[0].id == other);
    selecting.renumber(Moves([UnitId(1), third]));
    assert(selecting.picked == other);
    selecting.renumber(Moves([UnitId(1), UnitId.init]));
    assert(!selecting.picked && !selecting.pressed);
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

unittest // Two living enemies on one ray. Only the winner at button-down can receive the click.
{
    import engine.protocol : decode, Opcode;
    import wire = engine.protocol.messages;
    import std.conv : text;

    enum Change { removeWinner, enter, leave }
    foreach (nearFirst; [true, false])
    foreach (button; [MouseButton.left, MouseButton.right])
    foreach (beforeRelease; [true, false])
    foreach (change; [Change.removeWinner, Change.enter, Change.leave])
    {
        const description = text(nearFirst, " ", button, " ", beforeRelease, " ", change);
        auto pair = players();
        auto link = pair.connections[0];
        auto fight = pair.windows[0];
        Frame frame;
        fight.show(frame, null, aspect);
        const camera = frame.camera;
        const enemy = link.client.world.units[2];
        void add(ushort number, string name, Vec3 feet)
        {
            wire.SpawnUnit spawn = {tick: 41, unit: number, kind: enemy.kind, definition: enemy.definition,
                side: enemy.side, level: enemy.level, name: name, position: [feet.x, feet.y, feet.z],
                health: enemy.vitals.health, maxHealth: enemy.maxHealth, flags: enemy.flags};
            link.client.on(spawn);
        }
        void step()
        {
            fight.advance(1.0 / 60, [1600, 900]);
        }
        const ushort near = nearFirst ? 4 : 5, far = nearFirst ? 5 : 4;
        const offset = camera.position - Vec3(0, 0, 1);
        add(near, "Near", offset + camera.forward * 4);
        add(far, "Far", offset + camera.forward * 8);
        // Keep a successor for the winner's slot in either order.
        add(6, "Side", offset + camera.right * 3);
        step();
        fight.show(frame, null, aspect);
        assert(frame.camera == camera);
        const slot = link.view.local(near);
        mouse(fight, true, [800, 450], button);
        assert(!fight.screen.hasTarget);
        if (!beforeRelease)
            mouse(fight, false, [800, 450], button);
        if (change == Change.enter)
            add(3, "New", offset + camera.forward * 2);
        else
            link.client.on(wire.RemoveUnit(42, change == Change.leave ? 2 : near, wire.RemoveReason.outOfRange));
        step();
        assert(link.view.number(slot) != near);
        if (beforeRelease)
        {
            assert(!fight.screen.hasTarget);
            mouse(fight, false, [800, 450], button);
            step();
        }
        const survives = change != Change.removeWinner;
        assert(fight.screen.hasTarget == survives, description);
        if (survives)
            assert(fight.screen.target.name == "Near", description);
        ushort[] targets, attacks;
        foreach (ref event; pair.gate.poll(pair.seconds, &pair.matches.tickOf))
        {
            if (event.op == Opcode.setTarget)
                targets ~= decode!(wire.SetTarget)(event.body_).target;
            if (event.op == Opcode.setAttack)
                attacks ~= decode!(wire.SetAttack)(event.body_).target;
        }
        assert(targets == (survives ? [near] : []), description);
        assert(attacks == (survives && button == MouseButton.right ? [near] : []), description);
    }
}

unittest // A change of visibility can precede the next render. A stale body still occludes the farther one.
{
    auto pair = players();
    const world = pair.connections[0].view.world;
    Camera camera = {position: Vec3(0, -3, 1)};
    const near = Candidate(other, Vec3(4, -3, 0), true, true);
    const far = Candidate(UnitId(3), Vec3(8, -3, 0), true, true);
    foreach (nearFirst; [true, false])
    {
        auto view = PickFrame(camera, [1600, 900], aspect, nearFirst ? [near, far] : [far, near]);
        assert(view.at(0, 0, world) == other);
        view.renumber(Moves([UnitId(1), UnitId(3)]));
        assert(!view.at(0, 0, world));
    }
}

unittest // A quarter second and eight steps is a drag even if the press hit an enemy.
{
    foreach (button; [MouseButton.left, MouseButton.right])
    {
        auto pair = players();
        auto fight = pair.windows[0];
        auto world = pair.connections[0].view.world;
        Frame frame;
        fight.show(frame, null, aspect);
        auto point = pixel(frame.camera, world.unit(other).body_.position + Vec3(0, 0, 1));
        mouse(fight, true, point, button);
        InputEvent turn = {kind: InputEvent.Kind.turn, x: 8};
        fight.handle(turn);
        pair.run(15);
        assert(!fight.screen.hasTarget);
        mouse(fight, false, point, button);
        pair.run(1);
        assert(!fight.screen.hasTarget && !world.unit(fight.self).attacking);
    }
}

unittest // The pillar at (6, 6) is 3 yards wide. From (0, 6) one enemy stands behind it, 12 yards away. The line to the other, 19.3 away and 21.3 degrees to the side, passes its corner (4.5, 7.5) at y = 7.75
{
    import engine.game.cast_ : whyNot;
    import engine.game.events : CastFailure;
    import engine.game.space : isClear;

    auto pair = new Pair(false, ClassId(3), ClassId(4), 10, "free", others: [ClassId(4), ClassId(3)]);
    auto play = pair.windows[0].play;
    auto world = pair.connections[0].view.world;
    const own = play.own;
    UnitId[] enemies;
    foreach (ref unit; world.units)
        if (unit.id != own && unit.side != world.unit(own).side)
            enemies ~= unit.id;
    assert(enemies.length == 2);
    const near = enemies[0], far = enemies[1];
    void press(Key key)
    {
        foreach (kind; [InputEvent.Kind.keyDown, InputEvent.Kind.keyUp])
            pair.windows[0].handle(InputEvent(kind: kind, key: key));
    }
    void stand(Vec3 hidden, Vec3 other)
    {
        world.unit(own).body_.position = Vec3(0, 6, 0);
        world.unit(own).body_.facing = 0;
        world.unit(near).body_.position = hidden;
        world.unit(far).body_.position = other;
    }
    const behind = Vec3(12, 6, 0), clear = Vec3(18, 13, 0);
    stand(behind, clear);
    assert(!isClear(world, world.unit(own), world.unit(near)) && isClear(world, world.unit(own), world.unit(far)));
    foreach (_; 0 .. 3)
    {
        press(Key.tab);
        assert(play.targeting.target == far);
    }
    // An attack without a target takes the same one
    play.targeting = typeof(play.targeting).init;
    press(Key.t);
    assert(play.targeting.target == far);
    // It goes behind the pillar and stays the target, also when Tab finds nobody
    stand(behind, behind);
    press(Key.tab);
    assert(play.targeting.target == far);
    // The nearer one comes out: the next press has it, and a spell does not fail for sight
    stand(Vec3(11, 10, 0), clear);
    press(Key.tab);
    assert(play.targeting.target == near);
    foreach (row; world.rules.tables.classSpells)
        if (row.class_ == ClassId(3) && !world.rules.isPassive(row.spell))
            assert(whyNot(world, world.unit(own), row.spell, near, false) != CastFailure.notInSight);
}

unittest // A click takes whom one sees, Tab only whom a spell reaches. From (1, 0.5) the pillar at (6, 6) hides one at (7, 8.2): that line passes its middle at 0.57 yards, and it is 1.5 thick.
         // The camera is 19.7 yards behind, and its line passes the pillar at 1.8 yards. The other enemy stands open, 15 yards ahead
{
    import engine.core.math : length;
    import engine.game.space : isClear;
    import engine.game.world : World;

    auto pair = new Pair(false, ClassId(3), ClassId(4), 10, "free", others: [ClassId(4), ClassId(3)]);
    auto server = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
    const places = [Vec3(7, 8.2f, 0), Vec3(16, 0.5f, 0)];
    size_t placed;
    foreach (ref unit; server.units)
        if (unit.side == server.unit(UnitId(1)).side)
            unit.body_.position = unit.id == UnitId(1) ? Vec3(1, 0.5f, 0) : Vec3(-15, -12, 0);
        else
            unit.body_.position = places[placed++];
    server.unit(UnitId(1)).body_.facing = 0;
    pair.run(90);
    auto fight = pair.windows[0];
    auto world = pair.connections[0].view.world;
    const own = world.unit(fight.play.own);
    assert(length(own.body_.position - Vec3(1, 0.5f, 0)) < 0.05f && placed == 2);
    UnitId[2] who;
    foreach (i, at; places)
        foreach (ref unit; world.units)
            if (length(unit.body_.position - at) < 0.05f)
                who[i] = unit.id;
    assert(who[0] && who[1] && !isClear(world, own, world.unit(who[0])) && isClear(world, own, world.unit(who[1])));
    void tab()
    {
        foreach (down; [true, false])
            pair.key(0, Key.tab, down);
        pair.run(1);
    }
    tab();
    assert(fight.play.targeting.target == who[1]);
    Frame frame;
    fight.show(frame, null, aspect);
    const point = pixel(frame.camera, places[0] + Vec3(0, 0, 1));
    mouse(fight, true, point);
    mouse(fight, false, point);
    pair.run(1);
    assert(fight.play.targeting.target == who[0]);      // clicked, although no spell reaches them
    foreach (_; 0 .. 2)
    {
        tab();
        assert(fight.play.targeting.target == who[1]);
    }
}

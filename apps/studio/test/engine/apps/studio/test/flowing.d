/// Where the shorter jump and Dash in the air meet the clips, the weight and the reactions of the machine's trial: the real rules move the real bodies.
module engine.apps.studio.test.flowing;

import engine.apps.studio.scenery : assemble, SceneryTables;
import engine.apps.studio.tables : LookTables, visualsOf;
import engine.apps.studio.test.effects : bodyOf;
import engine.apps.studio.test.livingweapon : duel, order, play;
import engine.assets.content : Content;
import engine.assets.cooked : Meshes;
import engine.client.view.animator : Animator, Showing;
import engine.client.view.bearing : bearingOf;
import engine.client.view.carriage : Carriage;
import engine.client.view.fighter : Fighter;
import engine.client.view.motions : Motion;
import engine.client.view.reaction : From;
import engine.client.view.showing : showingOf;
import engine.core.flags : Flags;
import engine.core.math : length, Vec3;
import engine.game.control : Button, MoveInput;
import engine.game.defs : ClassId, SpellId;
import engine.game.step : Command, Move, UseSpell;
import engine.game.unit : Medium, UnitId;
import engine.game.world : World;
import engine.scene.frame : Fill;
import std.conv : text;
import std.math : abs, E;

private enum blade = ClassId(3), puncher = ClassId(5), me = UnitId(1), other = UnitId(2);
private enum dash = SpellId(70);
private enum east = MoveInput(0, Flags!Button(Button.forward), 0);

/// One body in one world, a picture for each step.
private struct Runner
{
    LookTables looks;
    World world;
    Fighter* fighter;
    Animator body_;
    Carriage carriage;
    Motion[] shown;                     /// one after the other
    float farthest = 0;                 /// yards that the hips were from over the feet, since it was last asked

    this(ClassId class_)
    {
        const content = Content.named("../..", "free");
        looks = content.load!LookTables;
        const scene = content.load!SceneryTables;
        foreach (ref row; scene.bodies)
            if (row.class_ == class_ && !row.look)
                fighter = assemble(new Meshes(content.files), looks.motions, row, scene.heldItems, (path, mesh, colour) => Fill.init, null, scene.classMotions);
        world = duel(class_);
        world.unit(me).body_.position = Vec3(-12, -3, 0);
        world.unit(other).body_.position = Vec3(14, 12, 0);
        body_ = bodyOf(fighter);
    }

    void step(Command[] commands...)
    {
        const before = world.unit(me).body_;
        play(world, 1, commands);
        const unit = &world.unit(me);
        body_.travel.grounded(before, unit.body_);
        auto now = showingOf(world, *unit, Motion.idle, visualsOf(looks).look(unit.class_).stance);
        body_.advance(now, 1.0f / 60);
        carriage.bearing.row = bearingOf(looks.classBearings, *unit);
        carriage.advance(now, body_.strikes, before.travel.forced, false, 1.0f / 60);
        if (!shown.length || shown[$ - 1] != body_.baseMotion)
            shown ~= body_.baseMotion;
        const away = length(carriage.bend(body_.hips).sway);
        farthest = away > farthest ? away : farthest;
    }

    Command runs(bool jumps = false) { return order(me, Move(Vec3(1, 0, 0), 0, jumps)); }
    bool flies() { return world.unit(me).body_.medium == Medium.air; }
}

unittest // A jump at a run is 44 steps, and the clip that goes up is longer, so nothing comes between it and the landing. The feet run on in the clips of the class.
{
    foreach (class_; [puncher, blade])
    {
        auto one = Runner(class_);
        foreach (_; 0 .. 40)
            one.step(one.runs);
        assert(one.fighter.motions.entries[Motion.run].variations[0].number == (class_ == puncher ? 103 : 5), text(one.fighter.motions.entries[Motion.run].variations[0].number));
        assert(one.fighter.motions.entries[Motion.jumpUp].variations[0].length > 44 * 1000 / 60);
        one.farthest = 0;
        one.step(one.runs(true));
        foreach (_; 0 .. 42)
            one.step(one.runs);
        assert(one.flies && one.body_.baseMotion == Motion.jumpUp && abs(one.body_.intoBase - 43 * 1000.0f / 60) < 0.01f);
        assert(one.farthest < 0.001f);                  // nothing hangs behind in the air
        one.step(one.runs);
        assert(!one.flies);
        // The rules stop a body for the one step in which it lands. Weight takes that for a stop: 9 yards a second for 1/60 s are 0.15 / e^(1/3) yards ahead
        assert(abs(one.farthest - (class_ == puncher ? 0.15f / E ^^ (1 / 3.0f) : 0)) < 0.001f, text(one.farthest));
        foreach (_; 0 .. 20)
            one.step(one.runs);
        one.farthest = 0;
        one.step(one.runs);
        assert(one.farthest < 0.01f && one.shown == [Motion.run, Motion.jumpUp, Motion.landStanding, Motion.run], text(one.farthest, one.shown));
    }
}

unittest // Hit in the air and then away with Dash: the body goes on giving way, since no step of its own ends it. After 250 ms, when the path is over, 0.239 of 34 degrees are gone again, and after 425 ms all of it
{
    auto one = Runner(blade);
    foreach (_; 0 .. 40)
        one.step(one.runs);
    one.step(one.runs(true));
    foreach (_; 0 .. 9)
        one.step(one.runs);
    one.shown = null;
    const row = one.carriage.reaction.start(one.looks.hitReactions, false, false, 10, From.front, showingOf(one.world, one.world.unit(me), Motion.idle), 0);
    assert(row && row.lean == 34);
    one.step(order(me, UseSpell(dash, me, 1, 0, east)));
    assert(one.flies && one.world.unit(me).body_.travel.remaining == 14);
    foreach (_; 0 .. 14)
        one.step();
    assert(one.flies && !one.world.unit(me).body_.travel.remaining);
    assert(abs(one.carriage.reaction.now.forward + 34 * (1 - 0.2393f)) < 0.01f, text(one.carriage.reaction.now));
    foreach (_; 0 .. 11)
        one.step();
    assert(one.flies && !one.carriage.reaction.now.any && one.shown == [Motion.jumpUp], text(one.shown));
}

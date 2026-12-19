/// The same missile through changes of visibility and delayed server answers.
module engine.apps.studio.test.projectiles;

import engine.apps.studio.scenery : assemble, SceneryTables;
import engine.apps.studio.screen : hudOf, looksOf;
import engine.apps.studio.sound : soundsOf;
import engine.apps.studio.tables : LookTables, visualsOf;
import engine.apps.studio.test.online : Pair;
import engine.assets.content : Content;
import engine.assets.sound : SoundData;
import engine.audio.mixer : Mixer;
import engine.client.input.controls : Controls;
import engine.client.speaker : Speaker;
import engine.client.view.fighter : Side;
import engine.client.view.moves : Moves;
import engine.client.view.presentation : Presentation;
import engine.client.view.stage : Stage;
import engine.client.view.visuals : Kind;
import engine.core.input : Key;
import engine.core.math : Vec3;
import engine.game.defs : ClassId, SpellId;
import engine.game.events;
import engine.game.unit : UnitId;
import engine.scene.frame : Frame, Fill;
import std.algorithm : any;
import std.conv : text;

private enum melee = ClassId(3), caster = ClassId(4), shard = SpellId(65);
private enum first = UnitId(1), second = UnitId(2), third = UnitId(3);

unittest // At 19 yards, compare an uninterrupted flight with entry or removal on the release frame and in flight.
{
    const content = Content.named("../..", "free");
    const looks = content.load!LookTables;
    const scene = content.load!SceneryTables;
    Side[] sides;
    foreach (ref row; scene.bodies)
        if (row.class_ == melee || row.class_ == caster)
            sides ~= Side(assemble(content.files, looks.motions, row, scene.heldItems, (path, mesh) => Fill.init), row.class_);
    Vec3[31] path; // 19 / 38 s is 30 ticks.
    foreach (change; 0 .. 3)
    {
        auto pair = new Pair(false, melee, caster, 19, "free");
        auto world = pair.connections[1].view.world;
        auto speaker = new Speaker(new Mixer, looks.sounds, looks.soundGroups, new SoundData[][](looks.sounds.length));
        auto view = new Presentation(new Stage(looks.weaponMotions, looks.spellMotions), looksOf(looks),
            hudOf(looks, content), looks.marks[0].picture, soundsOf(looks), speaker, visualsOf(looks));
        view.begin(world, second, sides);
        Controls controls;
        controls.facing = world.unit(second).body_.facing;
        view.press(shard, 1);
        const event = GameEvent(CastLaunched(second, shard, first));
        view.heard(event, true);
        auto fx = view.visuals;
        Vec3 hand;
        foreach (step; 1 .. path.length)
        {
            if ((change == 1 && step == 6) || (change == 2 && (step == 4 || step == 12)))
            {
                world.units = [world.units[0]] ~ world.units;
                world.units[0].body_.position.y += 3;
                world.units[1].id = second;
                world.units[2].id = third;
                view.arrange(third, [sides[0]] ~ sides, Moves([UnitId.init, first, second]));
            }
            if ((change == 1 && step == 12) || (change == 2 && (step == 6 || step == 14)))
            {
                world.units = world.units[1 .. $];
                world.units[0].id = first;
                world.units[1].id = second;
                view.arrange(second, sides, Moves([second, third]));
            }
            view.observe(controls, controls.facing);
            foreach (ref unit; world.units)
                view.feet(unit.id, unit.body_.position);
            view.advance(1f / 60);
            assert(fx.missiles.length == 1);
            const shot = fx.missiles[0];
            if (step == 6)
                assert(shot.release == "releaseLeft" && shot.at == hand && hand != Vec3.init,
                    text("case ", change, " hand ", hand, " release ", shot.at));
            if (step >= 6)
            {
                if (!change)
                    path[step] = shot.at;
                assert(shot.at == path[step]);
            }
            Frame frame;
            view.show(frame, controls, shot.target, 16f / 9);
            if (step == 5)
                hand = fx.points[shot.source.value - 1].leftHand;
        }
    }
}

unittest // 30 yards at 38 yd/s takes 48 ticks. Both views wait for the result across the 12 ticks of round trip.
{
    auto pair = new Pair(true, melee, caster, 30, "free");
    pair.key(1, Key.tab);
    pair.key(1, Key.digit1);
    bool[2] flying, hit;
    foreach (step; 1 .. 75)
    {
        pair.run(1);
        foreach (i, fight; pair.windows)
        {
            Frame frame;
            fight.show(frame, null, 16f / 9);
            auto fx = fight.visuals;
            if (fx.active.any!(v => v.row.kind == Kind.flash))
            {
                assert(flying[i] && !fx.missiles.length);
                if (!hit[i])
                    assert(step == 61, text(i, " first hit on ", step));
                hit[i] = true;
            }
            if (fx.missiles.any!(m => m.speed > 0))
            {
                assert(!hit[i]);
                flying[i] = true;
            }
            if ((flying[i] && !hit[i]) || step == 60)
                assert(fx.missiles.length == 1 && fx.missiles[0].speed > 0, text(i, " missing on ", step));
        }
    }
    assert(hit[0] && hit[1]);
}

unittest // The one second for a missing result starts after flight, measured from confirmation in either view.
{
    foreach (own; [false, true])
    foreach (yards; [3, 19, 30])
    {
        auto pair = new Pair(false, melee, caster, yards, "free");
        auto fx = pair.windows[own].visuals;
        auto world = pair.connections[own].view.world;
        const launched = CastLaunched(second, shard, first);
        if (own)
        {
            fx.press(second, shard, 1);
            pair.run(12);
        }
        assert(fx.launch(launched, own, world));
        // At 38 yd/s, ceil(60 * max(5, yards) / 38) gives 8, 30 or 48 ticks.
        const ticks = yards == 3 ? 8 : yards == 19 ? 30 : 48;
        pair.run(60 + ticks - 1);
        assert(fx.missiles.length == 1);
        pair.run(1);
        assert(!fx.missiles.length && !fx.active.length);
        if (own)
            fx.press(second, shard, 2);
        assert(fx.launch(launched, own, world));
        pair.run(ticks);
        assert(fx.missiles.length == 1);
        assert(!fx.defer(SpellLanded(second, first, shard, Outcome.hit)));
        pair.run(1);
        assert(!fx.missiles.length);
        assert(fx.active.any!(v => v.row.kind == Kind.flash && v.age == 0));
    }
}

unittest // Two runners can close 21 yards over the 90 ticks of the global cooldown.
{
    foreach (own; [false, true])
    {
        auto pair = new Pair(false, melee, caster, 30, "free");
        auto fx = pair.windows[own].visuals;
        auto world = pair.connections[own].view.world;
        const launched = CastLaunched(second, shard, first);
        if (own)
            fx.press(second, shard, 1);
        assert(fx.launch(launched, own, world));
        pair.run(90);
        assert(fx.missiles.length == 1); // No result yet. The original deadline is tick 108.
        world.units[0].body_.position.x += 10.5f;
        world.units[1].body_.position.x -= 10.5f;
        if (own)
            fx.press(second, shard, 2);
        assert(fx.launch(launched, own, world));
        pair.run(15); // ceil(60 * 9 / 38). Tick 105 is before the first deadline.
        assert(fx.missiles.length == 1);
        assert(!fx.defer(SpellLanded(second, first, shard, Outcome.hit)));
        pair.run(1);
        assert(!fx.missiles.length);
        assert(fx.active.any!(v => v.row.kind == Kind.flash && v.age == 0));
    }
}

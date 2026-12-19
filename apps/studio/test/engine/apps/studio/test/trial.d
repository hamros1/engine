/// The replacement test uses only the rows and cooked files that ship in the checkout.
module engine.apps.studio.test.trial;

import engine.apps.studio.sound : speakerOf;
import engine.apps.studio.tables : arenaIn, barOf, knownClass, looksIn, rulesIn;
import engine.apps.studio.trial : trialFiles, trialIn;
import engine.assets.animation : BoneRole, find;
import engine.assets.cooked : readMesh, readSquare;
import engine.audio.mixer : Mixer;
import engine.client.sounds : Cue;
import engine.client.view.bodypose : BodyPose, sample, toMatrices;
import engine.client.view.motions : Motion, MotionSet;
import engine.core.bytes : WireException;
import engine.core.math : Mat4, Vec3;
import engine.game.auras : hasAura;
import engine.game.defs : AuraKind, Power, School;
import engine.game.mapdata : buildCollision, standingAt;
import engine.game.rules : Rules;
import engine.game.step : Command, step, UseSpell;
import engine.game.unit : UnitId;
import engine.game.world : World;
import std.algorithm : any;
import std.exception : assertThrown;
import std.math : abs;

private enum root = "../..";

unittest // An undisturbed duel, then a cast interrupted by the other player.
{
    assert(knownClass(root, true, "Elle/sable") && !knownClass(root, false, "Elle/sable"));
    assert(!knownClass(root, true, "Elle/mage"));
    const rules = new Rules(rulesIn(root, true));
    const looks = looksIn(root, true);
    const places = arenaIn(root, true);
    auto collision = buildCollision(places);
    assert(collision.isClear(Vec3(-10, 0, 1), Vec3(10, 0, 1)));
    assert(!collision.isClear(Vec3(-10, 6, 1), Vec3(10, 6, 1)));
    assert(!collision.isClear(Vec3(0, 0, 1), Vec3(23, 0, 1)));

    assert(looks.classes.length == 1 && looks.bars.length == 5 && rules.tables.weapons.length == 0);
    const hero = looks.classes[0].id;
    const bar = barOf(looks, hero);
    World duel()
    {
        auto world = new World(rules, collision, rules.tables.matchModes[0].id, 1);
        world.spawn(hero, 80, 0, standingAt(places, "west"));
        world.spawn(hero, 80, 1, standingAt(places, "east"));
        return world;
    }
    const a = UnitId(1), b = UnitId(2);
    Command castAt(UnitId from, size_t key, UnitId to)
    {
        return Command(from, typeof(Command.action)(UseSpell(bar[key - 1], to)));
    }
    auto world = duel();
    foreach (hit; 1 .. 7)
    {
        step(world, [castAt(a, 1, b)]);
        assert(world.unit(a).isCasting);
        // 1.5 s = 90 steps. Flight over 20 yards at 24 yd/s takes 50 more.
        foreach (_; 0 .. 139)
            step(world, []);
        assert(world.unit(b).health == 3600 - (hit - 1) * 600);
        step(world, []);
        assert(world.unit(b).health == 3600 - hit * 600);
    }
    assert(world.ended && world.unit(a).health == 3600);

    world = duel();
    step(world, [castAt(a, 1, b)]);
    step(world, [castAt(b, 4, a)]);
    assert(!world.unit(a).isCasting && (world.unit(a).lockedUntil[School.fire] - world.now).count == 180);

    world = duel();
    step(world, [castAt(a, 3, a), castAt(b, 2, a)]);
    assert(world.unit(a).health == 3600 && hasAura(world, world.unit(a), AuraKind.absorb));
    assert(world.unit(b).powers[Power.energy].whole == 75);
    foreach (_; 0 .. 60)
        step(world, []);
    step(world, [castAt(b, 1, a), castAt(a, 5, b)]);
    assert(hasAura(world, world.unit(b), AuraKind.root));
    foreach (_; 0 .. 140)
        step(world, []);
    assert(world.unit(a).health == 3600 - (375 + 600 - 720));
    foreach (_; 0 .. 4)
        step(world, []);
    assert(!hasAura(world, world.unit(b), AuraKind.root));
}

unittest // Files, markers, joints, UI and sound from the loose directory with no client installation.
{
    const looks = looksIn(root, true);
    const scene = trialIn(root);
    auto files = trialFiles(root);
    assert(scene.bodies[0].class_ == looks.classes[0].id);
    const bytes = files.read(scene.bodies[0].mesh);
    const mesh = readMesh(bytes);
    assert(mesh.bones.length == 65 && mesh.model.vertices.length == 8546 && mesh.model.indices.length == 13743 * 3);
    assertThrown!WireException(readMesh(bytes[0 .. $ - 1]));
    auto invalid = bytes.dup;
    invalid[4 .. 8] = 255;
    assertThrown!WireException(readMesh(invalid));
    invalid = bytes.dup;
    invalid[16 + 24] = 65;      // first vertex refers past the last joint
    assertThrown!WireException(readMesh(invalid));
    const set = MotionSet(looks.motions, mesh.clips);
    const run = set.entries[Motion.run].variations[0];
    assert(run.length == 933 && run.markers[0].at == 67 && run.markers[1].at == 533);
    const head = find(mesh.bones, BoneRole.head);
    assert(head > 0 && find(mesh.bones, BoneRole.spine) > 0);
    assert(abs(mesh.bones[head].pivot.z - 1.569 / 0.9144) < 0.001);
    BodyPose pose;
    Mat4[] matrices;
    const death = set.entries[Motion.dead].variations[0];
    sample(death, death.length, pose);
    toMatrices(mesh.bones, pose, 0, 0, matrices);
    assert(matrices[head].transformPoint(mesh.bones[head].pivot).z < 0.5);

    foreach (ref row; scene.scenery)
        assert(readMesh(files.read(row.mesh)).bones.length == 0);
    foreach (ref row; looks.widgets)
        if (row.picture.length)
            assert(readSquare(files.read(row.picture)).width == 128);
    foreach (ref row; looks.spellLooks)
        assert(readSquare(files.read(row.picture)).height == 128);
    foreach (ref row; looks.textStyles)
        assert(files.has(row.font));
    assert(readSquare(files.read(looks.marks[0].picture)).levels[0][(64 * 128 + 64) * 4 + 3] == 0);
    auto mixer = new Mixer;
    auto speaker = speakerOf(mixer, files, looks);
    speaker.play([Cue(looks.spellSounds[0].sound)], UnitId(1), 0, (UnitId id) @safe => Vec3.init);
    auto samples = new float[48_000];
    mixer.fill(samples);
    assert(samples.any!(s => abs(s) > 0.001));
}

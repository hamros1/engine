/// Our own meshes, pictures and sounds, with the rows that use them.
module engine.apps.studio.test.scenery;

import engine.apps.studio.scenery : SceneryTables;
import engine.apps.studio.sound : speakerOf;
import engine.apps.studio.tables : knownClass, LookTables;
import engine.assets.animation : BoneRole, find;
import engine.assets.content : Content;
import engine.assets.cooked : readMesh, readSquare;
import engine.audio.mixer : Mixer;
import engine.client.sounds : Cue;
import engine.client.view.bodypose : BodyPose, sample, toMatrices;
import engine.client.view.motions : Motion, MotionSet;
import engine.core.bytes : WireException;
import engine.core.math : Mat4, Vec3;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.unit : UnitId;
import std.algorithm : any, map;
import std.array : array;
import std.exception : assertThrown;
import std.math : abs;

unittest // what can be seen past on the court: open along the middle, columns on both sides, walls at the ends
{
    const content = Content.named("../..", "free");
    const collision = buildCollision(content.load!MapTables);
    assert(collision.isClear(Vec3(-10, 0, 1), Vec3(10, 0, 1)));
    assert(!collision.isClear(Vec3(-10, 6, 1), Vec3(10, 6, 1)));
    assert(!collision.isClear(Vec3(0, 0, 1), Vec3(23, 0, 1)));
    assert(knownClass(content, "Elle/rogue") && !knownClass(content, "Elle/queen") && !knownClass(content, "Elle"));
}

unittest // Files, markers, joints, UI and sound without WoW's files.
{
    const content = Content.named("../..", "free");
    const looks = content.load!LookTables;
    const scene = content.load!SceneryTables;
    auto files = content.files;
    assert(scene.bodies.map!(row => row.class_).array == looks.classes.map!(row => row.id).array && scene.daylight.length == 1);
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

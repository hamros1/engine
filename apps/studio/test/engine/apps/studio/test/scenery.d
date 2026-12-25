/// Our own meshes, pictures and sounds, with the rows that use them.
module engine.apps.studio.test.scenery;
import std.conv : text;

import engine.apps.studio.scenery : SceneryTables;
import engine.apps.studio.sound : speakerOf;
import engine.apps.studio.tables : LookTables;
import engine.assets.animation : BoneRole, find;
import engine.assets.content : Content;
import engine.assets.cooked : Meshes, readMesh, readSquare;
import engine.audio.mixer : Mixer;
import engine.client.sounds : Cue;
import engine.client.view.bodypose : BodyPose, sample, toMatrices;
import engine.client.view.fighter : bodyFor, Side;
import engine.client.view.motions : Motion, MotionSet;
import engine.core.bytes : WireException;
import engine.core.math : Mat4, Vec3;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.missionrows : MissionTables;
import engine.game.unit : UnitId;
import std.algorithm : any, canFind, filter, map;
import std.array : array;
import std.exception : assertThrown;
import std.math : abs;

unittest // what can be seen past on the court: open along the middle, columns on both sides, walls at the ends
{
    const content = Content.named("../..", "free");
    const collision = buildCollision(content.at.load!MapTables);
    assert(collision.isClear(Vec3(-10, 0, 1), Vec3(10, 0, 1)));
    assert(!collision.isClear(Vec3(-10, 6, 1), Vec3(10, 6, 1)));
    assert(!collision.isClear(Vec3(0, 0, 1), Vec3(23, 0, 1)));
}

unittest // Neither a pillar of the court, 3 yards from -7.5, 6, nor its wall of 4 yards, 16 to the north, stops the camera. The ground does, also behind the wall:
// from 2 yards up to 2 below, after half of the way
{
    const content = Content.named("../..", "free");
    const collision = buildCollision(content.at.load!MapTables);
    assert(collision.freeShare(Vec3(-10, 6, 1), Vec3(10, 6, 1)) == 1);
    assert(collision.freeShare(Vec3(0, 0, 1), Vec3(0, 50, 9)) == 1);
    assert(abs(collision.freeShare(Vec3(0, 0, 2), Vec3(0, 50, -2)) - 0.5f) < 0.001);
}

unittest // Where the camera can go out over a wall around the map, the ground is drawn as far as it goes
{
    import engine.client.camera : FollowCamera;
    import engine.game.mapdata : isSmall;
    import std.algorithm : max, maxElement;

    size_t open;
    foreach (set; ["free", "wow"])
    {
        const content = Content.named("../..", set);
        foreach (name; content.mapNames)
        {
            const place = content.at(name);
            const solids = place.load!MapTables.solids;
            const wide = solids.map!(one => max(one.size.x, one.size.y)).maxElement;
            // as long as half of the longest: it goes around the map, or is its ground
            if (!solids.any!(one => isSmall(one) && max(one.size.x, one.size.y) > wide / 2))
                continue;
            open++;
            const scene = place.load!SceneryTables;
            assert(scene.things.any!(thing => scene.pieces.any!(piece => piece.thing == thing.thing
                && piece.size.x * thing.scale >= wide + 2 * FollowCamera.farthest && piece.size.y * thing.scale >= wide + 2 * FollowCamera.farthest)), name);
        }
    }
    assert(open == 1);          // the court
}

unittest // Everybody with a body of their own has one that moves with the shared clips, and what burns in it shines. The mannequin has no colours that could
{
    const content = Content.named("../..", "free");
    const scene = content.at.load!SceneryTables;
    auto meshes = new Meshes(content.files);
    const clips = meshes.read("body.mesh").clips.length;
    const plain = meshes.read("body.mesh");
    assert(!plain.model.parts[0].material.shines && !plain.colours.levels.length);
    Side[] sides;
    string[] own = content.load!LookTables.bodyChanges.filter!(row => row.mesh.length).map!(row => row.mesh).array;
    foreach (ref row; scene.bodies)
    {
        sides ~= Side(null, row.class_, typeof(Side.bar).init, row.look);
        if (row.mesh != "body.mesh")
            own ~= row.mesh;
    }
    assert(own.canFind("narai_bare.mesh") && own.canFind("akari.mesh"));
    own ~= ["shrine_collar.mesh", "shed_shell.mesh", "coat_that_learned.mesh", "horned_mask.mesh"];       // clothes move with the same joints
    foreach (name; own)
    {
        const mesh = meshes.read(name);
        assert(mesh.bones.length == 65 && mesh.clips.length == clips && mesh.model.parts[0].material.shines, name);
        const colours = mesh.colours.levels[0];
        size_t shining;
        foreach (i; 0 .. mesh.colours.width)
        {
            assert([255, 191, 128].canFind(colours[i * 4 + 3]), name);     // none, half and all of its own light
            shining += colours[i * 4 + 3] == 128;
        }
        assert(shining && shining < 9, text(name, " ", shining));
    }
    foreach (ref person; content.load!MissionTables.people)
        if (person.look)
        {
            const theirs = bodyFor(sides, person.class_, [person.look.value]);
            assert(theirs.look == person.look && theirs.class_ == person.class_, person.name);
            assert(!bodyFor(sides, person.class_, null).look);
        }
}

unittest // Files, markers, joints, UI and sound without WoW's files.
{
    const content = Content.named("../..", "free");
    const looks = content.load!LookTables;
    const scene = content.at.load!SceneryTables;
    auto files = content.files;
    assert(scene.bodies.filter!(row => !row.look).map!(row => row.class_).array == looks.classes.map!(row => row.id).array && scene.daylight.length == 1);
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
    assert(run.length == 667 && run.markers[0].at == 67 && run.markers[1].at == 400, text(run));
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

unittest // Both hands use the same bone matrices as the skin. A bare body has no items.
{
    import engine.apps.studio.scenery : assemble;
    import engine.assets.animation : Marker;
    import engine.client.view.animator : closedFingers, Showing;
    import engine.client.view.stage : noWeapon, Stage;
    import engine.core.math : length;
    import engine.game.defs : Hand;
    import engine.game.events : Damaged, GameEvent, Outcome;
    import engine.scene.frame : AssetId, Fill;
    import std.algorithm : count, maxElement;

    const content = Content.named("../..", "free");
    const looks = content.load!LookTables;
    const scene = content.load!SceneryTables;
    auto files = content.files;
    auto meshes = new Meshes(files);
    const mage = assemble(meshes, looks.motions, scene.bodies[0], scene.heldItems, (path, mesh, colour) => Fill.init);
    const rogue = assemble(meshes, looks.motions, scene.bodies[1], scene.heldItems, (path, mesh, colour) => Fill.init);
    assert(mage.look.holds == [false, false] && mage.sounding.weapons == [noWeapon, noWeapon]);
    assert(rogue.look.holds == [true, true] && rogue.sounding.weapons == [7, 15]);
    const melee = assemble(meshes, looks.motions, scene.bodies[2], scene.heldItems, (path, mesh, colour) => Fill.init);
    const caster = assemble(meshes, looks.motions, scene.bodies[3], scene.heldItems, (path, mesh, colour) => Fill.init);
    assert(melee.look.holds == rogue.look.holds && melee.sounding.weapons == rogue.sounding.weapons);
    assert(caster.look.holds == mage.look.holds && caster.sounding.weapons == mage.sounding.weapons);
    const weapons = scene.heldItems.filter!(row => row.class_ == scene.bodies[1].class_).array;
    assert(weapons.length == 2);
    // Five fingers on each side, three joints and an end bone apiece.
    assert(closedFingers(rogue.bones, true, false).count(true) == 5 * 4);
    assert(closedFingers(rogue.bones, false, true).count(true) == 5 * 4);
    assertThrown(assemble(meshes, looks.motions, scene.bodies[1], scene.heldItems ~ scene.heldItems, (p, m, colour) => Fill.init));

    auto body_ = readMesh(files.read(scene.bodies[1].mesh));
    assert(body_.model.attachments.length == 2);
    foreach (i, ref point; body_.model.attachments)
    {
        // In metres, the two grips are 84.4 cm either side of the centre.
        const position = Vec3(-0.066f, i ? 0.844f : -0.844f, 1.399f) / 0.9144f;
        assert(point.id == i + 1 && length(point.position - position) < 0.0001f);
    }

    auto entries = rogue.motions.entries;
    // At 30 Hz, contact is at frames 8.55, 7.45, 13, 13, 13, 13 and 10 respectively.
    foreach (i, at; [285u, 248u, 433u, 433u, 433u, 433u, 333u])
    {
        const clip = entries[Motion.strikeEmpty + i].variations[0];
        assert(clip.markers[$ - 1] == Marker("hit", at));
    }

    Vec3[2] tips;
    foreach (i, ref row; weapons)
    {
        const weapon = readMesh(files.read(row.mesh));
        tips[i] = weapon.model.vertices.maxElement!(v => v.position.x).position;
        // Tip lengths from the original mesh origins, scaled into yards.
        assert(abs(tips[i].x - (i ? 0.981 * 0.45 : 1.409 * 0.54) / 0.9144) < 0.001);
    }
    const first = UnitId(1), other = UnitId(2);
    foreach (hand; [Hand.main, Hand.off])
    {
        auto stage = new Stage(looks.weaponMotions, looks.spellMotions);
        stage.add(rogue.look, 0);
        stage.add(rogue.look, 0);
        assert(stage.readyOf(first) == Motion.readyOneHand);
        auto units = [Showing.init, Showing.init];
        Damaged blow = {source: first, target: other, hand: hand, outcome: Outcome.parry};
        stage.heard([GameEvent(blow)]);
        const hit = hand == Hand.main ? 248 : 433;
        stage.advance(units, first, (hit - 1) / 1000.0f);
        assert(stage.results.length == 0 && stage.swings.length == 1 && stage.swings[0].hand == hand);
        stage.advance(units, first, 0.002f);
        assert(stage.results.length == 1 && stage.results[0].outcome == Outcome.parry);
        Mat4[] matrices;
        stage.show(units[0], first, matrices);
        const instances = rogue.instances(Vec3.init, 0, matrices);
        assert(instances.length == 3);
        foreach (i, ref point; body_.model.attachments)
        {
            assert(instances[i + 1].model == AssetId.of(weapons[i].mesh));
            const held = instances[i + 1].place.transformPoint(Vec3.init);
            assert(length(held - matrices[point.bone].transformPoint(point.position)) < 0.0001f);
        }
        // Blade tips at contact face forward. The striking hand changes, the weapons do not.
        const tip = instances[1 + hand].place.transformPoint(tips[hand]);
        assert(tip.x > (hand == Hand.main ? 1.4f : 0.75f));
        // A parry brings the main blade across the torso, pointing above its hilt.
        stage.show(units[1], other, matrices);
        const guard = rogue.instances(Vec3.init, 0, matrices);
        const hilt = guard[1].place.transformPoint(Vec3.init);
        const raised = guard[1].place.transformPoint(tips[Hand.main]);
        assert(hilt.y < 0 && raised.y > 0 && raised.z > hilt.z);
    }
}

unittest // A body that brings its own colours has the joints and points of the mannequin, and shares its clips
{
    const content = Content.named("../..", "free");
    const scene = content.load!SceneryTables;
    auto files = content.files;
    auto meshes = new Meshes(files);
    const plain = meshes.read(scene.bodies[0].mesh);
    const bytes = files.read(scene.bodies[2].mesh);
    const own = meshes.read(scene.bodies[2].mesh);
    assert(readMesh(bytes).clips.length == 0 && plain.clips.length == 57 && own.clips is plain.clips);  // neither stored nor loaded twice
    assert(plain.colours.levels.length == 0 && plain.model.vertices[0].uv.x == 0);
    assert(own.bones.length == plain.bones.length);
    foreach (i, ref bone; own.bones)
        assert(bone.parent == plain.bones[i].parent && bone.role == plain.bones[i].role && abs(bone.pivot.z - plain.bones[i].pivot.z) < 0.0001f);
    assert(own.model.attachments.map!(a => a.bone).array == plain.model.attachments.map!(a => a.bone).array);

    // 6179 corners and 9534 triangles. Then 20 colours of four bytes, and one byte for each corner that says which.
    enum colours = 16 + 6179 * 32 + 9534 * 12;
    assert(own.model.vertices.length == 6179 && own.model.indices.length == 9534 * 3);
    assert(bytes[colours .. colours + 2] == [20, 0] && own.colours.width == 20 && own.colours.levels[0].length == 20 * 4);
    foreach (i, ref vertex; own.model.vertices)
        assert(abs(vertex.uv.x * 20 - bytes[colours + 2 + 20 * 4 + i] - 0.5f) < 0.001f);
    auto bad = bytes.dup;
    bad[colours + 2 + 20 * 4] = 20;     // the first corner names a colour that is not there
    assertThrown!WireException(readMesh(bad));
    bad = bytes.dup;
    bad[colours + 1] = 2;               // more than 256
    assertThrown!WireException(readMesh(bad));
}

unittest // Clips go only to a body with the same joints in the same places, and only from a mesh that has its own
{
    import engine.assets.files : LayeredSource, MemorySource;
    import std.algorithm : canFind;
    import std.exception : collectExceptionMsg;

    auto files = Content.named("../..", "free").files;
    enum taker = "living_weapon_melee.mesh", giver = "body.mesh";
    const bytes = files.read(taker);
    string refusal(string path, const(ubyte)[] changed)
    {
        auto meshes = new Meshes(new LayeredSource([files, new MemorySource([path: changed.idup])]));
        return collectExceptionMsg!WireException(meshes.read(taker));
    }
    assert(refusal(taker, bytes) is null);
    // Header, corners, triangles, 20 colours and one for each corner. A joint has 15 bytes: parent, place and role.
    enum joints = 16 + 6179 * 32 + 9534 * 12 + 2 + 20 * 4 + 6179;
    auto moved = bytes.dup;
    moved[joints + 15 * 7 + 2 + 2] ^= 0x10;     // 1/8 of its x
    assert(refusal(taker, moved).canFind("cannot take the clips of body.mesh: joint 7 differs"), refusal(taker, moved));
    auto turned = bytes.dup;
    turned[joints + 15 * 7] = 0;                // hangs from the root
    assert(refusal(taker, turned).canFind("joint 7 differs"));
    assert(refusal(giver, files.read("dagger.mesh")).canFind("that has none of its own"));
    assert(refusal(giver, bytes).canFind("that has none of its own"));      // not passed on
}

unittest // The old format, missing joints and duplicate attachment ids are refused.
{
    const content = Content.named("../..", "free");
    auto files = content.files;
    const bytes = files.read("body.mesh");
    auto bad = bytes.dup;
    bad[3] = '1';
    assertThrown!WireException(readMesh(bad));
    // Header, vertices, triangle indices, the count of colours, bones and the count of points.
    enum first = 16 + 8546 * 32 + 13743 * 12 + 2 + 65 * 15 + 2;
    bad = bytes.dup;
    bad[first + 4] = 65;
    assertThrown!WireException(readMesh(bad));
    bad = bytes.dup;
    bad[first + 18] = bad[first];
    assertThrown!WireException(readMesh(bad));
}

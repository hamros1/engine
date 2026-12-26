/// A fight takes little new memory, since collecting it stops the whole program; and what is kept from picture to picture belongs to nobody who shows it later.
module engine.apps.studio.test.keptmemory;

import core.memory : GC;
import engine.apps.studio.fight : Fight;
import engine.apps.studio.scenery : assemble, SceneryTables;
import engine.apps.studio.screen : hudOf, looksOf;
import engine.apps.studio.sound : soundsOf;
import engine.apps.studio.tables : barOf, LookTables, spellNamesIn, visualsOf;
import engine.apps.studio.test.tooltips : testFonts;
import engine.apps.studio.workshop : Workshop;
import engine.apps.studio.world : Place;
import engine.assets.content : Content;
import engine.assets.cooked : Meshes;
import engine.assets.sound : SoundData;
import engine.audio.mixer : Mixer;
import engine.client.builder.rows : BuildRows;
import engine.client.quiet : isQuiet;
import engine.client.speaker : Speaker;
import engine.client.view.attachments : leftBehind, Points;
import engine.client.view.fighter : Side;
import engine.client.view.stage : Stage;
import engine.core.input : InputEvent, Key;
import engine.core.math : Mat4, Vec3;
import engine.core.placing : Piece, Placing;
import engine.core.random : Random;
import engine.game.builtmap : BuiltMap;
import engine.game.defs : ModeId, Tables;
import engine.game.mapdata : buildCollision, MapTables, standingAt;
import engine.game.mind : Mind;
import engine.game.minds : mindOf;
import engine.game.rounds : isBreak, isPause;
import engine.game.rules : Rules;
import engine.game.world : World;
import engine.scene.effects : Triangles;
import engine.scene.frame : Fill, Frame, Instance;
import std.conv : text;

/// How much more memory is held after this. A counter of what is taken would miss a list that grows where it lies.
private ulong taken(scope void delegate() work)
{
    GC.collect();
    GC.disable();
    scope (exit)
        GC.enable();
    const before = GC.stats.usedSize;
    work();
    return GC.stats.usedSize - before;
}

unittest // Six against six over one place, all played by computers but one. It is quiet between the rounds and never while they fight
{
    const content = Content.named("../..", "free");
    const rows = content.load!LookTables;
    const scene = content.load!SceneryTables;
    const rules = new Rules(content.load!Tables);
    const marks = content.at("old_crossing").load!MapTables;
    Place place = {collision: buildCollision(marks), mode: ModeId(4)};
    place.starts = [standingAt(marks, "west"), standingAt(marks, "east")];
    auto hud = hudOf(rows, content);
    hud.resize(1600, 900, testFonts(rows));
    auto speaker = new Speaker(new Mixer, rows.sounds, rows.soundGroups, new SoundData[][](rows.sounds.length));
    auto meshes = new Meshes(content.files);
    Side[] sides;
    foreach (ref row; scene.bodies)
        if (!row.look && sides.length < 6)
            sides ~= Side(assemble(meshes, rows.motions, row, scene.heldItems, (path, mesh, colour) => Fill.init), row.class_, barOf(rows, row.class_));
    assert(sides.length == 6);
    sides ~= sides;
    Mind[] minds;
    foreach (i, ref side; sides[1 .. $])
        minds ~= mindOf(rows, side.class_, rules, Random(7 + i));
    auto fight = new Fight(&place, rules, sides, spellNamesIn(content, rows), Vec3(-52, 0, 5),
        () => new Stage(rows.weaponMotions, rows.spellMotions, rows.bodyStrains, rows.hitReactions), looksOf(rows), hud, rows.marks[0].picture,
        soundsOf(rows), speaker, null, visualsOf(rows), 1, minds, 6);
    void key(Key which, bool down)
    {
        InputEvent event = {kind: down ? InputEvent.Kind.keyDown : InputEvent.Kind.keyUp, key: which};
        fight.handle(event);
    }
    Frame frame;
    void picture()
    {
        fight.advance(1.0 / 60, [1600, 900]);
        fight.show(frame, null, 16 / 9.0f);
        fight.over(Mat4.init);
    }

    picture();
    assert(isBreak(fight.play.world) && !isPause(fight.play.world) && isQuiet(fight.play));
    key(Key.w, true);
    assert(!isQuiet(fight.play));               // a key is held
    key(Key.w, false);
    key(Key.o, true);
    key(Key.o, false);
    while (isBreak(fight.play.world))
        picture();
    foreach (_; 0 .. 60 * 10)                   // they meet, and everything has the room that it needs
        picture();
    enum pictures = 60 * 30;
    const sum = taken({
        foreach (_; 0 .. pictures)
        {
            picture();
            assert(!isQuiet(fight.play) || isBreak(fight.play.world));
        }
    });
    enum most = 112 * 1024;     // ours: a fifth more than the 92 KB that were measured on 26 December 2026. With nothing but the bones of the bodies taken anew it was 186 KB
    assert(sum / pictures <= most, text(sum / pictures, " bytes in a picture of a fight: keep the memory from picture to picture instead of taking it anew"));
}

unittest // What stands in a built world is told anew in every picture, in the memory of the last one: 1,500 things of 150 bytes and more would be over 200 KB
{
    const content = Content.named("../..", "free"), island = content.at("inner_world"), looks = content.load!LookTables;
    const rows = island.load!BuildRows;
    const ground = buildCollision(island.load!MapTables);
    auto hud = hudOf(looks, content);
    hud.resize(1600, 900, testFonts(looks));
    auto workshop = new Workshop(null, null, island, content.load!SceneryTables.pieces, ground, new BuiltMap(ground, rows.world));
    auto builder = workshop.alone(hud, () => World.init);
    builder.site.place([Piece(16, Placing([500, 0, 0], [0, 0, 0], 100))]);
    auto things = new Instance[1500];
    Triangles effects;
    void show()
    {
        Frame frame = {instances: things};
        builder.show(frame, effects);
        assert(frame.instances.length == 1501);
    }
    show();
    enum pictures = 200;
    const each = taken({ foreach (_; 0 .. pictures) show(); }) / pictures;
    assert(each <= 1024, text(each));
}

unittest // Whatever a body leaves behind stands as it stood, also when the next picture has filled the same memory with another pose
{
    Mat4[] bones = [Mat4.transform(Vec3(1, 0, 0)), Mat4.transform(Vec3(2, 0, 0))];
    Points now = {feet: Vec3(3, 4, 5), waist: Vec3(3, 4, 6), pose: bones, backFound: true};
    now.drawn = [Instance(bones: bones), Instance(bones: bones), Instance()];
    const then = leftBehind(now);
    bones[1] = Mat4.transform(Vec3(9, 0, 0));
    assert(now.drawn[0].bones[1] == bones[1]);
    assert(then.drawn.length == 3 && then.drawn[0].bones == [Mat4.transform(Vec3(1, 0, 0)), Mat4.transform(Vec3(2, 0, 0))]);
    assert(then.drawn[1].bones is then.drawn[0].bones && !then.drawn[2].bones.length);     // the clothes stand as the body does
    assert(then.feet == now.feet && then.waist == now.waist && then.backFound && !then.pose.length);
}

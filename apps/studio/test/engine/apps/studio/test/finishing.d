/// The picture at the end of somebody great, and what rises behind whoever stands still: when they come, when they go, and that nothing of the fight changes.
module engine.apps.studio.test.finishing;

import engine.apps.studio.fight : Fight;
import engine.apps.studio.scenery : assemble, BodyDef, SceneryTables;
import engine.apps.studio.screen : hudOf, looksOf;
import engine.apps.studio.sound : soundsOf;
import engine.apps.studio.tables : barOf, LookTables, spellNamesIn, visualsOf;
import engine.apps.studio.test.tooltips : testFonts;
import engine.apps.studio.world : Place;
import engine.assets.content : Content;
import engine.assets.cooked : Meshes;
import engine.assets.sound : SoundData;
import engine.audio.mixer : Mixer;
import engine.client.speaker : Speaker;
import engine.client.view.fighter : Side;
import engine.client.view.shadows : ShadowBody;
import engine.client.deedviews : seesTitle;
import engine.client.view.moves : Moves;
import engine.client.view.stage : Stage;
import engine.core.input : InputEvent, Key;
import engine.core.math : length, Mat4, Vec3;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.rounds : isBreak;
import engine.game.rules : Rules;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.scene.frame : Fill, Frame;
import std.algorithm : count, filter, map;
import std.array : array;
import std.conv : text;
import std.math : abs;

private enum melee = ClassId(3), curse = ClassId(9), healer = ClassId(11), narai = ClassId(13);

/// A fight without a window, up to the moment at which it begins.
private struct Hall
{
    Fight fight;
    ShadowBody[] shadows;
    const(Place)* place;
    Side[] sides;

    this(const ClassId[] ours, const ClassId[] theirs, float shake)
    {
        const content = Content.named("../..", "free");
        const rows = content.load!LookTables;
        const scene = content.load!SceneryTables;
        auto meshes = new Meshes(content.files);
        Side sideOf(ClassId class_)
        {
            foreach (ref row; scene.bodies)
                if (row.class_ == class_ && !row.look)
                    return Side(assemble(meshes, rows.motions, row, scene.heldItems, (path, mesh, colour) => Fill.init, rows.bodyChanges), class_, barOf(rows, class_));
            assert(0);
        }
        foreach (ref row; rows.shadows)
        {
            BodyDef def = {mesh: row.mesh, eyes: row.eyes};
            shadows ~= ShadowBody(row, assemble(meshes, rows.motions, def, null, (path, mesh, colour) => Fill.init));
        }
        auto hud = hudOf(rows, content);
        hud.resize(1280, 720, testFonts(rows));
        auto speaker = new Speaker(new Mixer, rows.sounds, rows.soundGroups, new SoundData[][](rows.sounds.length));
        sides = (ours ~ theirs).map!sideOf.array;
        place = new Place(null, buildCollision(content.at.load!MapTables));
        fight = new Fight(place, new Rules(content.load!Tables), sides, spellNamesIn(content, rows), Vec3(-5, -3, 0),
            () => new Stage(rows.weaponMotions, rows.spellMotions, rows.bodyStrains), looksOf(rows), hud, rows.marks[0].picture, soundsOf(rows), speaker, null, visualsOf(rows), shake, null, ours.length);
        while (isBreak(world))
            run(1);
        run(3);
    }

    World world() => cast(World) fight.play.world;

    void run(size_t frames)
    {
        foreach (_; 0 .. frames)
            fight.advance(1.0 / 60, [1280, 720]);
    }

    /// Somebody strikes somebody dead, as a step of the game would tell it.
    void kill(UnitId by, UnitId whom)
    {
        Hit blow = {source: by, target: whom, schools: Schools(School.physical), outcome: Outcome.hit, amount: 100_000_000};
        world.events = null;
        apply(world, blow);
        foreach (ref event; world.events)
            fight.play.describe(event);
    }

    Frame seen()
    {
        Frame frame;
        frame.sky.ink = 1.4f;
        fight.show(frame, null, 16 / 9f);
        return frame;
    }

    bool press(Key key)
    {
        InputEvent event = {kind: InputEvent.Kind.keyDown, key: key};
        return fight.handle(event);
    }
}

unittest // It waits for the last of them and 350 ms more, lasts 3 s, and gives the sky back. The one who struck stands nearest, also when it was a friend
{
    auto hall = Hall([melee, curse], [narai, narai], 1);
    const first = UnitId(1), friend = UnitId(2);
    hall.kill(first, UnitId(3));
    hall.run(60);
    assert(!hall.fight.play.finish.runs);           // the other one can still hurt somebody
    hall.kill(friend, UnitId(4));
    const units = text(hall.world.units.map!(unit => text(unit.health, unit.body_.position)));
    hall.run(20);
    assert(!hall.fight.play.finish.runs);           // 333 ms
    hall.run(2);
    assert(hall.fight.play.finish.runs);
    auto frame = hall.seen;
    assert(frame.black && frame.cut.open == 0 && frame.sky.night);
    const near = frame.instances.filter!(one => one.person).array;
    assert(near[0].model == hall.sides[1].fighter.model);       // the friend's own body comes first of those who live
    assert(frame.instances[0].model == hall.sides[3].fighter.model && !frame.instances[0].person);
    assert(!hall.fight.over(frame.camera.projection(16 / 9f)).triangles.length);
    hall.run(60);                                   // a second: the cut came at 0.75
    frame = hall.seen;
    assert(!frame.black && frame.cut.open > 0.85f && hall.fight.over(frame.camera.projection(16 / 9f)).triangles.length);
    hall.run(118);
    assert(hall.fight.play.finish.runs);
    hall.run(3);
    assert(!hall.fight.play.finish.runs && !hall.seen.sky.night && hall.seen.cut.open == 0);
    assert(units == text(hall.world.units.map!(unit => text(unit.health, unit.body_.position))));
}

unittest // Escape ends it at once. Any other key only from 1.15 s, when the cut at 0.75 has been seen, and only a new press: who holds a key sends no other
{
    foreach (key; [Key.escape, Key.tab])
    {
        auto hall = Hall([melee], [narai], 1);
        hall.kill(UnitId(1), UnitId(2));
        hall.run(25);
        assert(hall.fight.play.finish.runs);
        assert(hall.press(key) && hall.fight.play.finish.runs == (key != Key.escape));
        hall.run(60);                               // a second and 50 ms
        hall.press(key);
        assert(hall.fight.play.finish.runs == (key != Key.escape));
        hall.run(10);
        hall.press(key);
        assert(!hall.fight.play.finish.runs);
        hall.run(200);
        assert(!hall.fight.play.finish.runs);
    }
}

unittest // Escape leaves everything as it was: the target, the cast and the closed menu. Tab does what it always does: it takes the next target
{
    auto hall = Hall([curse], [narai, melee], 1);
    auto play = hall.fight.play;
    hall.kill(UnitId(1), UnitId(3));
    play.targeting.target = UnitId(2);
    hall.kill(UnitId(1), UnitId(2));
    hall.run(25);
    assert(play.finish.runs);
    const target = play.targeting.target, before = hall.world.unit(UnitId(1)).cast_;
    assert(hall.press(Key.escape) && !play.finish.runs);
    hall.run(5);
    assert(play.targeting.target == target && target == UnitId(2) && hall.world.unit(UnitId(1)).cast_ == before && !play.presentation.hud.menu.leaves);
    hall.press(Key.escape);                         // and the next one is an ordinary one again: it lets the target go
    hall.run(5);
    assert(!play.targeting.target);
}

unittest // Whoever is casting when a friend ends it goes on casting under the picture, and Escape does not stop that
{
    size_t tried;
    foreach (slot; 0 .. 10)
    {
        auto hall = Hall([healer, melee], [narai], 1);
        auto play = hall.fight.play;
        const spell = play.bar[slot].spell;
        if (!spell || hall.world.rules.spell(spell).castMs < 1000)
            continue;
        play.targeting.target = UnitId(1);
        hall.press(cast(Key)(Key.digit1 + slot));
        hall.run(6);
        if (!hall.world.unit(UnitId(1)).cast_.spell)
            continue;                               // that one is for enemies
        tried++;
        hall.kill(UnitId(2), UnitId(3));
        hall.run(25);
        assert(play.finish.runs);
        const cast_ = hall.world.unit(UnitId(1)).cast_;
        assert(hall.press(Key.escape) && !play.finish.runs);
        hall.run(6);
        assert(hall.world.unit(UnitId(1)).cast_ == cast_ && play.targeting.target == UnitId(1));
    }
    assert(tried);
}

unittest // The result waits until the picture is over, also when it is skipped, and then stands its whole 2.4 s
{
    foreach (skips; [false, true])
    {
        auto hall = Hall([melee], [narai], 1);
        auto banner = &hall.fight.play.presentation.hud.banner;
        hall.kill(UnitId(1), UnitId(2));
        hall.run(40);
        assert(hall.fight.play.finish.runs && !banner.isShown);
        if (skips)
            hall.press(Key.escape);
        while (hall.fight.play.finish.runs)
        {
            assert(!banner.isShown);
            hall.run(1);
        }
        hall.run(6);
        assert(banner.shown == "VICTORY");
        hall.run(130);
        assert(banner.isShown);
        hall.run(20);
        assert(!banner.isShown);
    }
}

unittest // Whoever struck leaves before it begins. The friend who gets their number is not drawn as the one who struck: the player is, and the friend stands behind
{
    auto hall = Hall([melee, curse, melee], [narai], 1);
    hall.kill(UnitId(2), UnitId(4));
    hall.fight.play.finish.arrange(Moves([UnitId(1), UnitId(3), UnitId(4)]));
    hall.run(25);
    auto frame = hall.seen;
    assert(hall.fight.play.finish.runs && frame.instances.filter!(one => one.person).front.model == hall.sides[0].fighter.model);
}

unittest // A player who lies dead when a friend ends it sees it too, on one knee behind the friend, and has it out of the way with Escape
{
    auto hall = Hall([melee, curse], [narai], 1);
    hall.kill(UnitId(3), UnitId(1));
    hall.kill(UnitId(2), UnitId(3));
    hall.run(25);
    assert(hall.fight.play.finish.runs && hall.seen.instances.filter!(one => one.person).front.model == hall.sides[1].fighter.model);
    hall.press(Key.escape);
    hall.run(2);
    assert(!hall.fight.play.finish.runs && !hall.world.unit(UnitId(1)).alive);
}

unittest // Another match begins, or the player comes back from outside: nothing of it is left
{
    auto hall = Hall([melee], [narai], 1);
    hall.kill(UnitId(1), UnitId(2));
    hall.run(25);
    assert(hall.fight.play.finish.runs);
    hall.press(Key.escape);
    hall.kill(UnitId(1), UnitId(2));
    hall.fight.play.fillBar(hall.sides[0].bar);
    hall.run(40);
    assert(!hall.fight.play.finish.runs && !hall.fight.play.finish.comes);
}

unittest // Whoever fell goes down after the cut, and still moves a tenth of a second before the end
{
    auto hall = Hall([melee], [narai], 1);
    hall.kill(UnitId(1), UnitId(2));
    hall.run(25);
    const(Mat4)[] pose() { return hall.seen.instances[0].bones.dup; }
    hall.run(60);
    const early = pose;
    hall.run(60);
    const middle = pose;
    hall.run(50);
    const late = pose;
    hall.run(4);
    assert(early != middle && middle != late && late != pose && hall.fight.play.finish.runs);
}

unittest // A pillar 3 yards wide and 8 high stands at 6, 6. A title 10 yards away behind it is not seen, and one that is 4.5 further to the side is: that line passes the middle at 2.5 yards
{
    auto hall = Hall([melee], [narai], 1);
    hall.world.unit(UnitId(1)).body_.position = Vec3(1, 6.5f, 0);
    hall.world.unit(UnitId(2)).body_.position = Vec3(11, 6.5f, 0);
    assert(!seesTitle(hall.world, UnitId(1), UnitId(2)) && seesTitle(hall.world, UnitId(1), UnitId(1)));
    hall.world.unit(UnitId(2)).body_.position = Vec3(11, 11, 0);
    assert(seesTitle(hall.world, UnitId(1), UnitId(2)));
}

unittest // Without shaking it is one still picture without a black frame, lines or a new drawing
{
    auto hall = Hall([melee], [narai], 0);
    hall.kill(UnitId(1), UnitId(2));
    hall.run(25);
    const before = hall.seen;
    hall.run(100);
    const after = hall.seen;
    assert(hall.fight.play.finish.runs && !before.black && !after.black && before.lines == 0 && after.lines == 0 && before.linesNumber == after.linesNumber);
    assert(before.camera == after.camera && before.cut == after.cut && before.cut.open > 0 && before.instances[1].bones == after.instances[1].bones);
}

unittest // Nobody else's fall is drawn so
{
    auto hall = Hall([melee], [curse], 1);
    hall.kill(UnitId(1), UnitId(2));
    hall.run(60);
    assert(!hall.fight.play.finish.runs);
}

unittest // After 8 s and 1.4 more it stands whole behind them, 2 yards higher and 1.1 behind. The seventh gets none, and a step takes it away in 350 ms
{
    auto hall = Hall([melee, melee, melee, melee, melee, melee, melee], [curse], 1);
    auto shadows = &hall.fight.play.shadows;
    shadows.bodies = hall.shadows;
    shadows.earned = [1, 1, 1, 1, 1, 1, 1];
    hall.run(600);
    assert(shadows.shareOf(UnitId(1)) == 0);            // never in a match
    *cast(uint*) cast(void*) &hall.world.mode = 0;
    shadows.clear();
    shadows.earned = [1, 1, 1, 1, 1, 1, 1];
    hall.run(478);
    assert(shadows.shareOf(UnitId(1)) == 0);
    hall.run(4 + 85);
    assert(shadows.shareOf(UnitId(1)) == 1 && shadows.shareOf(UnitId(6)) == 1 && shadows.shareOf(UnitId(7)) == 0);
    const all = hall.seen.instances.filter!(one => one.shade.w > 0).array;
    assert(all.length == 6 && abs(all[1].shade.w - 0.88f) < 1e-3 && all[0].shade.w < 0.3f);
    const own = hall.world.unit(UnitId(1)).body_.position, at = all[0].place.transformPoint(Vec3.init);
    assert(abs(length(at - own) - 1.1f) < 1e-3 && abs(all[0].place.transformPoint(Vec3(0, 0, 1.8f)).z - own.z - 3.8f) < 1e-3, text(at));
    hall.press(Key.w);
    hall.run(12);
    assert(shadows.shareOf(UnitId(1)) < 0.6f && shadows.shareOf(UnitId(1)) > 0.2f && shadows.shareOf(UnitId(2)) == 1);
    hall.run(100);
    assert(shadows.shareOf(UnitId(1)) == 0 && shadows.shareOf(UnitId(7)) == 1);     // and the seventh is among the nearest now
    hall.fight.play.presentation.hud.windows.shows.press(12);          // the line under those for what one shows
    hall.run(30);
    assert(!hall.seen.instances.count!(one => one.shade.w > 0));
}

/// A whole fight without a server.
module engine.apps.studio.test.fight;

import engine.apps.studio.fight : Fight;
import engine.apps.studio.world : Place;
import engine.client.view.fighter : Fighter, Side;
import engine.client.view.stage : Stage;
import engine.core.input : InputEvent, Key;
import engine.core.math : Vec3;
import engine.game.rules : Rules;

unittest // a whole fight in Nagrand Arena: tab, an ability, auto attacks, and somebody dies
{
    import engine.apps.studio.screen : hudOf, looksOf;
    import engine.apps.studio.sound : soundsOf, speakerOf;
    import engine.audio.mixer : Mixer;
    import engine.apps.studio.tables : LookTables, spellNamesIn;
    import engine.apps.studio.world : solidOf;
    import engine.assets.content : Content;
    import engine.game.defs : Tables;
    import engine.assets.animation : Bone, BoneMotion, BoneRole, Clip, Marker;
    import engine.client.view.motions : MotionSet;
    import engine.formats.client : clientFiles;
    import engine.formats.map : readMap;
    import engine.game.collision : CollisionMap;
    import engine.platform.files : localSetting, OpenFile;
    import std.algorithm : canFind;
    import std.stdio : writeln;

    const folder = localSetting("../..", "wow");
    if (folder == "")
    {
        writeln("SKIPPED: a fight in Nagrand Arena needs the client's folder in local/wow.txt");
        return;
    }
    const content = Content.named("../..");
    const looks = content.load!LookTables;
    auto files = clientFiles(name => &new OpenFile(folder ~ "/" ~ name).readAt);
    const map = readMap(files, "pvpzone05");
    Place place = {collision: new CollisionMap(solidOf(map), [])};
    Clip[] clips;
    foreach (ref def; looks.motions)
    {
        Clip clip = {number: def.clip, length: 1000, blend: 150, weight: 1, bones: new BoneMotion[2], markers: [Marker("hit", 400)]};
        clips ~= clip;
    }
    Fighter body_ = {bones: [Bone(-1, Vec3.init, BoneRole.root), Bone(0, Vec3.init, BoneRole.spine)], motions: MotionSet(looks.motions, clips), eyes: 1.9};
    import engine.apps.studio.tables : barOf;
    const sides = [Side(&body_, looks.classes[1].id, barOf(looks, looks.classes[1].id)), Side(&body_, looks.classes[0].id)];
    auto fight = new Fight(&place, new Rules(content.load!Tables), sides, spellNamesIn(content, looks), Vec3(4055, 2921, 14),
        () => new Stage(looks.weaponMotions, looks.spellMotions), looksOf(looks), hudOf(looks, content), looks.marks[0].picture,
        soundsOf(looks), speakerOf(new Mixer, files, looks));
    string[] told;
    fight.tell = (line) { told ~= line; };
    void press(Key key, bool down = true)
    {
        InputEvent event = {kind: down ? InputEvent.Kind.keyDown : InputEvent.Kind.keyUp, key: key};
        fight.handle(event);
    }

    press(Key.digit1);                      // too far away, but it finds the enemy
    fight.advance(0.1, [1600, 900]);
    assert(fight.play.targeting.target == Fight.other && told.length == 1);
    press(Key.w);
    foreach (i; 0 .. 80)                    // 1.3 s are 9 yards
        fight.advance(1.0f / 60, [1600, 900]);
    press(Key.w, false);
    foreach (i; 0 .. 60 * 60)
    {
        if (i % 60 == 0)
            press(Key.digit1);
        fight.advance(1.0f / 60, [1600, 900]);
    }
    assert(told.canFind!(line => line.canFind("auto attack")) && told.canFind("the other one died; R begins again"));
    assert(!fight.play.world.unit(Fight.other).alive && fight.play.world.unit(fight.play.own).alive);
    press(Key.r);
    assert(fight.play.world.unit(Fight.other).alive && !fight.play.targeting.target);
}

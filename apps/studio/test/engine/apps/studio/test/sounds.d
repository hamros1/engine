/// What is heard, on the real rows.
module engine.apps.studio.test.sounds;

import engine.apps.studio.sound : soundsOf;
import engine.apps.studio.tables : LookTables, spellNamesIn;
import engine.assets.content : Content;
import engine.assets.cooked : Meshes;
import engine.client.sounds : Cue, SoundGroup, SoundingBody, Sounds;
import engine.game.defs : Hand, SpellId, Tables;
import engine.game.events;
import engine.game.rules : Rules;
import engine.game.unit : UnitId;
import std.algorithm : map;
import std.array : array;

private enum mage = UnitId(1), rogue = UnitId(2);

private struct Hearing
{
    Sounds sounds;
    string[] names;
    SpellId[string] spells;

    /// The names of the sounds since the last time, with a dash for silence.
    string[] take()
    {
        auto list = sounds.cues.map!(cue => cue.sound ? names[cue.sound.value - 1] : "-").array;
        sounds.cues = null;
        return list;
    }
}

/// A mage in cloth with a sword, and a rogue in leather with a sword and a dagger. The player is the mage.
private Hearing hearing(string set = "")
{
    const content = Content.named("../..", set);
    const looks = content.load!LookTables;
    Hearing one;
    foreach (id, name; spellNamesIn(content, looks))
        one.spells[name] = id;
    one.names = content.namesIn("sounds");
    const SoundingBody[2] bodies = [SoundingBody([7, 255], 7), SoundingBody([7, 15], 8)];
    one.sounds = new Sounds(new Rules(content.load!Tables), soundsOf(looks), bodies.dup, mage);
    return one;
}

unittest // a cast of the player: a click, the loop, and at the launch no second click
{
    auto one = hearing;
    const frostbolt = one.spells["frostbolt"], lance = one.spells["ice_lance"];
    one.sounds.heard([GameEvent(CastStarted(mage, frostbolt, rogue, 2000))]);
    assert(one.sounds.cues[1].casting && one.take == ["pressSpell", "frostbolt_aim"]);
    one.sounds.heard([GameEvent(CastLaunched(mage, frostbolt, rogue)), GameEvent(SpellLanded(mage, rogue, frostbolt, Outcome.hit))]);
    assert(one.take == ["-", "frostbolt_launch", "frostbolt_land"]);
    one.sounds.heard([GameEvent(CastLaunched(mage, lance, rogue))]);
    assert(one.take == ["pressSpell", "-", "frostbolt_launch"]);            // both leave the hand with the same sound
    one.sounds.heard([GameEvent(CastStarted(rogue, frostbolt, mage, 2000)), GameEvent(CastStopped(rogue, frostbolt, mage))]);
    assert(one.take == ["frostbolt_aim", "-", "fizzle_frost"]);             // nobody hears the other one's button
    one.sounds.heard([GameEvent(CastFailed(mage, frostbolt, CastFailure.moving)), GameEvent(CastFailed(rogue, frostbolt, CastFailure.moving))]);
    assert(one.take == ["fizzle_frost"]);
}

unittest // auto attacks: what the weapon meets, and what is heard when it meets nothing
{
    auto one = hearing;
    Damaged blow = {source: rogue, target: mage, outcome: Outcome.critical, amount: 100, hand: Hand.off};
    one.sounds.swung(blow);
    assert(one.sounds.cues[0].own && one.sounds.cues[0].group == SoundGroup.swing && one.take == ["swing_light_critical"]);
    one.sounds.shown(blow);
    assert(one.take == ["dagger_flesh_critical", "hurtCritical"]);
    blow.outcome = Outcome.dodge;
    blow.amount = 0;
    one.sounds.swung(blow);
    one.sounds.shown(blow);
    assert(one.take == ["miss"]);
    blow.outcome = Outcome.parry;
    one.sounds.shown(blow);
    assert(one.take == ["parry_metal"]);
    blow.outcome = Outcome.hit;
    blow.absorbed = 100;
    one.sounds.shown(blow);
    assert(one.take == ["absorb", "miss"]);
}

unittest // steps: leather rustles and cloth does not. Two sounds of nothing in particular
{
    auto one = hearing;
    one.sounds.stepped(mage);
    assert(one.sounds.cues[0].group == SoundGroup.ownStep && one.take == ["step"]);
    one.sounds.stepped(rogue);
    assert(one.sounds.cues[1].group == SoundGroup.otherStep && one.take == ["rustle_leather", "step"]);
    one.sounds.selected(true, true);
    one.sounds.selected(false, false);
    assert(one.take == ["select", "deselect"]);
}

unittest // every ability on a bar can be heard
{
    import std.algorithm : canFind;

    const looks = Content.named("../..").load!LookTables;
    foreach (ref bar; looks.bars)
        assert(looks.spellSounds.canFind!(row => row.spell == bar.spell));
    foreach (i, ref sound; looks.sounds)
        assert(looks.soundFiles.canFind!(row => row.sound == sound.id));
}

unittest // Each Rogue button has its own pixels and produces a distinct, audible recording.
{
    import engine.apps.studio.sound : speakerOf;
    import engine.audio.mixer : Mixer;
    import engine.core.math : Vec3;
    import std.algorithm : any, find;
    import std.range : front;
    import std.math : abs;

    const content = Content.named("../..", "free");
    const looks = content.load!LookTables;
    auto files = content.files;
    const rules = new Rules(content.load!Tables);
    const names = spellNamesIn(content, looks);
    immutable(ubyte)[][] pictures;
    float[][] recordings;
    auto sounds = new Sounds(rules, soundsOf(looks), [SoundingBody([7, 15])], UnitId(1));
    foreach (ref row; looks.bars)
    {
        if (row.class_ != looks.classes[1].id)
            continue;
        const icon = looks.spellLooks.find!(s => s.spell == row.spell).front;
        const pixels = files.read(icon.picture);
        assert(!pictures.any!(p => p == pixels), names[row.spell]);
        pictures ~= pixels;

        const own = UnitId(1);
        sounds.heard([GameEvent(CastLaunched(own, row.spell, own))], true);
        auto mixer = new Mixer;
        auto speaker = speakerOf(mixer, files, looks);
        speaker.play(sounds.cues, own, 0, (UnitId id) @safe => Vec3.init);
        sounds.cues = null;
        auto samples = new float[48_000 * 2]; // one second, stereo
        mixer.fill(samples);
        assert(samples.any!(s => abs(s) > 0.001), names[row.spell]);
        assert(!recordings.any!(r => r == samples), names[row.spell]);
        recordings ~= samples;
    }
    assert(recordings.length == 11 && pictures.length == 11);
}

unittest // Free attack sounds distinguish contact from the launch.
{
    import engine.apps.studio.sound : speakerOf;
    import engine.audio.mixer : Mixer;
    import engine.core.math : Vec3;

    const content = Content.named("../..", "free");
    const looks = content.load!LookTables;
    auto files = content.files;
    auto one = hearing("free");

    // Studio may receive the launch and the result together. Mix both in one frame.
    float[] play(SpellId spell, Outcome outcome)
    {
        one.sounds.heard([GameEvent(CastLaunched(rogue, spell, mage)),
            GameEvent(SpellLanded(rogue, mage, spell, outcome))], true);
        auto mixer = new Mixer;
        auto speaker = speakerOf(mixer, files, looks);
        speaker.play(one.sounds.cues, mage, 0, (UnitId id) @safe => Vec3.init);
        auto samples = new float[48_000 * 2];
        mixer.fill(samples);
        return samples;
    }

    foreach (name; ["sinister_strike", "eviscerate", "rupture", "kidney_shot", "cheap_shot", "kick"])
    {
        const spell = one.spells[name];
        const impact = name == "kick" ? "footstep00" : "sword_impact";
        const miss = play(spell, Outcome.miss);
        assert(one.take == ["-", name], name);
        const dodge = play(spell, Outcome.dodge);
        assert(one.take == ["-", name] && dodge == miss, name);
        foreach (outcome; [Outcome.hit, Outcome.critical])
        {
            const hit = play(spell, outcome);
            assert(one.sounds.cues[1].at == rogue && one.sounds.cues[$ - 1].at == mage, name);
            assert(one.take == ["-", name, impact] && hit != miss, name);
        }
        const parry = play(spell, Outcome.parry);
        assert(one.take == ["-", name, "parry"] && parry != miss, name);
    }
}

unittest // An offline restart clears the target silently. Escape is a deliberate deselection.
{
    import engine.apps.studio.fight : Fight;
    import engine.apps.studio.scenery : assemble, SceneryTables;
    import engine.apps.studio.screen : hudOf, looksOf;
    import engine.apps.studio.sound : speakerOf;
    import engine.apps.studio.world : Place;
    import engine.audio.mixer : Mixer;
    import engine.client.sounds : SoundEvent;
    import engine.client.view.fighter : Side;
    import engine.client.view.stage : Stage;
    import engine.core.input : InputEvent, Key;
    import engine.core.math : Vec3;
    import engine.game.mapdata : buildCollision, MapTables;
    import engine.scene.frame : Fill;
    import std.algorithm : find;
    import std.range : front;

    const content = Content.named("../..", "free");
    const looks = content.load!LookTables;
    const scene = content.load!SceneryTables;
    auto files = content.files;
    Place place = {collision: buildCollision(content.at.load!MapTables)};
    Side[] sides;
    auto meshes = new Meshes(files);
    foreach (ref row; scene.bodies)
        sides ~= Side(assemble(meshes, looks.motions, row, scene.heldItems, (path, mesh, colour) => Fill.init), row.class_);
    auto fight = new Fight(&place, new Rules(content.load!Tables), sides, spellNamesIn(content, looks), Vec3.init,
        () => new Stage(looks.weaponMotions, looks.spellMotions), looksOf(looks), hudOf(looks, content), looks.marks[0].picture,
        soundsOf(looks), speakerOf(new Mixer, files, looks));
    const sound = looks.eventSounds.find!(row => row.event == SoundEvent.deselect).front.sound;
    foreach (key; [Key.r, Key.escape])
    {
        InputEvent event = {kind: InputEvent.Kind.keyDown, key: Key.tab};
        assert(fight.handle(event));
        fight.advance(1.0 / 60, [1600, 900]);
        assert(fight.screen.hasTarget);
        uint count;
        fight.listen = (const Cue[] cues) {
            foreach (ref cue; cues)
                count += cue.sound == sound;
        };
        event.key = key;
        assert(fight.handle(event));
        fight.advance(1.0 / 60, [1600, 900]);
        assert(!fight.screen.hasTarget);
        assert(count == (key == Key.escape ? 1 : 0));
        fight.listen = (cues) {};
    }
}

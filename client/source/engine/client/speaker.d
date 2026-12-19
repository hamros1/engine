/// Plays what the list of sounds says: draws a file, and puts it where the unit is.
module engine.client.speaker;

import engine.assets.sound : SoundData;
import engine.audio.mixer : Listener, Mixer, Play;
import engine.client.sounds : Cue, SoundDef, SoundGroup, SoundGroupDef, SoundId;
import engine.core.math : Vec3;
import engine.core.random : Random;
import engine.client.view.moves : Moves;
import engine.game.unit : UnitId;
import std.math : cos, sin;

final class Speaker
{
    /// The files of one sound are drawn like cards, and the last one does not come twice in a row. SoundInterface2Internal.cpp:120
    private struct Pack
    {
        bool[] drawn;
        size_t last = size_t.max;

        size_t draw(ref Random random) @safe
        {
            uint left;
            foreach (i, gone; drawn)
                left += !gone && i != last;
            if (left == 0)
            {
                drawn[] = false;
                left = cast(uint) drawn.length - (last < drawn.length);
            }
            if (left == 0)
                return last = 0;
            uint wanted = random.below(left);
            foreach (i, ref gone; drawn)
                if (!gone && i != last && wanted-- == 0)
                {
                    gone = true;
                    return last = i;
                }
            assert(0);
        }
    }

    private Mixer mixer;
    private const(SoundDef)[] sounds;
    private const(SoundGroupDef)[] groups;
    private SoundData[][] files;            /// by the number of the sound, from 1
    private Pack[] packs;
    private uint[uint] casting;             /// what sounds for as long as a unit casts, by the unit
    private uint[] ending;                  /// stopped, but the mixer had no time to hear it
    private Random random;
    private bool silent;

@safe:

    this(Mixer mixer, const SoundDef[] sounds, const SoundGroupDef[] groups, SoundData[][] files)
    in (files.length == sounds.length)
    {
        this.mixer = mixer;
        this.sounds = sounds;
        this.groups = groups;
        this.files = files;
        foreach (variations; files)
            packs ~= Pack(new bool[variations.length]);
        random = Random(2);
    }

    /// Returns whether it is silent now.
    bool toggle()
    {
        silent = !silent;
        mixer.setVolume(silent ? 0 : 1);
        return silent;
    }

    /// Where gives the place of a unit. The player's feet and the way the camera looks say from where it is heard.
    void play(const Cue[] cues, UnitId own, float yaw, scope Vec3 delegate(UnitId) @safe where)
    {
        // WoW listens 2 yards behind the character and 4 above, but turned as the character is. Turned as the camera, left is left in the picture. Ours
        const ahead = Vec3(cos(yaw), sin(yaw), 0);
        mixer.listen(Listener(where(own) - ahead * 2 + Vec3(0, 0, 4), Vec3(ahead.y, -ahead.x, 0)));
        const late = ending;
        ending = null;
        foreach (id; late)
            stop(id);
        foreach (ref cue; cues)
        {
            if (cue.casting || !cue.sound)
                quiet(cue.at);
            if (cue.sound)
                start(cue, where);
        }
        foreach (unit, id; casting)
            mixer.move(id, where(UnitId(unit)));
    }

    /// Somebody came or left. What loops goes with its unit, and ends when that is gone.
    void arrange(const Moves moves)
    {
        uint[uint] kept;
        foreach (unit, id; casting)
        {
            if (const now = moves.now(UnitId(unit)))
                kept[now.value] = id;
            else
                stop(id);
        }
        casting = kept;
    }

    /// Ends what loops.
    void hush()
    {
        foreach (unit; casting.keys)
            quiet(UnitId(unit));
    }

    private void start(const ref Cue cue, scope Vec3 delegate(UnitId) @safe where)
    {
        const index = cue.sound.value - 1;
        if (files[index].length == 0)
            return;
        const def = &sounds[index];
        const group = groupOf(cue.group);
        Play play = {data: files[index][packs[index].draw(random)], sound: cue.sound.value, copies: def.copies, group: cast(ubyte) cue.group,
            limit: group.limit, gain: def.gain, loops: def.loops && cue.casting, near: def.near, far: def.far};
        if (def.spread > 0)
            play.pitch = 1 + def.spread * (random.below(2001) / 1000.0f - 1);
        if (cue.own)
        {
            play.priority = group.ownPriority;
            play.gain *= group.ownGain;
        }
        play.placed = cue.at && !(cue.own && (cue.group == SoundGroup.ownStep || cue.group == SoundGroup.rustle));
        if (play.placed)
            play.position = where(cue.at);
        const id = mixer.play(play);
        if (id && cue.casting)
            casting[cue.at.value] = id;
    }

    private void quiet(UnitId unit)
    {
        if (const id = unit.value in casting)
        {
            stop(*id);
            casting.remove(unit.value);
        }
    }

    private void stop(uint id)
    {
        if (!mixer.stop(id))
            ending ~= id;
    }

    private SoundGroupDef groupOf(SoundGroup group) const
    {
        foreach (ref row; groups)
            if (row.group == group)
                return row;
        return SoundGroupDef.init;
    }
}

@safe unittest // every file once before any comes again, and never one twice in a row
{
    auto random = Random(5);
    auto pack = Speaker.Pack(new bool[4]);
    size_t last = 9;
    uint[4] counts;
    foreach (i; 0 .. 4000)
    {
        const now = pack.draw(random);
        assert(now != last);
        last = now;
        counts[now]++;
    }
    foreach (count; counts)
        assert(count > 900 && count < 1100);
    auto single = Speaker.Pack(new bool[1]);
    foreach (i; 0 .. 3)
        assert(single.draw(random) == 0);
}

unittest // a loop begins with the cast, follows the unit, and ends with it
{
    import std.math : abs;

    immutable short[] half = () { auto s = new short[100]; s[] = 16_384; return s.idup; }();
    const SoundDef[1] sounds = [SoundDef(SoundId(1), 1, 8, 45, true)];
    auto mixer = new Mixer;
    auto speaker = new Speaker(mixer, sounds, null, [[SoundData(48_000, 1, half)]]);
    Vec3 place = Vec3(-2, 0, 4);            // in the listener, who is at the feet of unit 1 but behind and above
    Vec3 where(UnitId unit) @safe { return unit.value == 1 ? Vec3(0, 0, 0) : place; }
    float[2] heard()
    {
        float[960] frames;
        mixer.fill(frames);
        return frames[$ - 2 .. $];
    }

    Cue cue = {sound: SoundId(1), at: UnitId(2), casting: true};
    speaker.play([cue], UnitId(1), 0, &where);
    assert(abs(heard[0] - 0.35355) < 1e-3);
    place = Vec3(-2, 16, 4);                // to the left, where a fifth is left of it
    speaker.play(null, UnitId(1), 0, &where);
    const left = heard;
    assert(abs(left[0] - 0.1) < 1e-3 && abs(left[1]) < 1e-3);
    // unit 2 becomes unit 1 and goes on; then it leaves
    speaker.arrange(Moves([UnitId(2)]));
    speaker.play(null, UnitId(2), 0, (unit) @safe => unit.value == 1 ? place : Vec3(0, 0, 0));
    assert(abs(heard[0] - 0.1) < 1e-3);
    speaker.arrange(Moves([UnitId(2)]));
    speaker.play(null, UnitId(1), 0, &where);
    assert(heard == [0, 0]);

    speaker.play([cue], UnitId(1), 0, &where);
    assert(heard[0] > 0.05);
    Cue quiet = {at: UnitId(2)};
    speaker.play([quiet], UnitId(1), 0, &where);
    assert(heard == [0, 0]);
}

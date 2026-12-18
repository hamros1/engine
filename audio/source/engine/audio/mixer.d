/// Mixes up to 32 sounds and places them around the listener. One thread gives orders and another calls fill, which neither waits nor allocates.
module engine.audio.mixer;

import core.atomic : atomicLoad, atomicStore, MemoryOrder;
import engine.assets.sound : SoundData;
import engine.core.math : dot, length, Vec3;
import engine.platform.audio : audioRate;
import std.algorithm : clamp;
import std.math : cos, PI, sin;

/// What is played, and how. The samples must stay alive as long as the mixer does.
struct Play
{
    SoundData data;
    uint sound;                     /// its number
    ubyte copies = 3;               /// so many of this sound play at once
    ubyte group;
    ubyte limit;                    /// as many of this group play at once; 0: any number
    ubyte priority = 128;           /// when there is no room, the lower number gets it
    float gain = 1;
    float pitch = 1;
    bool loops;
    bool placed;                    /// in the world; else it is equally loud everywhere
    Vec3 position;
    float near = 8, far = 45;       /// yards: full to the first, silent from the second
}

struct Listener
{
    Vec3 position;
    Vec3 right = Vec3(0, -1, 0);    /// of length 1
}

/// How much is left of a sound at that distance. ComputeRolloff in WoW's SoundEngine.cpp.
float loudnessAt(float distance, float near, float far) pure nothrow @nogc @safe
{
    if (distance >= far)
        return 0;
    if (distance <= near)
        return 1;
    const rest = near / ((distance - near) * 4 + near), fadesFrom = far * 0.9f;
    return distance > fadesFrom ? rest * (1 - (distance - fadesFrom) / (far - fadesFrom)) : rest;
}

/// What is louder than the loudspeakers can be comes ever closer to 1, so that a crowd does not crackle. Below 0.8 nothing changes. Ours
private float limited(float sample) pure nothrow @nogc @safe
{
    import std.math : abs, tanh;

    enum float knee = 0.8f;
    const loud = abs(sample);
    if (loud <= knee)
        return sample;
    const result = knee + (1 - knee) * tanh((loud - knee) / (1 - knee));
    return sample < 0 ? -result : result;
}

unittest
{
    assert(limited(0.5) == 0.5 && limited(-0.8) == -0.8f && near(limited(1), 0.8 + 0.2 * 0.76159) && near(limited(-5), -1));
}

final class Mixer
{
    enum uint most = 32;                                /// WoW's number of voices
    private enum uint fading = 16;                      // places for those that were told to stop
    private enum float change = 1.0f / 240;             // by so much may a gain change in a frame: 5 ms from silent to full, against clicks

    private enum Order : ubyte { play, move, stop, listen, volume }

    private enum Kind : ubyte { sameSound, sameGroup, any }

    private struct Command
    {
        Order order;
        uint id;
        Play play;
        Listener listener;
        Vec3 position;
        float volume;
    }

    private struct Voice
    {
        uint id;                    /// 0: free
        Play play;
        double at = 0;              /// in frames of the sound
        float left = 0, right = 0;  /// as it is now
        bool ends;
    }

    private Command[256] commands;
    private shared uint written, read;
    private uint lastId;
    // only for the thread that fills
    private Voice[most + fading] voices;
    private Listener listener;
    private float volume = 1;

nothrow @nogc @safe:

    /// Returns a number to move or stop it with, or 0 when there are too many orders waiting. The sound may still be left out for want of room.
    uint play(const Play what)
    {
        if (++lastId == 0)
            lastId = 1;
        Command command = {order: Order.play, id: lastId, play: what};
        return give(command) ? lastId : 0;
    }

    void move(uint id, Vec3 position)
    {
        Command command = {order: Order.move, id: id, position: position};
        give(command);
    }

    /// Returns false when the order has to be given again later.
    bool stop(uint id)
    {
        Command command = {order: Order.stop, id: id};
        return give(command);
    }

    void listen(const Listener who)
    {
        Command command = {order: Order.listen, listener: who};
        give(command);
    }

    /// Of everything, from 0 to 1.
    void setVolume(float volume)
    {
        Command command = {order: Order.volume, volume: volume};
        give(command);
    }

    private bool give(const ref Command command)
    {
        const next = atomicLoad!(MemoryOrder.raw)(written);
        if (next - atomicLoad!(MemoryOrder.acq)(read) == commands.length)
            return false;
        commands[next % commands.length] = command;
        atomicStore!(MemoryOrder.rel)(written, next + 1);
        return true;
    }

    /// Frames of left and right. For the audio thread.
    void fill(scope float[] frames)
    {
        uint next = atomicLoad!(MemoryOrder.raw)(read);
        const end = atomicLoad!(MemoryOrder.acq)(written);
        for (; next != end; next++)
        {
            obey(commands[next % commands.length]);
            atomicStore!(MemoryOrder.rel)(read, next + 1);
        }
        frames[] = 0;
        foreach (ref voice; voices)
            if (voice.id)
                add(voice, frames);
        foreach (ref sample; frames)
            sample = limited(sample);
    }

    private void obey(const ref Command command)
    {
        final switch (command.order)
        {
        case Order.play:
            begin(command.id, command.play);
            break;
        case Order.move:
            foreach (ref voice; voices)
                if (voice.id == command.id)
                    voice.play.position = command.position;
            break;
        case Order.stop:
            foreach (ref voice; voices)
                if (voice.id == command.id)
                    voice.ends = true;
            break;
        case Order.listen:
            listener = command.listener;
            break;
        case Order.volume:
            volume = command.volume;
            break;
        }
    }

    private void begin(uint id, const ref Play play)
    {
        if (play.data.frames == 0)
            return;
        if (!makeRoom(Kind.sameSound, play, play.copies)
            || play.limit && !makeRoom(Kind.sameGroup, play, play.limit)
            || !makeRoom(Kind.any, play, most))
            return;
        foreach (ref voice; voices)
            if (!voice.id)
            {
                voice = Voice(id, play);
                return;
            }
    }

    /// When there are too many of a kind, the least important one ends, and of those the quietest. WoW always leaves out the new one instead, even the
    /// player's own hit for a stranger's. Returns whether there is room; whoever ends makes room in every other kind that the new one belongs to.
    private bool makeRoom(Kind kind, const ref Play play, uint limit)
    {
        uint count;
        Voice* least;
        foreach (ref voice; voices)
        {
            if (!voice.id || voice.ends || kind == Kind.sameSound && voice.play.sound != play.sound || kind == Kind.sameGroup && voice.play.group != play.group)
                continue;
            count++;
            if (!least || voice.play.priority > least.play.priority
                || voice.play.priority == least.play.priority && voice.left + voice.right < least.left + least.right)
                least = () @trusted { return &voice; }();       // voices does not move, and least does not leave this function
        }
        if (count < limit)
            return true;
        if (least.play.priority <= play.priority)
            return false;
        least.ends = true;
        return true;
    }

    private void add(ref Voice voice, scope float[] frames)
    {
        float left = 0, right = 0;
        if (!voice.ends)
            gainsOf(voice.play, left, right);
        const data = voice.play.data;
        const count = data.frames;
        const step = double(data.rate) / audioRate * voice.play.pitch;
        for (size_t i; i < frames.length; i += 2)
        {
            voice.left += clamp(left - voice.left, -change, change);
            voice.right += clamp(right - voice.right, -change, change);
            if (voice.ends && voice.left == 0 && voice.right == 0)
            {
                voice = Voice.init;
                return;
            }
            const here = cast(size_t) voice.at;
            const share = cast(float)(voice.at - here);
            const after = here + 1 < count ? here + 1 : voice.play.loops ? 0 : here;
            float sample(uint channel)
            {
                const a = data.samples[here * data.channels + channel], b = data.samples[after * data.channels + channel];
                return (a + (b - a) * share) / 32_768;
            }
            float first = sample(0), second = data.channels == 2 ? sample(1) : first;
            if (voice.play.placed)
                first = second = (first + second) / 2;
            frames[i] += first * voice.left;
            frames[i + 1] += second * voice.right;
            voice.at += step;
            if (voice.at >= count)
            {
                if (!voice.play.loops)
                {
                    voice = Voice.init;
                    return;
                }
                voice.at %= count;
            }
        }
    }

    /// Equally much power from wherever it comes.
    private void gainsOf(const ref Play play, out float left, out float right) const
    {
        float side = 0, gain = play.gain * volume;
        if (play.placed)
        {
            const way = play.position - listener.position;
            const distance = length(way);
            gain *= loudnessAt(distance, play.near, play.far);
            // close by it is in the middle, so that a step to the side does not throw it over. Ours
            side = clamp(dot(way, listener.right) / (distance > 2 ? distance : 2), -1.0f, 1.0f);
        }
        const angle = (side + 1) * float(PI) / 4;
        left = cos(angle) * gain;
        right = sin(angle) * gain;
    }
}

version (unittest)
{
    import std.math : abs;

    private bool near(float a, float b)
    {
        return abs(a - b) < 2e-4;
    }

    /// Always half as loud as can be.
    private Play steady(uint sound)
    {
        Play play = {data: SoundData(audioRate, 1, half), sound: sound, loops: true};
        return play;
    }

    private immutable(short)[] half = () { short[100] s = 16_384; return s.idup; }();

    /// The last frame after that many blocks of 10 ms.
    private float[2] after(Mixer mixer, uint blocks)
    {
        float[960] frames;
        foreach (i; 0 .. blocks)
            mixer.fill(frames);
        return frames[$ - 2 .. $];
    }

    private uint playing(const Mixer mixer)
    {
        uint count;
        foreach (ref voice; mixer.voices)
            count += voice.id && !voice.ends;
        return count;
    }
}

unittest // WoW's curve, by hand for a sound of 8 and 45 yards
{
    assert(loudnessAt(8, 8, 45) == 1 && near(loudnessAt(12, 8, 45), 8.0f / 24) && near(loudnessAt(16, 8, 45), 0.2));
    assert(near(loudnessAt(30, 8, 45), 8.0f / 96) && near(loudnessAt(42.75, 8, 45), 8.0f / 147 / 2) && loudnessAt(45, 8, 45) == 0);
}

unittest // where it comes from
{
    auto mixer = new Mixer;
    auto play = steady(1);
    mixer.play(play);
    auto frame = after(mixer, 1);
    assert(near(frame[0], 0.5 * 0.70711) && near(frame[1], frame[0]));
    mixer = new Mixer;
    play.placed = true;
    play.position = Vec3(0, -16, 0);                        // to the right
    const id = mixer.play(play);
    frame = after(mixer, 1);
    assert(near(frame[0], 0) && near(frame[1], 0.5 * 0.2));
    mixer.move(id, Vec3(16, 0, 0));                         // in front
    frame = after(mixer, 1);
    assert(near(frame[0], 0.1 * 0.70711) && near(frame[1], frame[0]));
    mixer.listen(Listener(Vec3(16, 0, 0), Vec3(0, 1, 0)));  // in the listener
    mixer.setVolume(0.5);
    frame = after(mixer, 1);
    assert(near(frame[0], 0.25 * 0.70711));
}

unittest // no clicks when it starts, stops and turns around, and nothing is left afterwards
{
    auto mixer = new Mixer;
    auto play = steady(1);
    play.placed = true;
    play.position = Vec3(0, 5, 0);
    const id = mixer.play(play);
    float[2] last = 0;
    foreach (block; 0 .. 30)
    {
        if (block == 10)
            mixer.move(id, Vec3(0, -5, 0));
        if (block == 20)
            mixer.stop(id);
        float[960] frames;
        mixer.fill(frames);
        for (size_t i; i < frames.length; i += 2)
        {
            assert(abs(frames[i] - last[0]) < 0.5 / 240 + 1e-5 && abs(frames[i + 1] - last[1]) < 0.5 / 240 + 1e-5);
            last = frames[i .. i + 2];
        }
    }
    assert(last == [0, 0] && mixer.playing == 0);
}

unittest // a sound ends by itself, sooner when it is higher
{
    immutable short[] second = new short[22_050].idup;
    foreach (pitch; [1.0f, 2.0f])
    {
        auto mixer = new Mixer;
        Play play = {data: SoundData(22_050, 1, second), pitch: pitch};
        mixer.play(play);
        after(mixer, cast(uint)(98 / pitch));
        assert(mixer.playing == 1);
        after(mixer, 4);
        assert(mixer.playing == 0);
    }
}

unittest // limits: three of one sound, as many as the group may have, 32 of all, and the player's own come first
{
    auto mixer = new Mixer;
    foreach (i; 0 .. 5)
        mixer.play(steady(1));
    after(mixer, 1);
    assert(mixer.playing == 3);
    foreach (i; 0 .. 20)
    {
        auto hit = steady(10 + i);
        hit.group = 1;
        hit.limit = 4;
        mixer.play(hit);
    }
    after(mixer, 1);
    assert(mixer.playing == 7);
    auto mine = steady(50);
    mine.group = 1;
    mine.limit = 4;
    mine.priority = 110;
    const id = mixer.play(mine);
    after(mixer, 2);
    assert(mixer.playing == 7);
    bool there;
    foreach (ref voice; mixer.voices)
        there |= voice.id == id;
    assert(there);
    foreach (i; 0 .. 60)
        mixer.play(steady(100 + i));
    after(mixer, 1);
    assert(mixer.playing == Mixer.most);
}

unittest // when nobody listens to the orders they are refused, not lost in the middle
{
    auto mixer = new Mixer;
    foreach (i; 0 .. 256)
        assert(mixer.play(steady(i)));
    assert(mixer.play(steady(1)) == 0 && !mixer.stop(1));
    after(mixer, 1);
    assert(mixer.stop(1));
}

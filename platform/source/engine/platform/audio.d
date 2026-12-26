/// The loudspeakers. They ask for samples, from a thread of their own.
module engine.platform.audio;

version (linux)
    public import engine.platform.linux.audio : AudioDevice;
else version (Windows)
    public import engine.platform.windows.audio : AudioDevice;

/// Fills in frames of two floats, left and right, from -1 to 1. It runs on the audio thread, which the garbage collector neither stops nor sees:
/// whatever it uses must be kept alive by somebody else.
alias FillAudio = void delegate(scope float[] interleaved) nothrow @nogc;

enum uint audioRate = 48_000;       /// frames in a second

static assert(is(typeof(new AudioDevice(FillAudio.init)) == AudioDevice));
static assert(is(typeof(AudioDevice.init.close()) == void));

unittest // silence, if there is anything to play it on
{
    import core.atomic : atomicLoad, atomicOp;
    import core.thread : Thread;
    import core.time : msecs;
    import std.stdio : writeln;

    static final class Silence
    {
        shared uint frames;

        void fill(scope float[] interleaved) nothrow @nogc
        {
            interleaved[] = 0;
            atomicOp!"+="(frames, cast(uint) interleaved.length / 2);
        }
    }
    auto silence = new Silence;
    AudioDevice device;
    try
        device = new AudioDevice(&silence.fill);
    catch (Exception problem)
    {
        writeln("SKIPPED: the loudspeakers: ", problem.msg);
        return;
    }
    Thread.sleep(200.msecs);
    device.close();
    device.close();
    const frames = atomicLoad(silence.frames);
    assert(frames > audioRate / 20 && frames < audioRate, "about 200 ms were asked for");
    Thread.sleep(20.msecs);
    assert(atomicLoad(silence.frames) == frames, "it goes on after it was closed");
}

/// Sound through ALSA. The library is looked for at run time, so that the program also starts without it.
module engine.platform.linux.audio;

import core.atomic : atomicLoad, atomicStore;
import core.sys.posix.dlfcn : dlclose, dlopen, dlsym, RTLD_NOW;
import core.thread.osthread : createLowLevelThread, joinLowLevelThread;
import core.thread.types : ThreadID;
import engine.platform.audio : audioRate, FillAudio;
import std.conv : text;
import std.string : fromStringz;

/// Plays until it is closed.
final class AudioDevice
{
    private enum uint framesAtOnce = 240;               // 5 ms
    private enum uint delay = 20_000;                   // millionths of a second that the system may hold back

    private void* library, device;
    private Functions alsa;
    private FillAudio fill;
    private ThreadID thread;
    private shared bool ends;

    /// Throws when there is nothing to play on.
    this(FillAudio fill)
    {
        this.fill = fill;
        library = dlopen("libasound.so.2", RTLD_NOW);
        if (!library)
            throw new Exception("there is no ALSA on this system");
        scope (failure)
            dlclose(library);
        static foreach (i, name; __traits(allMembers, Functions))
        {
            alsa.tupleof[i] = cast(typeof(alsa.tupleof[i])) dlsym(library, "snd_" ~ name);
            if (!alsa.tupleof[i])
                throw new Exception("ALSA has no snd_" ~ name);
        }
        enum playback = 0;
        check(alsa.pcm_open(&device, "default", playback, 0), "open the loudspeakers");
        scope (failure)
            alsa.pcm_close(device);
        enum floats = 14, interleaved = 3, mayConvert = 1;      // SND_PCM_FORMAT_FLOAT_LE, SND_PCM_ACCESS_RW_INTERLEAVED
        check(alsa.pcm_set_params(device, floats, interleaved, 2, audioRate, mayConvert, delay), "agree on a format");
        thread = createLowLevelThread(&play);
        if (thread == ThreadID.init)
            throw new Exception("no thread for the sound");
    }

    void close()
    {
        if (!device)
            return;
        atomicStore(ends, true);
        joinLowLevelThread(thread);
        alsa.pcm_close(device);
        dlclose(library);
        device = null;
    }

    private void play() nothrow
    {
        loop();
    }

    private void loop() nothrow @nogc
    {
        float[framesAtOnce * 2] samples = void;
        while (!atomicLoad(ends))
        {
            fill(samples[]);
            size_t done;
            while (done < framesAtOnce)
            {
                const written = alsa.pcm_writei(device, samples.ptr + done * 2, framesAtOnce - done);
                if (written >= 0)
                    done += written;
                else if (alsa.pcm_recover(device, cast(int) written, 1) < 0)
                    return;             // the loudspeakers are gone; the game goes on in silence
            }
        }
    }

    private void check(int result, string what)
    {
        if (result < 0)
            throw new Exception(text("could not ", what, ": ", alsa.strerror(result).fromStringz));
    }
}

private struct Functions
{
extern (C) nothrow @nogc:
    int function(void** pcm, const(char)* name, int stream, int mode) pcm_open;
    int function(void* pcm, int format, int access, uint channels, uint rate, int mayConvert, uint delay) pcm_set_params;
    ptrdiff_t function(void* pcm, const(void)* samples, size_t frames) pcm_writei;
    int function(void* pcm, int error, int silent) pcm_recover;
    int function(void* pcm) pcm_close;
    const(char)* function(int error) strerror;
}

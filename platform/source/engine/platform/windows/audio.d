/// Sound through WASAPI, in shared mode: other programs are heard too.
module engine.platform.windows.audio;

import core.atomic : atomicLoad, atomicStore;
import core.sys.windows.windows : CloseHandle, CreateEventW, HANDLE, INFINITE, SetEvent, Sleep, WaitForSingleObject;
import core.thread.osthread : createLowLevelThread, joinLowLevelThread;
import core.thread.types : ThreadID;
import engine.platform.audio : audioRate, FillAudio;
import engine.platform.windows.wasapi;
import std.conv : text, to;

/// Plays until it is closed. When the loudspeakers go or others are chosen, it goes on with those that Windows names then.
final class AudioDevice
{
    private enum uint framesAtOnce = 240;               // 5 ms
    private enum long delay = 200_000;                  // tenths of a microsecond that the system may hold back

    private FillAudio fill;
    private ThreadID thread;
    private HANDLE more, begun;                         // the system wants samples; the thread knows whether it can play
    private shared bool ends;
    private int problem;                                // of the first try
    private string where;
    private bool open;

    private IMMDeviceEnumerator devices;
    private IAudioClient client;
    private IAudioRenderClient output;
    private wchar[256] device = 0;                      // the name of the one that plays
    private uint room;                                  // frames in the system's buffer

    /// Throws when there is nothing to play on.
    this(FillAudio fill)
    {
        this.fill = fill;
        more = CreateEventW(null, false, false, null);
        begun = CreateEventW(null, false, false, null);
        thread = createLowLevelThread(&play);
        if (thread == ThreadID.init)
        {
            closeEvents();
            throw new Exception("no thread for the sound");
        }
        WaitForSingleObject(begun, INFINITE);
        if (problem < 0)
        {
            joinLowLevelThread(thread);
            closeEvents();
            throw new Exception(text("could not ", where, ": error ", (cast(uint) problem).to!string(16)));
        }
        open = true;
    }

    void close()
    {
        if (!open)
            return;
        atomicStore(ends, true);
        SetEvent(more);
        joinLowLevelThread(thread);
        closeEvents();
        open = false;
    }

    private void closeEvents()
    {
        CloseHandle(more);
        CloseHandle(begun);
    }

    // From here on everything runs on the thread of the sound.

    private void play() nothrow
    {
        loop();
    }

    private void loop() nothrow @nogc
    {
        enum manyThreads = 0;                           // COINIT_MULTITHREADED
        const started = CoInitializeEx(null, manyThreads);
        scope (exit)
            if (started >= 0)
                CoUninitialize();
        enum inProcess = 1;
        void* made;
        problem = CoCreateInstance(&deviceEnumeratorClassId, null, inProcess, &deviceEnumeratorKindId, &made);
        where = "ask for the loudspeakers";
        if (problem >= 0)
        {
            devices = cast(IMMDeviceEnumerator) made;
            problem = start();
        }
        const works = problem >= 0;
        SetEvent(begun);
        scope (exit)
        {
            stop();
            release(devices);
        }
        if (!works)
            return;

        uint task;
        auto urgent = AvSetMmThreadCharacteristicsW("Games", &task);     // or a busy computer makes it stutter
        scope (exit)
            if (urgent)
                AvRevertMmThreadCharacteristics(urgent);
        enum uint wait = 200, looksEvery = 5;           // milliseconds; the default device is asked for once a second
        uint quiet;
        long sinceLook;
        while (!atomicLoad(ends))
        {
            const came = WaitForSingleObject(more, wait) == 0;
            quiet = came ? 0 : quiet + 1;
            const filled = client ? feed() : -1;
            sinceLook += filled >= 0 && came ? filled : audioRate / looksEvery;
            const gone = filled < 0 || quiet >= looksEvery;
            if (!gone && sinceLook < audioRate)
                continue;
            sinceLook = 0;
            if (gone || isAnother())
            {
                stop();
                quiet = 0;
                if (start() < 0)
                    stop();                             // silence until there is something to play on again
            }
        }
    }

    /// Begins to play on what Windows plays on by default.
    private int start() nothrow @nogc
    {
        IMMDevice now;
        where = "find loudspeakers";
        int result = devices.GetDefaultAudioEndpoint(render, console, &now);
        if (result < 0)
            return result;
        scope (exit)
            now.Release();
        remember(now, device);
        enum inProcess = 1;
        void* made;
        where = "open the loudspeakers";
        result = now.Activate(&audioClientKindId, inProcess, null, &made);
        if (result < 0)
            return result;
        client = cast(IAudioClient) made;
        enum ushort frame = 2 * float.sizeof;
        const format = WaveFormat(floats, 2, audioRate, audioRate * frame, frame, 32, 0);
        where = "agree on a format";
        result = client.Initialize(shared_, byEvent | convert | convertWell, delay, 0, &format, null);
        if (result >= 0)
            result = client.SetEventHandle(more);
        if (result >= 0)
            result = client.GetBufferSize(&room);
        if (result >= 0)
            result = client.GetService(&renderClientKindId, &made);
        if (result < 0)
            return result;
        output = cast(IAudioRenderClient) made;
        where = "play";
        const filled = feed();
        return filled < 0 ? filled : client.Start();
    }

    private void stop() nothrow @nogc
    {
        if (client)
            client.Stop();
        release(output);
        release(client);
    }

    /// How many frames there was room for, or an error.
    private int feed() nothrow @nogc
    {
        uint waiting;
        int result = client.GetCurrentPadding(&waiting);
        if (result < 0)
            return result;
        int done;
        for (; waiting + framesAtOnce <= room; waiting += framesAtOnce)
        {
            ubyte* samples;
            result = output.GetBuffer(framesAtOnce, &samples);
            if (result < 0)
                return result;
            fill((cast(float*) samples)[0 .. framesAtOnce * 2]);
            result = output.ReleaseBuffer(framesAtOnce, 0);
            if (result < 0)
                return result;
            done += framesAtOnce;
        }
        return done;
    }

    /// Whether somebody has plugged in headphones, or chosen another device.
    private bool isAnother() nothrow @nogc
    {
        IMMDevice now;
        if (devices.GetDefaultAudioEndpoint(render, console, &now) < 0)
            return false;
        scope (exit)
            now.Release();
        wchar[256] name = 0;
        remember(now, name);
        return name != device;
    }

    private static void remember(IMMDevice device, ref wchar[256] name) nothrow @nogc
    {
        name[] = 0;
        wchar* id;
        if (device.GetId(&id) < 0)
            return;
        for (size_t i; i < name.length && id[i]; i++)
            name[i] = id[i];
        CoTaskMemFree(id);
    }

    private static void release(T)(ref T part) nothrow @nogc
    {
        if (part)
            part.Release();
        part = null;
    }
}

private immutable deviceEnumeratorClassId = deviceEnumeratorClass, deviceEnumeratorKindId = deviceEnumeratorKind,
    audioClientKindId = audioClientKind, renderClientKindId = renderClientKind;

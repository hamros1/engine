/// The parts of Windows' sound interface that are used, from mmdeviceapi.h and audioclient.h.
module engine.platform.windows.wasapi;

import core.sys.windows.basetyps : GUID;

package extern (Windows) nothrow @nogc:

interface IUnknown
{
nothrow @nogc:
    int QueryInterface(const(GUID)* kind, void** result);
    uint AddRef();
    uint Release();
}

interface IMMDeviceEnumerator : IUnknown
{
nothrow @nogc:
    int EnumAudioEndpoints(int flow, uint states, void** devices);
    int GetDefaultAudioEndpoint(int flow, int role, IMMDevice* device);
    int GetDevice(const(wchar)* id, IMMDevice* device);
    int RegisterEndpointNotificationCallback(void* client);
    int UnregisterEndpointNotificationCallback(void* client);
}

interface IMMDevice : IUnknown
{
nothrow @nogc:
    int Activate(const(GUID)* kind, uint context, void* parameters, void** result);
    int OpenPropertyStore(uint access, void** properties);
    int GetId(wchar** id);
    int GetState(uint* state);
}

interface IAudioClient : IUnknown
{
nothrow @nogc:
    int Initialize(int mode, uint flags, long duration, long period, const(WaveFormat)* format, const(GUID)* session);
    int GetBufferSize(uint* frames);
    int GetStreamLatency(long* latency);
    int GetCurrentPadding(uint* frames);
    int IsFormatSupported(int mode, const(WaveFormat)* format, WaveFormat** closest);
    int GetMixFormat(WaveFormat** format);
    int GetDevicePeriod(long* usual, long* least);
    int Start();
    int Stop();
    int Reset();
    int SetEventHandle(void* event);
    int GetService(const(GUID)* kind, void** result);
}

interface IAudioRenderClient : IUnknown
{
nothrow @nogc:
    int GetBuffer(uint frames, ubyte** data);
    int ReleaseBuffer(uint frames, uint flags);
}

align (1) struct WaveFormat
{
align (1):
    ushort tag, channels;
    uint rate, bytesPerSecond;
    ushort bytesPerFrame, bits, more;
}
static assert(WaveFormat.sizeof == 18);

enum GUID deviceEnumeratorClass = {0xBCDE0395, 0xE52F, 0x467C, [0x8E, 0x3D, 0xC4, 0x57, 0x92, 0x91, 0x69, 0x2E]};
enum GUID deviceEnumeratorKind = {0xA95664D2, 0x9614, 0x4F35, [0xA7, 0x46, 0xDE, 0x8D, 0xB6, 0x36, 0x17, 0xE6]};
enum GUID audioClientKind = {0x1CB9AD4C, 0xDBFA, 0x4C32, [0xB1, 0x78, 0xC2, 0xF5, 0x68, 0xA7, 0x03, 0xB2]};
enum GUID renderClientKind = {0xF294ACFC, 0x3146, 0x4483, [0xA7, 0xBF, 0xAD, 0xDC, 0xA7, 0xC2, 0x60, 0xE2]};

enum int render = 0, console = 0;           // eRender, eConsole
enum int shared_ = 0;                       // AUDCLNT_SHAREMODE_SHARED
enum uint byEvent = 0x0004_0000, convert = 0x8000_0000, convertWell = 0x0800_0000;      // AUDCLNT_STREAMFLAGS_EVENTCALLBACK, _AUTOCONVERTPCM, _SRC_DEFAULT_QUALITY
enum ushort floats = 3;                     // WAVE_FORMAT_IEEE_FLOAT

int CoInitializeEx(void* reserved, uint model);
void CoUninitialize();
int CoCreateInstance(const(GUID)* class_, void* outer, uint context, const(GUID)* kind, void** result);
void CoTaskMemFree(void* memory);
void* AvSetMmThreadCharacteristicsW(const(wchar)* task, uint* index);
int AvRevertMmThreadCharacteristics(void* handle);

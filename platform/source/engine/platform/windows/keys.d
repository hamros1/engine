/// The places of the keys on Windows. Its scan codes are nearly Linux's numbers; only those with the prefix E0 differ.
module engine.platform.windows.keys;

import core.sys.windows.windows;
import engine.core.input : Key;

package enum size_t manyKeys = 128;

/// From the lParam of a message about a key. None for a key that has no place in Key's numbers, such as the one for louder.
package Key keyOf(size_t code, ptrdiff_t details) nothrow @nogc
{
    uint scan = details >> 16 & 0xFF;
    bool extended = (details >> 24 & 1) != 0;
    if (scan == 0)                          // sent by a program, such as the keyboard on the screen
    {
        const found = MapVirtualKeyW(cast(uint) code, fromCodeToScan);
        scan = found & 0xFF;
        extended = found >> 8 == 0xE0;
    }
    return placeOf(scan, extended);
}

private Key placeOf(uint scan, bool extended) pure nothrow @nogc @safe
{
    if (extended)
    {
        foreach (ref row; extendedKeys)
            if (row[0] == scan)
                return cast(Key) row[1];
        return Key.none;
    }
    switch (scan)
    {
    case 0x45: return cast(Key) pause;      // Windows tells NumLock as extended and Pause not, the other way round than the keyboard
    case 0x54: return cast(Key) printScreen;
    default: return scan <= Key.f12 ? cast(Key) scan : Key.none;
    }
}

/// Whether that key is down now, whoever has the focus.
package bool isDown(Key key) nothrow @nogc
{
    uint scan = key;
    foreach (ref row; extendedKeys)
        if (row[1] == key)
            scan = 0xE000 | row[0];
    if (scan == pause || scan == printScreen)
        return false;
    const code = MapVirtualKeyW(scan, fromScanToCode);
    return code != 0 && GetAsyncKeyState(code) < 0;
}

private enum uint fromScanToCode = 3, fromCodeToScan = 4;       // MAPVK_VSC_TO_VK_EX, MAPVK_VK_TO_VSC_EX
private enum ubyte pause = 119, printScreen = 99, numLock = 69;

// Scan code after E0, and Linux's number
private immutable ubyte[2][] extendedKeys = [
    [0x1C, 96], [0x1D, Key.rightControl], [0x35, 98], [0x37, printScreen], [0x38, Key.rightAlt], [0x45, numLock], [0x46, pause],
    [0x47, Key.home], [0x48, Key.up], [0x49, Key.pageUp], [0x4B, Key.left], [0x4D, Key.right], [0x4F, Key.end], [0x50, Key.down],
    [0x51, Key.pageDown], [0x52, Key.insert], [0x53, Key.delete_], [0x5B, 125], [0x5C, 126], [0x5D, 127],
];

unittest // Every key that the game names is reached by one scan code, and by one only
{
    import std.traits : EnumMembers;

    foreach (key; EnumMembers!Key)
    {
        uint ways;
        foreach (scan; 1 .. 128)
            ways += (placeOf(scan, false) == key) + (placeOf(scan, true) == key);
        assert(key == Key.none || ways == 1);
    }
    assert(placeOf(0x11, false) == Key.w && placeOf(0x48, true) == Key.up && placeOf(0x48, false) == 72);       // 72: the 8 of the keypad
    assert(placeOf(0x30, true) == Key.none);        // louder
}

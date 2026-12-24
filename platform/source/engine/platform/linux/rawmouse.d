/// The mouse while it turns the camera, by XInput 2: how far it was moved, not limited by the screen.
module engine.platform.linux.rawmouse;

import engine.platform.linux.x11;

package struct RawMouse
{
    private int number = -1;            /// of the extension

    void prepare(Display* display, Id root)
    {
        int extension, firstEvent, firstError, major = 2, minor = 1;
        if (!XQueryExtension(display, "XInputExtension", &extension, &firstEvent, &firstError)
            || XIQueryVersion(display, &major, &minor) != 0)
            throw new Exception("the X server lacks XInput 2");
        number = extension;
        ubyte[4] bits;
        bits[rawMotion / 8] |= 1 << rawMotion % 8;
        auto mask = XIEventMask(allMasterDevices, bits.length, bits.ptr);
        XISelectEvents(display, root, &mask, 1);
    }

    /// Whether it was moved, and how far.
    bool read(Display* display, ref XGenericEventCookie cookie, out float x, out float y)
    {
        x = y = 0;
        if (cookie.extension != number || !XGetEventData(display, &cookie))
            return false;
        scope (exit)
            XFreeEventData(display, &cookie);
        if (cookie.eventType != rawMotion)
            return false;
        // Only axes whose bit is set have a value. The first two are the mouse; a wheel can be another.
        const raw = cast(const(XIRawEvent)*) cookie.data;
        size_t next;
        foreach (axis; 0 .. raw.maskLength * 8)
        {
            if (!(raw.mask[axis / 8] >> (axis % 8) & 1))
                continue;
            const value = raw.rawValues[next++];
            if (axis == 0)
                x = value;
            else if (axis == 1)
                y = value;
        }
        return x != 0 || y != 0;
    }
}

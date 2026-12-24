/// The window on Linux: Xlib with GLX, and XInput 2 for the mouse while it turns the camera.
module engine.platform.linux.window;

import engine.core.input : InputEvent, Key, MouseButton;
import engine.platform.linux.x11;
import std.string : toStringz;

final class Window
{
    enum Shown : bool { no, yes }

    private Display* display;
    private Id window, colormap, blankCursor, closeMessage;
    private GlxContext* context;
    private SwapInterval swapInterval;
    private InputEvent[] events;
    private enum KeyState : ubyte { up, down, heldOnEntry }
    private KeyState[256] keys;
    private bool afterFocusIn;
    private int inputExtension = -1;
    private bool captured, focused, inside;
    private int pointerX, pointerY;
    private uint currentWidth, currentHeight;

    version (unittest)
    {
        private this() {} // Exercise event delivery without a display.
        private char typed = 0; // what a key writes then
    }

    this(string title, uint width, uint height, Shown shown)
    {
        display = XOpenDisplay(null);
        if (!display)
            throw new Exception("there is no screen to open a window on");
        scope (failure)
            close();
        currentWidth = width;
        currentHeight = height;

        static immutable int[] wanted = [
            0x8012, 1,          // a config for windows that X can draw
            0x8011, 1,
            8, 8, 9, 8, 10, 8,  // red, green, blue
            5, 1,               // two buffers
            0,
        ];
        int count;
        auto configs = glXChooseFBConfig(display, XDefaultScreen(display), wanted.ptr, &count);
        if (!configs || count == 0)
            throw new Exception("the graphics driver offers no suitable window");
        auto config = configs[0];
        XFree(configs);
        auto visual = glXGetVisualFromFBConfig(display, config);
        if (!visual)
            throw new Exception("the graphics driver offers no visual for the window");
        scope (exit)
            XFree(visual);

        const root = XRootWindow(display, visual.screen);
        XSetWindowAttributes attributes;
        attributes.colormap = colormap = XCreateColormap(display, root, visual.visual, 0);
        attributes.eventMask = keyMask | buttonMask | motionMask | crossingMask | structureMask | focusMask | keymapStateMask;
        window = XCreateWindow(display, root, 0, 0, width, height, 0, visual.depth, inputOutput, visual.visual,
            withBackground | withBorder | withEvents | withColormap, &attributes);
        XStoreName(display, window, title.toStringz);
        closeMessage = XInternAtom(display, "WM_DELETE_WINDOW", 0);
        XSetWMProtocols(display, window, &closeMessage, 1);
        XkbSetDetectableAutoRepeat(display, 1, null);

        createContext(config);
        prepareMouse(root);
        if (shown)
            XMapWindow(display, window);
        XSync(display, 0);
    }

    void close()
    {
        if (!display)
            return;
        if (context)
        {
            glXMakeCurrent(display, 0, null);
            glXDestroyContext(display, context);
        }
        if (window)
            XDestroyWindow(display, window);
        XCloseDisplay(display);
        display = null;
    }

    uint width() const pure nothrow @nogc @safe
    {
        return currentWidth;
    }

    uint height() const pure nothrow @nogc @safe
    {
        return currentHeight;
    }

    void* findFunction(const(char)* name) nothrow @nogc
    {
        return glXGetProcAddressARB(name);
    }

    void swap()
    {
        glXSwapBuffers(display, window);
    }

    /// Show a picture only when the screen starts a new one.
    void waitForScreen(bool wait)
    {
        if (swapInterval)
            swapInterval(display, window, wait);
    }

    void title(string text)
    {
        XStoreName(display, window, text.toStringz);
    }

    /// Hides the pointer and reports how far the mouse moves. Afterwards the pointer is where it was.
    void captureMouse(bool capture)
    {
        if (capture == captured)
            return;
        captured = capture;
        if (capture)
            XGrabPointer(display, window, 0, cast(uint)(buttonMask | motionMask), grabAsync, grabAsync, window, blankCursor, 0);
        else
        {
            XWarpPointer(display, 0, window, 0, 0, 0, 0, pointerX, pointerY);
            XUngrabPointer(display, 0);
        }
        XFlush(display);
    }

    const(InputEvent)[] poll()
    {
        events.length = 0;
        events.assumeSafeAppend;
        while (XPending(display))
        {
            XEvent event;
            XNextEvent(display, &event);
            handle(event);
        }
        return events;
    }

    private void handle(ref XEvent event)
    {
        // X11 sends a keymap immediately after FocusIn and also after EnterNotify.
        const focusKeys = afterFocusIn;
        afterFocusIn = event.type == focusIn;
        switch (event.type)
        {
        case keymapNotify:
            if (focusKeys)
                foreach (code, ref state; keys)
                    if (state == KeyState.up && (event.keymap.keys[code / 8] & (1 << (code % 8))))
                        state = KeyState.heldOnEntry;
            break;
        case keyPress:
        case keyRelease:
            const down = event.type == keyPress;
            const code = event.key.detail;
            if (code < 8 || code >= keys.length)
                break;
            if (keys[code] == KeyState.heldOnEntry)
            {
                if (!down)
                    keys[code] = KeyState.up;
                break;
            }
            const state = down ? KeyState.down : KeyState.up;
            if (keys[code] != state)
            {
                keys[code] = state;
                InputEvent result = {kind: down ? InputEvent.Kind.keyDown : InputEvent.Kind.keyUp, key: cast(Key)(code - 8)};
                events ~= result;
            }
            if (down)
                write(event.key);           // after the key, as Windows does: a key that opens a line to write in is not the first letter of it
            break;
        case buttonPress:
        case buttonRelease:
            button(event.key, event.type == buttonPress);
            break;
        case enterNotify:
        case motionNotify:
            if (captured)
                break;
            pointerX = event.motion.x;
            pointerY = event.motion.y;
            inside = true;
            if (focused)
                reportPointer();
            break;
        case leaveNotify:
            inside = false;
            events ~= InputEvent(InputEvent.Kind.pointerLeft);
            break;
        case configureNotify:
            const width = event.configure.width, height = event.configure.height;
            if (width == currentWidth && height == currentHeight)
                break;
            currentWidth = width;
            currentHeight = height;
            events ~= InputEvent(InputEvent.Kind.resized);
            break;
        case focusIn:
            focused = true;
            if (inside && !captured)
                reportPointer();
            break;
        case focusOut:
            focused = false;
            keys[] = KeyState.up;
            captureMouse(false);
            events ~= InputEvent(InputEvent.Kind.focusLost);
            break;
        case clientMessage:
            if (event.message.data[0] == closeMessage)
                events ~= InputEvent(InputEvent.Kind.closed);
            break;
        case genericEvent:
            rawMouse(event.cookie);
            break;
        default:
            break;
        }
    }

    /// X gives Latin-1. Letters that take two keys, such as an accent and an e, are not put together.
    private void write(ref XKeyEvent key)
    {
        char[8] letters;
        int many = display ? XLookupString(&key, letters.ptr, letters.length, null, null) : 0;
        version (unittest)
            if (typed)
                letters[many++] = typed;
        foreach (letter; letters[0 .. many])
            if (isWritten(letter))
            {
                InputEvent result = {kind: InputEvent.Kind.text, letter: letter};
                events ~= result;
            }
    }

    // A window can gain focus again without any motion since the last crossing.
    private void reportPointer()
    {
        InputEvent result = {kind: InputEvent.Kind.pointer, x: pointerX, y: pointerY};
        events ~= result;
    }

    private void button(const ref XKeyEvent key, bool down)
    {
        const number = key.detail;
        InputEvent event = {kind: down ? InputEvent.Kind.buttonDown : InputEvent.Kind.buttonUp};
        switch (number)
        {
        case 1: event.button = MouseButton.left; break;
        case 2: event.button = MouseButton.middle; break;
        case 3: event.button = MouseButton.right; break;
        case 8: event.button = MouseButton.back; break;
        case 9: event.button = MouseButton.forward; break;
        case 4:
        case 5:
            if (!down)
                return;
            event.kind = InputEvent.Kind.wheel;
            event.y = number == 4 ? 1 : -1;
            break;
        default:
            return;
        }
        // The press can precede FocusIn. Its coordinates are independent of hover. A click also counts where it ends.
        if (event.kind != InputEvent.Kind.wheel)
        {
            event.x = key.x;
            event.y = key.y;
        }
        events ~= event;
    }

    private void rawMouse(ref XGenericEventCookie cookie)
    {
        if (cookie.extension != inputExtension || !XGetEventData(display, &cookie))
            return;
        scope (exit)
            XFreeEventData(display, &cookie);
        if (cookie.eventType != rawMotion || !captured)
            return;
        // Only axes whose bit is set have a value. The first two are the mouse; a wheel can be another.
        const raw = cast(const(XIRawEvent)*) cookie.data;
        InputEvent event = {kind: InputEvent.Kind.turn};
        size_t next;
        foreach (axis; 0 .. raw.maskLength * 8)
        {
            if (!(raw.mask[axis / 8] >> (axis % 8) & 1))
                continue;
            const value = raw.rawValues[next++];
            if (axis == 0)
                event.x = value;
            else if (axis == 1)
                event.y = value;
        }
        if (event.x != 0 || event.y != 0)
            events ~= event;
    }

    private void createContext(GlxConfig* config)
    {
        auto create = cast(CreateContext) glXGetProcAddressARB("glXCreateContextAttribsARB");
        static immutable int[] wanted = [
            0x2091, 4, 0x2092, 5,   // version 4.5
            0x9126, 1,              // core profile
            0x2094, 1,              // with messages about mistakes
            0,
        ];
        context = create ? create(display, config, null, 1, wanted.ptr) : null;
        if (!context || !glXMakeCurrent(display, window, context))
            throw new Exception("the graphics driver does not offer OpenGL 4.5");
        swapInterval = cast(SwapInterval) glXGetProcAddressARB("glXSwapIntervalEXT");
    }

    private void prepareMouse(Id root)
    {
        static immutable char[1] nothing;
        const bitmap = XCreateBitmapFromData(display, window, nothing.ptr, 1, 1);
        XColor black;
        blankCursor = XCreatePixmapCursor(display, bitmap, bitmap, &black, &black, 0, 0);
        XFreePixmap(display, bitmap);

        int extension, firstEvent, firstError, major = 2, minor = 1;
        if (!XQueryExtension(display, "XInputExtension", &extension, &firstEvent, &firstError)
            || XIQueryVersion(display, &major, &minor) != 0)
            throw new Exception("the X server lacks XInput 2");
        inputExtension = extension;
        ubyte[4] bits;
        bits[rawMotion / 8] |= 1 << rawMotion % 8;
        auto mask = XIEventMask(allMasterDevices, bits.length, bits.ptr);
        XISelectEvents(display, root, &mask, 1);
    }
}

/// Of the control letters only those that change a text: Control and S gives one too.
private bool isWritten(ubyte letter) pure nothrow @nogc @safe
{
    return letter == '\b' || letter == '\r' || letter == 0x7F || letter >= ' ' && letter < 0x7F || letter >= 0xA0;
}

unittest
{
    assert(isWritten('@') && isWritten(0xE5) && isWritten('\b') && !isWritten(0x13) && !isWritten(0x1B) && !isWritten(0x85));
}

unittest // A crossing need not come with motion. Refocusing outside must not revive the last position.
{
    auto window = new Window();
    void send(int type, int x = 0, int y = 0)
    {
        XEvent event;
        event.type = type;
        event.motion.x = x;
        event.motion.y = y;
        window.events.length = 0;
        window.handle(event);
    }
    void expectPointer(int x, int y)
    {
        InputEvent pointer = {kind: InputEvent.Kind.pointer, x: x, y: y};
        assert(window.events == [pointer]);
    }
    send(focusIn);
    assert(!window.events.length);
    send(enterNotify, 20, 40);
    expectPointer(20, 40);
    send(leaveNotify);
    assert(window.events == [InputEvent(InputEvent.Kind.pointerLeft)]);
    send(enterNotify, 30, 60);
    expectPointer(30, 60);
    send(focusOut);
    assert(window.events == [InputEvent(InputEvent.Kind.focusLost)]);
    send(motionNotify, 45, 70);
    assert(!window.events.length);
    send(focusIn);
    expectPointer(45, 70);
    send(focusOut);
    send(leaveNotify);
    send(focusIn);
    assert(!window.events.length);
}

unittest // Neither activation order can substitute a motion sample for the press itself.
{
    foreach (focusFirst; [false, true])
    {
        auto window = new Window();
        XEvent event;
        event.type = enterNotify;
        event.motion.x = 30;
        event.motion.y = 40;
        window.handle(event);
        assert(!window.events.length);
        void focus()
        {
            event.type = focusIn;
            window.handle(event);
        }
        if (focusFirst)
            focus();
        event.type = buttonPress;
        event.key.detail = 1;
        event.key.x = 64;
        event.key.y = 75;
        window.handle(event);
        if (!focusFirst)
            focus();

        InputEvent hover = {kind: InputEvent.Kind.pointer, x: 30, y: 40};
        InputEvent press = {kind: InputEvent.Kind.buttonDown, button: MouseButton.left, x: 64, y: 75};
        assert(window.events == (focusFirst ? [hover, press] : [press, hover]));
    }
}

unittest // A release says where it happened, or no click on the interface ever ends where it began.
{
    auto window = new Window();
    XEvent event;
    event.type = focusIn;
    window.handle(event);
    event.type = buttonRelease;
    event.key.detail = 1;
    event.key.x = 64;
    event.key.y = 75;
    window.handle(event);
    InputEvent release = {kind: InputEvent.Kind.buttonUp, button: MouseButton.left, x: 64, y: 75};
    assert(window.events == [release]);
}

unittest // The key comes before its letter, and a held key gives letters alone
{
    auto window = new Window();
    window.typed = '/';
    XEvent event;
    event.type = keyPress;
    event.key.detail = Key.slash + 8;
    window.handle(event);
    window.handle(event);
    InputEvent letter = {kind: InputEvent.Kind.text, letter: '/'};
    assert(window.events == [InputEvent(InputEvent.Kind.keyDown, Key.slash), letter, letter]);
}

unittest // A key already down at FocusIn belongs to its original press until released.
{
    auto window = new Window();
    void send(int type, Key key = Key.none, bool held = false)
    {
        XEvent event;
        event.type = type;
        const code = key + 8;
        if (type == keymapNotify)
        {
            if (held)
                event.keymap.keys[code / 8] |= 1 << (code % 8);
        }
        else
            event.key.detail = code;
        window.events.length = 0;
        window.handle(event);
    }
    foreach (key; [Key.space, Key.w, Key.digit1])
    {
        send(focusIn);
        send(keymapNotify, key, true);
        assert(!window.events.length);
        send(keyPress, key);
        assert(!window.events.length);
        send(keyRelease, key);
        assert(!window.events.length);
        send(keyPress, key);
        assert(window.events == [InputEvent(InputEvent.Kind.keyDown, key)]);
        send(focusOut);
        // Release in the other window. The first new press here must work.
        send(focusIn);
        send(keymapNotify);
        send(keyPress, key);
        assert(window.events == [InputEvent(InputEvent.Kind.keyDown, key)]);
        // If a press was already delivered, its release must still reach the game.
        send(focusIn);
        send(keymapNotify, key, true);
        send(keyRelease, key);
        assert(window.events == [InputEvent(InputEvent.Kind.keyUp, key)]);
        send(keyPress, key);
        // Crossing the window also sends a keymap. It must not swallow a release or a press.
        send(enterNotify);
        send(keymapNotify, key, true);
        send(keyPress, key);
        assert(!window.events.length);
        send(keyRelease, key);
        assert(window.events == [InputEvent(InputEvent.Kind.keyUp, key)]);
        send(enterNotify);
        send(keymapNotify, key, true);
        send(keyPress, key);
        assert(window.events == [InputEvent(InputEvent.Kind.keyDown, key)]);
        send(focusOut);
    }
}

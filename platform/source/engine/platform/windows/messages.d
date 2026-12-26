/// What Windows tells a window, as events of the game. Nothing here calls the system, so tests can play any order of messages.
module engine.platform.windows.messages;

import core.sys.windows.windows;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.platform.letters : isWritten;
import engine.platform.windows.keys : keyOf, manyKeys;

package struct Messages
{
nothrow:
    InputEvent[] events;
    uint width, height;
    bool captured, focused;

    private enum KeyState : ubyte { up, down, heldOnEntry }
    private KeyState[manyKeys] keys;
    private bool inside;
    private int pointerX, pointerY;
    private uint buttons;           /// one bit for each that is held
    private int wheel;              /// what is left of a turn: some mice send less than a notch at a time
    private int[2] place;           /// of a pointer that says where it is and not how far it went, such as one of a remote screen
    private bool hasPlace;

    /// Whether the message needs no answer from the system any more.
    bool take(uint message, size_t code, ptrdiff_t details)
    {
        switch (message)
        {
        case WM_KEYDOWN:
        case WM_SYSKEYDOWN:
            return press(code, details);
        case WM_KEYUP:
        case WM_SYSKEYUP:
            const key = keyOf(code, details);
            release(key);
            return key != Key.none;
        case WM_CHAR:
            write(cast(uint) code, keyOf(0, details));
            return true;
        case WM_LBUTTONDOWN:
            return button(MouseButton.left, true, details);
        case WM_LBUTTONUP:
            return button(MouseButton.left, false, details);
        case WM_RBUTTONDOWN:
            return button(MouseButton.right, true, details);
        case WM_RBUTTONUP:
            return button(MouseButton.right, false, details);
        case WM_MBUTTONDOWN:
            return button(MouseButton.middle, true, details);
        case WM_MBUTTONUP:
            return button(MouseButton.middle, false, details);
        case WM_XBUTTONDOWN:
        case WM_XBUTTONUP:
            return button(HIWORD(cast(uint) code) == XBUTTON1 ? MouseButton.back : MouseButton.forward, message == WM_XBUTTONDOWN, details);
        case WM_MOUSEWHEEL:
            wheel += cast(short) HIWORD(cast(uint) code);
            for (; wheel >= WHEEL_DELTA; wheel -= WHEEL_DELTA)
                turnWheel(1);
            for (; wheel <= -WHEEL_DELTA; wheel += WHEEL_DELTA)
                turnWheel(-1);
            return true;
        case WM_MOUSEMOVE:
            if (captured)
                return true;
            pointerX = cast(short) LOWORD(cast(uint) details);
            pointerY = cast(short) HIWORD(cast(uint) details);
            inside = true;
            if (focused)
                reportPointer();
            return true;
        case WM_MOUSELEAVE:
            inside = false;
            events ~= InputEvent(InputEvent.Kind.pointerLeft);
            return true;
        case WM_SIZE:
            if (code == SIZE_MINIMIZED)     // it has no size then, but the game goes on
                return true;
            resize(LOWORD(cast(uint) details), HIWORD(cast(uint) details));
            return true;
        case WM_KILLFOCUS:
            focused = captured = false;
            keys[] = KeyState.up;
            buttons = 0;
            wheel = 0;
            events ~= InputEvent(InputEvent.Kind.focusLost);
            return true;
        case WM_CLOSE:
            events ~= InputEvent(InputEvent.Kind.closed);
            return true;
        default:
            return false;
        }
    }

    /// The keys that are down already belong to where they were pressed, until they are released.
    void gainFocus(scope bool delegate(Key) nothrow isDown)
    {
        focused = true;
        foreach (number, ref state; keys)
            if (number && state == KeyState.up && isDown(cast(Key) number))
                state = KeyState.heldOnEntry;
        if (inside && !captured)
            reportPointer();
    }

    /// Windows tells nothing about the first of two Shift keys that is let go. So it is asked.
    void checkShift(scope bool delegate(Key) nothrow isDown)
    {
        static immutable Key[2] both = [Key.leftShift, Key.rightShift];
        foreach (key; both)
            if (keys[key] != KeyState.up && !isDown(key))
                release(key);
    }

    bool holdsButton() const
    {
        return buttons != 0;
    }

    /// The mouse as the hand moves it, without the pointer's acceleration. Several between two pictures are one.
    void move(int x, int y, bool isPlace)
    {
        if (isPlace)
        {
            const before = place;
            place = [x, y];
            x = hasPlace ? x - before[0] : 0;
            y = hasPlace ? y - before[1] : 0;
            hasPlace = true;
        }
        if (!captured || !x && !y)
            return;
        if (events.length && events[$ - 1].kind == InputEvent.Kind.turn)
        {
            events[$ - 1].x += x;
            events[$ - 1].y += y;
            return;
        }
        InputEvent turned = {kind: InputEvent.Kind.turn, x: x, y: y};
        events ~= turned;
    }

    private bool press(size_t code, ptrdiff_t details)
    {
        const key = keyOf(code, details);
        if (key == Key.none || code == VK_F4 && details >> 29 & 1)      // Alt and F4 closes the window
            return false;
        const wasDown = (details >> 30 & 1) != 0;
        if (keys[key] == KeyState.up)
        {
            keys[key] = wasDown ? KeyState.heldOnEntry : KeyState.down;
            if (!wasDown)
                events ~= InputEvent(InputEvent.Kind.keyDown, key);
        }
        if (code == VK_DELETE)
            write(0x7F, key);           // Windows writes no letter for it, X does
        return true;
    }

    private void release(Key key)
    {
        if (keys[key] == KeyState.down)
            events ~= InputEvent(InputEvent.Kind.keyUp, key);
        keys[key] = KeyState.up;
    }

    /// Accents are already put together with their letters.
    private void write(uint letter, Key key)
    {
        if (key != Key.none && keys[key] == KeyState.heldOnEntry)
            return;
        if (key == Key.backspace)
            letter = '\b';                  // with Control it would be 7F
        else if (key == Key.enter && letter == '\n')
            letter = '\r';
        if (!isWritten(letter))
            return;
        InputEvent result = {kind: InputEvent.Kind.text, letter: letter};
        events ~= result;
    }

    private bool button(MouseButton which, bool down, ptrdiff_t details)
    {
        const bit = 1u << which;
        buttons = down ? buttons | bit : buttons & ~bit;
        // Its own place, not that of the last motion. A click also counts where it ends.
        InputEvent event = {
            kind: down ? InputEvent.Kind.buttonDown : InputEvent.Kind.buttonUp, button: which,
            x: cast(short) LOWORD(cast(uint) details), y: cast(short) HIWORD(cast(uint) details),
        };
        events ~= event;
        return true;
    }

    private void turnWheel(int way)
    {
        InputEvent event = {kind: InputEvent.Kind.wheel, y: way};
        events ~= event;
    }

    private void reportPointer()
    {
        InputEvent result = {kind: InputEvent.Kind.pointer, x: pointerX, y: pointerY};
        events ~= result;
    }

    private void resize(uint newWidth, uint newHeight)
    {
        if (newWidth == width && newHeight == height)
            return;
        width = newWidth;
        height = newHeight;
        events ~= InputEvent(InputEvent.Kind.resized);
    }
}

version (unittest)
{
    private ptrdiff_t at(int x, int y)
    {
        return MAKELONG(cast(ushort) x, cast(ushort) y);
    }

    private enum ptrdiff_t repeated = 1 << 30, released = 3L << 30;

    private struct Player
    {
        Messages messages;
        bool[Key] down;         // of the real keyboard

        const(InputEvent)[] send(uint message, size_t code = 0, ptrdiff_t details = 0)
        {
            messages.events = null;
            messages.take(message, code, details);
            return messages.events;
        }

        const(InputEvent)[] focus()
        {
            messages.events = null;
            messages.gainFocus((key) nothrow => (key in down) !is null);
            return messages.events;
        }

        const(InputEvent)[] key(Key key, ptrdiff_t how = 0)
        {
            return send(how == released ? WM_KEYUP : WM_KEYDOWN, 0, key << 16 | how);
        }
    }

    private InputEvent pointer(int x, int y)
    {
        InputEvent result = {kind: InputEvent.Kind.pointer, x: x, y: y};
        return result;
    }

    private InputEvent letter(dchar what)
    {
        InputEvent result = {kind: InputEvent.Kind.text, letter: what};
        return result;
    }
}

unittest // Focus without motion shows where the pointer is, but not one that has left. The same order as on Linux
{
    Player player;
    assert(!player.focus.length);
    assert(player.send(WM_MOUSEMOVE, 0, at(20, 40)) == [pointer(20, 40)]);
    assert(player.send(WM_MOUSELEAVE) == [InputEvent(InputEvent.Kind.pointerLeft)]);
    assert(player.send(WM_MOUSEMOVE, 0, at(-3, 60)) == [pointer(-3, 60)]);
    assert(player.send(WM_KILLFOCUS) == [InputEvent(InputEvent.Kind.focusLost)]);
    assert(!player.send(WM_MOUSEMOVE, 0, at(45, 70)).length);
    assert(player.focus == [pointer(45, 70)]);
    player.send(WM_KILLFOCUS);
    player.send(WM_MOUSELEAVE);
    assert(!player.focus.length);
}

unittest // A press and a release carry their own place, before focus too, and beyond the edge of the window
{
    Player player;
    player.send(WM_MOUSEMOVE, 0, at(30, 40));
    InputEvent press = {kind: InputEvent.Kind.buttonDown, button: MouseButton.left, x: 64, y: 75};
    assert(player.send(WM_LBUTTONDOWN, 0, at(64, 75)) == [press] && player.messages.holdsButton);
    InputEvent release = {kind: InputEvent.Kind.buttonUp, button: MouseButton.left, x: -5, y: 75};
    assert(player.send(WM_LBUTTONUP, 0, at(-5, 75)) == [release] && !player.messages.holdsButton);
    assert(player.send(WM_XBUTTONDOWN, MAKELONG(0, XBUTTON2), 0)[0].button == MouseButton.forward);
}

unittest // The key comes before its letter, and a held key gives letters alone
{
    Player player;
    player.focus;
    assert(player.key(Key.slash) == [InputEvent(InputEvent.Kind.keyDown, Key.slash)]);
    assert(player.send(WM_CHAR, '/', Key.slash << 16) == [letter('/')]);
    assert(!player.key(Key.slash, repeated).length);
    assert(player.send(WM_CHAR, '/', Key.slash << 16 | repeated) == [letter('/')]);
}

unittest // What changes a text is the same as on Linux: Delete, Backspace and Enter, also with Control. A letter without a key, too
{
    Player player;
    player.focus;
    const pressed = player.send(WM_KEYDOWN, VK_DELETE, 0x53 << 16 | 1 << 24);
    assert(pressed == [InputEvent(InputEvent.Kind.keyDown, Key.delete_), letter(0x7F)]);
    assert(player.send(WM_CHAR, 0x7F, Key.backspace << 16) == [letter('\b')]);
    assert(player.send(WM_CHAR, '\n', Key.enter << 16) == [letter('\r')]);
    assert(player.send(WM_CHAR, 0xE5) == [letter(0xE5)]);
    assert(!player.send(WM_CHAR, 0x13, Key.s << 16).length);
}

unittest // A key already down when the focus comes belongs to its original press until released
{
    foreach (told; [true, false])           // by the keyboard, or only by the message that says it was down before
        foreach (key; [Key.space, Key.w, Key.digit1])
        {
            Player player;
            if (told)
                player.down[key] = true;
            assert(!player.focus.length);
            assert(!player.key(key, repeated).length && !player.send(WM_CHAR, 'w', key << 16 | repeated).length);
            assert(!player.key(key, released).length);
            player.down = null;
            assert(player.key(key) == [InputEvent(InputEvent.Kind.keyDown, key)]);
            // Released in another window. The first new press here must work.
            player.send(WM_KILLFOCUS);
            player.focus;
            assert(player.key(key) == [InputEvent(InputEvent.Kind.keyDown, key)]);
            // If a press was already delivered, its release must still reach the game.
            player.down[key] = true;
            player.focus;
            assert(player.key(key, released) == [InputEvent(InputEvent.Kind.keyUp, key)]);
        }
}

unittest // Of two Shift keys the first that is let go is asked for
{
    Player player;
    player.focus;
    player.key(Key.leftShift);
    player.key(Key.rightShift);
    player.messages.events = null;
    player.messages.checkShift((key) nothrow => key == Key.rightShift);
    assert(player.messages.events == [InputEvent(InputEvent.Kind.keyUp, Key.leftShift)]);
}

unittest // Alt and F4 is left to the system, Alt alone is a key like others
{
    Player player;
    player.focus;
    assert(player.send(WM_SYSKEYDOWN, VK_MENU, Key.leftAlt << 16 | 1 << 29) == [InputEvent(InputEvent.Kind.keyDown, Key.leftAlt)]);
    assert(!player.messages.take(WM_SYSKEYDOWN, VK_F4, Key.f4 << 16 | 1 << 29));
}

unittest // The captured mouse turns by the sum of what it did, and the pointer rests. Parts of a notch add up
{
    Player player;
    player.focus;
    player.messages.move(5, 5, false);
    assert(!player.messages.events.length);
    player.messages.captured = true;
    player.messages.move(3, -2, false);
    player.messages.move(4, 1, false);
    InputEvent turned = {kind: InputEvent.Kind.turn, x: 7, y: -1};
    assert(player.messages.events == [turned] && !player.send(WM_MOUSEMOVE, 0, at(1, 1)).length);
    player.messages.move(100, 100, true);
    player.messages.move(107, 99, true);
    assert(player.messages.events == [turned]);

    InputEvent notch = {kind: InputEvent.Kind.wheel, y: 1};
    assert(!player.send(WM_MOUSEWHEEL, MAKELONG(0, 60)).length && player.send(WM_MOUSEWHEEL, MAKELONG(0, 60)) == [notch]);
    assert(player.send(WM_MOUSEWHEEL, MAKELONG(0, cast(ushort) -240)).length == 2);
}

unittest // A minimised window keeps its size
{
    Player player;
    assert(player.send(WM_SIZE, 0, at(1600, 900)) == [InputEvent(InputEvent.Kind.resized)]);
    assert(!player.send(WM_SIZE, SIZE_MINIMIZED).length && !player.send(WM_SIZE, 0, at(1600, 900)).length);
    assert(player.messages.width == 1600 && player.messages.height == 900);
}

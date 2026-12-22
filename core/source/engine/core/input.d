/// What a person does with keyboard and mouse. Keys are places on the keyboard, not letters, so a layout changes nothing.
module engine.core.input;

/// Named after the American layout. The numbers are those of Linux; Windows translates.
enum Key : ushort
{
    none = 0,
    escape = 1,
    digit1, digit2, digit3, digit4, digit5, digit6, digit7, digit8, digit9, digit0,
    minus, equals, backspace, tab,
    q, w, e, r, t, y, u, i, o, p, leftBracket, rightBracket, enter, leftControl,
    a, s, d, f, g, h, j, k, l, semicolon, apostrophe, grave, leftShift, backslash,
    z, x, c, v, b, n, m, comma, period, slash, rightShift, keypadStar, leftAlt, space, capsLock,
    f1, f2, f3, f4, f5, f6, f7, f8, f9, f10,
    f11 = 87, f12 = 88,
    rightControl = 97, rightAlt = 100,
    home = 102, up, pageUp, left, right, end, down, pageDown, insert, delete_,
}

enum MouseButton : ubyte
{
    none, left, middle, right, back, forward,
}

struct InputEvent
{
    enum Kind : ubyte
    {
        keyDown, keyUp,         /// a held key sends one keyDown
        buttonDown, buttonUp,   /// both carry their own window x, y, the press even before focus
        wheel,                  /// y: turns, positive away from the person
        pointer,                /// x, y: place in the window, from the top left
        turn,                   /// x, y: way of the captured mouse, not limited by the screen
        resized, focusLost, closed, pointerLeft,
        text,                   /// letter: as the person's own keyboard writes it, again and again while the key is held. Also \b, \r and \x7f
    }

    Kind kind;
    Key key;
    MouseButton button;
    float x = 0, y = 0;
    dchar letter = 0;
}

unittest // a few numbers from the standard table
{
    assert(Key.w == 17 && Key.enter == 28 && Key.a == 30 && Key.z == 44 && Key.space == 57 && Key.f1 == 59 && Key.f10 == 68);
    assert(Key.up == 103 && Key.delete_ == 111);
}

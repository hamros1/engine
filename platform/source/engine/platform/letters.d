/// Which letters of a keyboard reach the game as text. The same on every system.
module engine.platform.letters;

/// Latin-1. Of the control letters only those that change a text: Control and S gives one too.
package bool isWritten(uint letter) pure nothrow @nogc @safe
{
    return letter == '\b' || letter == '\r' || letter == 0x7F || letter >= ' ' && letter < 0x7F || letter >= 0xA0 && letter <= 0xFF;
}

unittest
{
    assert(isWritten('@') && isWritten(0xE5) && isWritten('\b') && !isWritten(0x13) && !isWritten(0x1B) && !isWritten(0x85) && !isWritten(0x20AC));
}

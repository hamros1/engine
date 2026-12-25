/// What of the interface a click can meet.
module engine.client.spot;

import engine.uimodel.views : FrameOf;

/// Something of the interface that takes a click.
struct Spot
{
    enum Kind : ubyte { none, button, frame, member, option, entry, carried, macro_, talent, reminder, seek, size, talk, people, question, paper, bags, character, nature, spirit, forge, gains, shows, small, unknown }     /// the last keeps the click from the world and does nothing

    Kind kind;
    size_t slot;            /// of a button, also one in the window with friends, the unit of a member's frame, or the number of an option of the menu, an entry in the book or something in the window for macros
    FrameOf frame;

    bool opCast(T : bool)() const
    {
        return kind != Kind.none;
    }
}

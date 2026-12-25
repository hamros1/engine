/// What the player owns, as the windows show it: the bags, the clothes on the body, the wardrobe and the sets.
module engine.uimodel.goods;

import engine.core.math : Vec4;

/// How the light of a line runs. Times in milliseconds, width in heights of the line.
struct ShineView
{
    Vec4 colour, light;
    uint pass, rest;
    float width = 0;                        /// 0: the line does not shine
    bool pulse;                             /// the whole line swells instead
    bool once;
    uint turn;                              /// until the next line
}

/// One thing, or a look of the wardrobe.
struct ThingView
{
    ulong id;                               /// 0 for a look
    uint item;                              /// its kind
    ubyte box, slot;                        /// where it is, as the server counts
    ubyte wears;                            /// the place on the body, from 1. 0: none
    uint count = 1;
    uint look;
    bool known = true;                      /// this client has rows for it
    bool waits;                             /// for the answer to a wish
    string title, picture, text, source;
    string word, seal, frame;               /// of its quality
    uint colouring;                         /// of a forged piece: engine.game.colouring. 0: the colours that its look brings
    string maker, material;                 /// of a forged piece
    string shownAs;                         /// the title of the look that it shows instead of its own
    Vec4 colour = Vec4(1, 1, 1, 1);
    const(string)[] thoughts;               /// of which one is shown at a time
    ShineView shine;
}

struct SetView
{
    ubyte number;
    string name, picture;
    uint icon;
    bool isWorn, isWhole;                   /// everything of it is on; everything of it is still there
}

struct SocketView
{
    uint spell;
    string picture;
}

struct GoodsView
{
    bool told;                              /// the server has said what they own
    const(ThingView)[] things;
    ubyte[4] rooms;                         /// of the bags that hang there
    uint waiting;                           /// so many found no room
    const(ThingView)[] wardrobe;            /// every look that they know
    const(SetView)[] sets;
    const(SocketView)[] sockets;            /// the spirits that one wears in matches

@safe:

    const(ThingView)* at(ubyte box, ubyte slot) const return
    {
        foreach (i, ref one; things)
            if (one.box == box && one.slot == slot)
                return &things[i];
        return null;
    }

    const(ThingView)* thing(ulong id) const return
    {
        foreach (i, ref one; things)
            if (one.id == id)
                return &things[i];
        return null;
    }
}

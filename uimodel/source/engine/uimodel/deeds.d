/// What the screens are told of what people have earned, once a frame.
module engine.uimodel.deeds;

import engine.core.math : Vec3;

/// Who is named across the screen before a round.
struct EntranceView
{
    string name, title;
    bool golden;
    string sign;
}

/// What a fight has given the player. Without a title there is nothing to say.
struct GainsView
{
    uint number;                    /// another one each time
    string title;
    string[] lines;
    bool great;                     /// something that few have
}

/// Something that one has earned and can show to others, or stop showing. Ours.
struct ShowView
{
    enum Kind : ubyte { title, shadow, sign }

    Kind kind;
    uint what;                      /// its number in the rows of its kind
    uint vow;                       /// of a title in gold: the one that stands beside it
    string title;
    bool chosen, golden;
}

/// The names on a wall in the world. Without a title there is no wall near.
struct WallView
{
    static struct Line
    {
        string what, who;
        bool empty;                 /// nobody yet
    }

    Vec3 at;
    float facing = 0;               /// where its front looks, in radians
    string title;
    Line[] lines;
}

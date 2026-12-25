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

/// How well the player knows the class that they play, for the window of the character. Without words the server has not said it.
struct LevelView
{
    string level, into;             /// both in words
    float share = 0, rested = 0;    /// of this level: what is there, and how far rest would double
}

/// What a match or a mission has given in experience. Without a title there is nothing to say.
struct AdvanceView
{
    uint number;                    /// another one each time
    string title, next, why;        /// a line each: how much, what comes next, and why. If there is none: why, and what comes next
    string less;                    /// why it is less than usual, or nothing
    float from = 0, to = 0;         /// shares of the level before it and of the level now
    uint reached;                   /// a new level, or 0
    string words;                   /// with which that is said
    bool waits;                     /// somebody still fights, or a picture hides the screen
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

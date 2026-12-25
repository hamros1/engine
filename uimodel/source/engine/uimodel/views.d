/// What the screens are told, once a frame. They ask nobody for more. Times are in seconds.
module engine.uimodel.views;

import engine.core.math : Vec3, Vec4;
public import engine.uimodel.goods;

struct AuraView
{
    string picture;
    ubyte stacks;
    bool harmful;
    bool own;                       /// the player put it there
    float left = 0, total = 0;      /// 0: it does not end by itself
    Vec4 border;                    /// its colour while it is harmful
}

struct CastView
{
    bool active;
    string name, picture;
    float done = 0, total = 0;
    float left = 0;                 /// in seconds
    float standFrom = 0;            /// the share that is marked: after it a step breaks the cast, or it can be let go. 0: no mark
    bool shielded;                  /// no interrupt stops it
}

/// A kind of control that would last shorter the next time.
struct ControlView
{
    string picture;
    string share;                   /// what is left of the next one, as 1/2, or 0
    ubyte step;                     /// 0 for the first step down, and higher
    float left = 0, total = 0;      /// until it is whole again. 0: it is on the unit now
    float fresh = 0;                /// 1 in the moment when it was used, 0 soon after
    uint spell;                     /// whose tooltip it shows, or 0
}

/// A picture on both sides of the player's own body that shows how full a power is. Ours.
enum SidesLook : ubyte { none, fins, blades, feathers, bud, charms, stones, mirrors }

/// What an aura does to it. Alarm: something must be done before it ends. Down: nothing can be done.
enum Warning : ubyte { none, alarm, down }

struct SidesView
{
    SidesLook look;
    float share = 0;                /// of the power, or of whatever else fills it
    Vec4 colour;
    bool wild;                      /// while a form of its own lives on another power
    bool awake;                     /// while its unit is awakened, it is twice as large and burns
    Warning warning;
    string title;                   /// of the warning
    float left = 0, total = 0;      /// of the warning
    bool ready;                     /// an ultimate can be used
}

/// What a kind of attack looks like as a tooth. Ours.
enum ToothShape : ubyte { fang, hook, screw, block, arrow, flame, shard, bar, star }

/// The ring of somebody who learns: what it knows, and how well. Ours.
struct RingView
{
    bool there;
    uint unit;
    ubyte teeth, most;              /// full: nearly nothing of this kind gets through
    ToothShape shape;
    Vec4 colour;
    float left = 0;                 /// share of the time until it forgets
    float open = 0;                 /// share that is left of an opening. 0: closed
}

/// A creature that everybody fights: a bar of its own across the screen. Ours.
struct BossView
{
    bool there;
    uint unit;
    string name;
    int health, maxHealth;
    float[] notches;                /// shares of its health at which something changes
    string form;                    /// in which it shows itself, or none
    string after;                   /// whom it goes for, if there are several
    RingView ring;
}

struct UnitView
{
    bool there;
    uint unit;                      /// whose it is, for a click
    string name;
    ubyte level;
    bool alive, hostile;
    bool leads;                     /// its party
    int health, maxHealth;
    bool elsewhere;                 /// somebody of the party in another place, of whom little is known. The label of the power says where
    float doomed = 0;               /// the share of its health that is still there and already lost
    int power, maxPower;
    float powerShare = 0;           /// of the maximum, with the part of a point that is still on its way
    string powerLabel;
    Vec4 powerColour;
    float secondaryShare = 0;
    string secondaryLabel;          /// empty without such a power, and for everybody but the player
    Vec4 secondaryColour;
    CastView cast_;
    AuraView[] auras;
    AuraView important;             /// shown large. Without a picture there is none
    SidesView sides;                /// for nobody but the player
    ControlView[] controls;
    ControlView[] cooldowns;        /// of an enemy who shows them, the next one to end first. The share is seconds
    ControlView[] watched;          /// of an enemy: way out, shield, setup, as far as the player saw them used
    ubyte marks, marksOf;           /// how near its great moment is, or all of them while it lasts
    float marksLeft = 0;            /// and the share of that time
    ControlView[] vows;             /// the one that was sworn, if there is one
    PracticeView practice;          /// of the target
}

/// What the player has done to a training post since the first blow.
struct PracticeView
{
    bool there;
    long total, perSecond, biggest;
    string title;                   /// of the biggest blow. Empty: a plain attack
}

/// Why a button lights up, the most important last: a bonus built up to the end, a gift of luck or of another spell, the ultimate.
enum Glow : ubyte { none, full, proc, ultimate }

/// One place on the action bar.
struct SlotView
{
    bool there;
    string picture;
    bool usable;                    /// as far as the player alone decides it: not whether a target is right or near
    bool lacksPower;                /// why it is not usable
    bool tooFar, tooNear;           /// the target. Never both
    float cooldownLeft = 0, cooldownTotal = 0;
    Glow glow;
    float glowLeft = 1;             /// how much is left of its time, 1 to 0
    float glowSeconds = float.max;  /// and how long that is
    bool lucky;                     /// luck lit up this very button
    uint button;                    /// the spell that lies there, whatever form it has now
    Vec4 glowColour;                /// for all but the ultimate
    ubyte steps, stepsOf;           /// how far its bonus is, and how many it takes. 0 without one under way
    bool answers;                   /// used now it stops a cast
    string uses;                    /// empty when the spell has no store, "0" when spent
    string name;                    /// of a macro
    bool changed;                   /// it is another form of its button

    bool glows() const pure nothrow @nogc @safe { return glow != Glow.none; }
}

/// One macro in its window. Without a name there is none.
struct MacroView
{
    string name, picture;
}

/// One ability in the book.
struct BookView
{
    uint spell;
    string title, picture;
    bool passive;                   /// always active
    bool ownKey;                    /// a command of its own uses it
    string note;                    /// what else its button can be

    /// It can lie on the bar.
    bool movable() const
    {
        return !passive && !ownKey;
    }
}

/// Something in the last seconds of a match.
struct RecapLine
{
    enum Kind : ubyte { damage, absorbed, held, interrupted }

    Kind kind;
    bool mine;                      /// the player did it, and did not suffer it
    float before = 0;               /// seconds to the end
    string title, picture;          /// both empty for an auto attack
    float amount = 0;               /// health, or seconds
    string stopped;                 /// what was interrupted
}

struct RecapView
{
    bool won, draw;
    int seconds;
    RecapLine[] lines;
    int taken, dealt;
    string[] unused;                /// defences that could have been used
}

/// One talent of a row.
struct TalentView
{
    uint talent, spell;
    string title, picture;
    bool chosen, planned;           /// in force, or waiting for its row
}

struct TalentRowView
{
    TalentView[] options;
    float opensIn = 0;              /// 0: it is open
    bool isKept;                    /// one belongs to the character, and another can take its place at any time
    bool isVow;                     /// of those, the one that is for every spec
    bool inMatch;                   /// then a new one of those counts from the next one

    bool decided() const
    {
        foreach (ref one; options)
            if (one.chosen)
                return true;
        return false;
    }
}

/// How the rounds of a match stand. Nothing to win: the match has none.
struct RoundsView
{
    ubyte number, toWin;
    ubyte mine, theirs;             /// won. Of several other sides the one that has most
}

/// Two who fight, for whoever looks on.
struct DuelView
{
    static struct Side
    {
        uint unit;                  /// 0: hides at the moment
        string name;
        float health = 0;           /// the share that is left
    }

    bool there;
    Side[2] sides;
}

/// What hangs over a unit in the world.
struct PlateView
{
    uint unit;
    string name;
    ubyte level;
    Vec4 levelColour, healthColour;
    int health, maxHealth;
    bool isTarget, hostile;
    CastView cast_;
    AuraView important;
}

/// One of the few stats by which our own specs differ.
struct StatView
{
    string name;                    /// as in the rows
    int value;
}

/// On both action bars, in rows of barRow. The first has the places before firstBar, the second all others.
enum size_t barPlaces = 48, firstBar = 24, barRow = 12;

/// The button of whoever is where no match is played.
struct SeekView
{
    bool there;
    bool on;                        /// the player looks for a match
    uint together;                  /// with how many of their party, themselves too
}

/// Something that somebody asks the player. Without words nobody does.
struct QuestionView
{
    uint number;
    string words;
    float left = 0;                 /// the share of the time to answer
    string[2] answers;              /// what stands on the buttons for yes and no
}

/// What somebody says to the player. Without a name nobody does.
struct TalkView
{
    string name, text;
    uint unit;                      /// who
    uint told;                      /// another number each time that it is said
    bool offers;                    /// there is something to say yes or no to
    bool passes;                    /// nobody asked, and it goes by itself
}

struct GoalLine
{
    string text;
    bool done;
}

/// What is to be done here. Without a title there is no mission.
struct GoalsView
{
    string title, rank;
    GoalLine[] lines;
}

/// How a place is drawn on the sheet of paper.
enum PaperMark : ubyte { village, mission, wanted }

/// Whether one can go to a place, and why not. Here: it is where they stand.
enum PaperWay : ubyte { here, open, notTaken, tooMany, notLeader }

/// A form of whoever waits at a place, as a seal of wax under its mark. Ours.
struct SealView
{
    ubyte form;
    bool open, won;
    string says;                    /// what it is, or what opens it
}

struct PaperPlace
{
    string title, road;
    float[2] at;
    PaperMark mark;
    PaperWay way;
    uint mission;
    SealView[] seals;               /// none, if there is only one form
}

/// The sheet with the places to which a gate leads. Without places nobody stands at one.
struct PaperView
{
    PaperPlace[] places;
    uint told;                      /// another number each time that the server says it

    PaperView copy() const
    {
        PaperPlace[] all;
        foreach (ref place; places)
            all ~= PaperPlace(place.tupleof[0 .. $ - 1], place.seals.dup);
        return PaperView(all, told);
    }
}

/// A name in the world, where no match is played.
struct NameView
{
    uint unit;
    string name;
    bool person;                    /// played by nobody
    string title;                   /// what they have earned and chosen to show, or none
    bool golden;
    string sign;                    /// the picture beside a title in gold
}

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

struct ScreenView
{
    NameView[] names;
    EntranceView[] entrances;
    bool introduces;                /// names or rings are shown before a round, so the count makes room for them
    float startsIn = 0;             /// seconds until the round begins, or 0
    TooltipView person;             /// whom the pointer is on, where nobody fights
    SeekView seek;
    QuestionView question;
    TalkView talk;
    GoalsView goals;
    PaperView paper;
    GainsView gains;
    LevelView level;
    AdvanceView advance;
    ShowView[] shows;               /// what the player has earned
    WallView wall;
    PlateView[] plates;
    bool hasTarget;
    bool hasMatch;                  /// two sides fight here. Elsewhere an enemy is only something to practise on
    UnitView player, target, focus;
    UnitView[] friends;             /// all of one's own side but the player
    UnitView[] enemies;             /// all whom the player can see, if there is more than one of them
    ubyte comboPoints;              /// of the player on this target
    BossView boss;
    RingView[] rings;               /// of all whom the player can see
    uint[] hunted;                  /// whom enemies go for that a computer plays, if there are several
    SlotView[barPlaces] slots;
    BookView[] book;
    TalentRowView[] talents;
    RoundsView rounds;
    DuelView duel;
    StatView[] stats;               /// empty for a class of WoW's
    MacroView[] macros;             /// only while their window is open
    GoodsView goods;
}

/// Whose frame it is.
enum FrameOf : ubyte { player, target, focus }

/// How a cast came to its end.
enum CastEnd : ubyte { launched, interrupted }

/// A resolved hover query. Empty strings omit their part of a line.
struct TooltipView
{
    string title, kind, cost, range, cast_, cooldown, remaining, description;
    bool aura;
}

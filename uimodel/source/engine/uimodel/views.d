/// What the screens are told, once a frame. They ask nobody for more. Times are in seconds.
module engine.uimodel.views;

import engine.core.math : Vec3, Vec4;
public import engine.uimodel.goods;
public import engine.uimodel.deeds;
public import engine.uimodel.errands;
import engine.uimodel.natures : NatureView;
import engine.uimodel.spirits : SpiritView;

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
    StopView stops;

    RingView copy() const @safe
    {
        return RingView(there, unit, teeth, most, shape, colour, left, open, stops.copy);
    }
}

struct StopPlace
{
    ToothShape shape;
    Vec4 colour = Vec4(0, 0, 0, 0);
}

/// A cast that only different kinds of attack stop. Ours.
struct StopView
{
    ubyte most;                     /// so many kinds. 0: there is no such cast
    StopPlace[] struck;
    StopPlace again;                /// a kind that struck once more, and did nothing
    float sinceAgain = 0;           /// seconds

    StopView copy() const @safe
    {
        return StopView(most, struck.dup, again, sinceAgain);
    }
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
    CastView cast_;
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
    Vec4 healthColour;              /// that of its class, if it has one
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
    bool standsIn;                  /// a quick form, for as long as the button cannot be paid for
    float lasts = 0, lastsTotal = 0;    /// what it left on the target goes on for so many seconds more, and did for so many
    Vec4 lastsColour;

    bool glows() const pure nothrow @nogc @safe { return glow != Glow.none; }
}

/// One macro in its window. Without a name there is none.
struct MacroView
{
    string name, picture;
}

/// A small picture beside an ability in the book, for what else it does, with the words for whoever points at it.
struct BookSign
{
    string title, picture, text;
}

/// What stands over all abilities of a kind.
struct BookHeading
{
    string title, question, picture;
}

/// One ability in the book. Those under one heading follow each other.
struct BookView
{
    uint spell;
    string title, picture;
    bool passive;                   /// always active
    bool ownKey;                    /// a command of its own uses it
    string note;                    /// what else its button can be
    bool missing;                   /// a talent gives it, and the player does not have that one, or not yet
    BookHeading heading;
    BookSign[] signs;
    const(uint)[] first, then;      /// the spells that set it up, and those that it sets up

    /// It is made for the bar, if the player has it.
    bool isButton() const
    {
        return !passive && !ownKey;
    }

    /// It can be used from the book, and taken to the bar.
    bool movable() const
    {
        return isButton && !missing;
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
    bool fell;                      /// the match goes on, and they will be back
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
    uint class_;                    /// it is no talent, but whom one fights as
    bool closed;                    /// a spirit that one wears does the same
}

struct TalentRowView
{
    TalentView[] options;
    float opensIn = 0;              /// 0: it is open
    bool isKept;                    /// one belongs to the character, and another can take its place at any time
    bool isVow;                     /// of those, the one that is for every spec
    bool inMatch;                   /// then a new one of those counts from the next one
    bool isClass;                   /// whom one fights as
    bool again;                     /// it can be chosen anew, also after it was decided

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
    PointView point;
}

/// A place to hold: how much of the round each side has, and whose it is.
align(8) struct PointView
{
    enum Whose : ubyte { nobody, mine, theirs }

    bool there;
    ubyte mine, theirs;             /// percent. Of several other sides the one that has most
    Whose holder, taker;            /// taker: whose the bar is
    float bar = 0;                  /// the share of it that is full
    Vec3 at;                        /// in the world
    float returnsIn = 0;            /// seconds until the player comes back to life. 0: they live, or nobody comes back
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

/// They have gone too far from the flag of their duel.
struct ReturnView
{
    bool there;
    float left = 0;                 /// until they have fled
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
    uint mode, size;                /// which one: how one wins, and people on a side
    bool rated;
    uint ready, asked;              /// a match waits for so many, and ready of them have entered. 0: none does
    RatingView[] ratings;           /// the player's own, of the sizes that they have one for
    bool small;                     /// they have a mission to go to
}

struct RatingView
{
    uint size, rating;              /// size: people on a side
}

/// A rating that has just changed. Size 0: none has.
struct RatedView
{
    uint size, before, now;
}

/// Something that somebody asks the player. Without words nobody does.
struct QuestionView
{
    uint number;
    string words;
    float left = 0;                 /// the share of the time to answer
    string[2] answers;              /// what stands on the buttons for yes and no
    bool more;                      /// others wait behind it
}

/// What somebody says to the player. Without a name nobody does.
struct TalkView
{
    string name, text;
    uint unit;                      /// who
    uint told;                      /// another number each time that it is said
    string[] answers;               /// what the player can say to it, four at the most
    string picture;                 /// over the words, or none
}

/// Somebody has a mission for the player: one that they have done, or one that they have not.
enum NameMark : ubyte { none, again, first }

struct NameView
{
    uint unit;
    string name;
    bool person;                    /// played by nobody
    NameMark mark;
    string title;                   /// what they have earned and chosen to show, or none
    bool golden;
    string sign;                    /// the picture beside a title in gold
}

/// What keeps the player from everything, and what would end it. Ours.
struct HeldView
{
    string title;                   /// empty: nothing does
    string words;
    long steps;                     /// that are left, and the share and the seconds they are
    float left = 0, seconds = 0;
    long began;                     /// in which step: another number is another one, also with the same title
}

struct ScreenView
{
    HeldView held;
    NameView[] names;
    EntranceView[] entrances;
    bool introduces;                /// names or rings are shown before a round, so the count makes room for them
    float startsIn = 0;             /// seconds until the round begins, or 0
    TooltipView person;             /// whom the pointer is on, where nobody fights
    SeekView seek;
    RatedView rated;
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
    bool calm;                      /// nobody fights, so one may be asked to choose: in the village, before the gates open and between two rounds
    bool fights;                    /// the player is in combat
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
    NatureView nature;
    SpiritView spirits;
    RoundsView rounds;
    DuelView duel;
    ReturnView back;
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

/// What the screens are told, once a frame. They ask nobody for more. Times are in seconds.
module engine.uimodel.views;

import engine.core.math : Vec4;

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
    RingView ring;
}

struct UnitView
{
    bool there;
    uint unit;                      /// whose it is, for a click
    string name;
    ubyte level;
    bool alive, hostile;
    int health, maxHealth;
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
    ControlView[] vows;             /// that are in force, in the order in which they were taken
}

/// One place on the action bar.
struct SlotView
{
    bool there;
    string picture;
    bool usable;                    /// as far as the player alone decides it: not whether a target is right or near
    bool lacksPower;                /// why it is not usable
    bool tooFar, tooNear;           /// the target. Never both
    float cooldownLeft = 0, cooldownTotal = 0;
    bool glows;
    ubyte steps, stepsOf;           /// how far its bonus is, and how many it takes. 0 without one under way
    bool answers;                   /// used now it stops a cast
    string uses;                    /// empty when the spell has no store, "0" when spent
    string name;                    /// of a macro
    bool changed;                   /// it is another form of its button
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
    bool mayStayEmpty;              /// nobody is reminded of it
    bool closed;                    /// too late for a first choice
    bool deals;                     /// one more can be chosen now, whatever is in force

    bool decided() const
    {
        if (deals)
            return false;
        foreach (ref one; options)
            if (one.chosen)
                return true;
        return false;
    }
}

/// One card that can be taken before a round. Its text says what it costs and what it gives.
struct CardView
{
    uint talent;
    string title, picture, text;
    bool taken;                     /// so far
}

/// What is on offer before a round. Without cards nothing is.
struct OfferView
{
    CardView[] cards;
    float left = 0, total = 0;      /// until it closes
}

/// How the rounds of a match stand. Nothing to win: the match has none.
struct RoundsView
{
    ubyte number, toWin;
    ubyte mine, theirs;             /// won. Of several other sides the one that has most
}

/// What hangs over a unit in the world.
struct PlateView
{
    uint unit;
    string name;
    ubyte level;
    Vec4 levelColour, healthColour;
    int health, maxHealth;
    bool isTarget;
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
}

/// What somebody says to the player. Without a name nobody does.
struct TalkView
{
    string name, text;
    uint unit;                      /// who
    uint told;                      /// another number each time that it is said
}

/// A name in the world, where no match is played.
struct NameView
{
    uint unit;
    string name;
    bool person;                    /// played by nobody
}

struct ScreenView
{
    NameView[] names;
    SeekView seek;
    TalkView talk;
    PlateView[] plates;
    bool hasTarget;
    UnitView player, target, focus;
    UnitView[] friends;             /// all of one's own side but the player
    UnitView[] enemies;             /// all whom the player can see, if there is more than one of them
    ubyte comboPoints;              /// of the player on this target
    BossView boss;
    RingView[] rings;               /// of all whom the player can see
    SlotView[barPlaces] slots;
    BookView[] book;
    TalentRowView[] talents;
    OfferView offer;
    RoundsView rounds;
    StatView[] stats;               /// empty for a class of WoW's
    MacroView[] macros;             /// only while their window is open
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

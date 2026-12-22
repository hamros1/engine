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
}

struct UnitView
{
    bool there;
    string name;
    ubyte level;
    bool alive, hostile;
    Vec4 portrait;                  /// the piece of the picture with all classes
    int health, maxHealth;
    int power, maxPower;
    float powerShare = 0;           /// of the maximum, with the part of a point that is still on its way
    string powerLabel;
    Vec4 powerColour;
    float secondaryShare = 0;
    string secondaryLabel;          /// empty without such a power, and for everybody but the player
    Vec4 secondaryColour;
    CastView cast_;
    AuraView[] auras;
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
    string uses;                    /// empty when the spell has no store, "0" when spent
    string name;                    /// of a macro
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
}

struct ScreenView
{
    PlateView[] plates;
    bool hasTarget;
    UnitView player, target, focus;
    ubyte comboPoints;              /// of the player on this target
    SlotView[12] slots;
    BookView[] book;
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

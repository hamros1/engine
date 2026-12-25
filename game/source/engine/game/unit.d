/// The state of one unit. Plain data: everything here can be copied, compared and saved.
module engine.game.unit;

import engine.core.ids : Id;
import engine.core.math : Vec3;
import engine.core.time : Tick, Ticks;
import engine.game.control : MoveInput;
import engine.game.defs;
import engine.game.spirits : Worn;

/// The place in the world in the low half, counted from 1, and which of the units it is that have had this place in the high half.
/// The first has life 0, so its id is the place itself. Messages carry only the place.
alias UnitId = Id!"unit";

enum uint lastLife = ushort.max;

UnitId unitId(uint place, uint life) pure nothrow @nogc @safe
in (place && place <= ushort.max && life <= lastLife)
{
    return UnitId(life << 16 | place);
}

/// 0 for nobody.
ushort place(UnitId id) pure nothrow @nogc @safe
{
    return id.value & 0xFFFF;
}

uint life(UnitId id) pure nothrow @nogc @safe
{
    return id.value >> 16;
}

pure nothrow @nogc @safe unittest
{
    assert(UnitId(2).place == 2 && UnitId(2).life == 0 && unitId(2, 0) == UnitId(2));
    assert(unitId(2, 1) == UnitId(65_538) && unitId(2, 1).place == 2 && unitId(2, 1).life == 1);     // 65,536 + 2
    assert(unitId(ushort.max, lastLife) == UnitId(uint.max) && !UnitId.init.place);
}

enum Medium : ubyte { ground, air, water }

/// Horizontal yards per second and fractional simulation ticks left. Zero distance means ordinary movement.
struct Travel
{
    Vec3 velocity;
    float remaining = 0;
    uint serial, request;
    bool forced;
    ubyte wait;             /// whole ticks that it stands before the first of the rest
    float length = 0;       /// ticks of the whole path, for the change of speed
    float start = 1;        /// share of the average speed at its start, 2 minus this at its end
    bool brakes;            /// whoever steers against it stops
    ubyte leap;             /// yards a second of a jump out of it, or 0 if there is none
}

/// May a path begin in the air?
enum Airborne : ubyte { never, always, once }

/// What the spell of a path does to its target once the wait is over, and for no longer than the path.
struct Reaching
{
    SpellId spell;
    UnitId target;
    uint serial;            /// of the path
    bool arrived;
}

/// A committed path, even if replaced before the next snapshot.
/// A path that hits whom it passes.
struct Rush
{
    SpellId spell;
    Travel path;            /// as it was after the last step
    Vec3 from;              /// where the unit was then
    Vec3 start;
    UnitId[] passed;
}

struct TravelCommit
{
    Travel path;
    Vec3 position;
    Medium medium;
}

/// Reserved by a hit until the end of this step. No source tracking.
struct PendingForce
{
    Vec3 velocity;
    float distance = 0, speed = 0;
    UnitId by;
    SpellId onWall;         /// what the thrower does to the thrown one at a wall
}

/// Somebody is on the way to a wall, perhaps. Lasts as long as the forced path.
struct Thrown
{
    SpellId onWall;
    UnitId by;
    Vec3 direction;
    bool atWall;            /// stood against it already, so there is no path
}

/// The way of a jump whose press was heard late, so that the keys of its step are other ones. Not given: the keys of the step.
struct Takeoff
{
    bool given;
    Vec3 direction;
    float facing = 0;
}

/// Positions are in yards, z points up, and a facing of 0 looks along x and grows counter-clockwise.
struct Body
{
    Vec3 position;      /// of the feet
    float facing = 0;
    Vec3 direction;     /// where it wants to go: length 1, or 0 to stand
    bool jump;          /// wants to, in the next step
    Vec3 velocity;      /// in forced flight XY retains ordinary momentum and Z is the actual vertical speed
    Medium medium;
    Travel travel;
    bool airJumped;     /// has jumped again since it left the ground
    bool airTravelled;  /// has begun a path in the air that may begin there only once
    bool walks;         /// where it wants to go, instead of running
    Takeoff takeoff;    /// of the jump
    ubyte remembers;    /// for so many steps a jump that could not be done yet
    ubyte ledge;        /// for so many steps after it has walked off an edge the first jump
}

/// Power is counted in parts this small, so that regeneration at 60 steps a second loses nothing.
/// Three seconds for a point must also come out even.
enum long powerUnit = 180_000;

struct PowerPool
{
    long parts;
    long remainder, divisor = 1;    /// fraction of a part from damage to different health pools
    Tick spentAt = Tick(long.min / 2);
    Tick gainedAt = Tick(long.min / 2);     /// by gain, not by itself
    long deeds, wounds;             /// where it came from since it was last empty: abilities, and lost health with woundsFeed

    int whole() const pure nothrow @nogc @safe
    {
        return cast(int)(parts / powerUnit);
    }
}

struct AuraEffect
{
    EffectId def;
    double amount = 0;      /// for an absorb, what is left
    Tick nextPeriod;
    double waiting = 0;     /// of what stores: too little for a stack so far
}

struct Aura
{
    uint id;                /// unique in the world
    SpellId spell;
    UnitId caster;
    Tick ends = forever;
    double breakDamage = 0; /// how much more damage it survives; 0: any amount
    uint series;            /// preserved when a full stack bonus is refreshed
    ubyte stacks = 1;
    ubyte charges;          /// 0: not counted
    AuraEffect[] effects;
    Ticks length;           /// from the beginning to the end, or 0 without an end
    UnitId[] touched;       /// whom its onceEach effect has reached
}

enum forever = Tick(long.max / 2);

struct Cast
{
    SpellId spell;
    UnitId target;
    Tick ends;
    ubyte delays;           /// how often damage has pushed it back
    Ticks length;
    uint request;           /// the player's number for it, or 0
    bool locked;            /// a wall no longer saves the target
    uint[] bonuses;         /// full stack bonuses present at the start
    MoveInput travelInput;  /// queued direction, independent of later movement
    Tick begins;
    Tick ripe;              /// a held cast can be let go from here on
    bool letGo;             /// it was pressed again
    bool feint;             /// the same, and it will do nothing
    uint path;              /// ours: the serial of a path that does not break it, begun by a spell with keepsCast
    SpellId[] struck;       /// the kinds of attack that have struck its unit since it began, where that can stop it
}

/// One unstarted request, bound to one numbered neutral input.
struct WaitingStop
{
    SpellId spell;
    UnitId target;
    uint request, input;
}

/// What the next use of a button was to do more, see habits.d.
struct Carried
{
    SpellId button;
    double amount = 0;
    Tick until;
}

struct Stored
{
    ubyte count;
    Tick next;
}

struct Cooldown
{
    SpellId spell;
    Tick ends;
}

/// A proc that has just happened does not happen again before this.
struct Resting
{
    uint proc;
    Tick ends;
}

/// Left is the share of a swing still to wait, so that a change of speed changes only what is left.
struct Swing
{
    bool armed;
    double left = 0;
    Tick last = Tick(long.min / 2);
}

/// How often something lucky could have come since it last did, for whoever counts instead of only rolling dice.
struct Tally
{
    SpellId trigger;
    uint count, latest;
}

struct CombatLink
{
    UnitId with_;
    Tick ends;
}

struct Diminishing
{
    DiminishingId group;
    ubyte uses;
    ubyte active;           /// auras of the group that are on the unit now
    Tick resets;            /// valid while active is 0
}

struct Unit
{
    UnitId id;
    ClassId class_;
    ubyte side;
    ubyte level;
    bool alive = true;
    bool gone;                      /// has left, and is only a record of who they were
    Yielded yielded;                /// not alive, and yet with health
    Tick awayUntil;                 /// too far from the middle: then they have fled. 0 inside
    bool apart;                     /// seen from here on a ground of its own, and nobody here reaches it. Only a client has such units
    Tick leftAt;                    /// valid while gone
    Tick returnsAt;                 /// while dead, where the fallen come back
    Tick fightBegan;                /// valid while inCombat

    Body start;                    /// where it first stood
    Body body_;
    Vec3 came;                     /// so far in this step, on foot or carried
    bool tookOff;                  /// actual impulse this step, before collision
    bool travelled;               /// includes the last moving step
    bool forcedStep;              /// includes the last forced step
    uint movingSerial;            /// zero if no path entered movement
    TravelCommit[] travelStarts;    /// this step, in commit order
    PendingForce pendingForce;
    Thrown thrown;
    Reaching reaching;
    Rush rush;

    /// It will not jump by itself in the next step.
    void forgetJump() @safe
    {
        body_.jump = false;
        body_.remembers = 0;
    }

    void recordStart() @safe
    {
        travelStarts ~= TravelCommit(body_.travel, body_.position, body_.medium);
    }

    int health;
    int[17] past;                   /// its health every quarter of a second, the last one at 0
    ubyte pasts;                    /// so many of them count
    PowerPool[Power.max + 1] powers;
    double[Stat.max + 1] stats = 0;

    Aura[] auras;
    Cast cast_;                     /// spell is none when not casting
    int counted = -1;               /// while a place goes off: the points of its spell's power that its owner had when it was laid down
    bool hasShared;                 /// a friend got a part of its last defence, see sharesShield
    bool lit;                       /// while a button that was lit up does its work, also when it lands or its place goes off
    bool spent, asleep;             /// for spirits: has burnt on once in this round, and a vow lets them sleep
    bool guttered;                  /// likewise: its flame has gone out in this step, and at the end of it the unit falls
    UnitId snuffer;                 /// likewise: whose kill that is
    Carried carried;                /// for the first blow of a button that strikes later
    double hurried = 0;             /// in percent: so much shorter lasts what it launches now, out of a stun
    float held = 0;                 /// how much of the time that it could be held, during its launch
    SpellId[] fresh;                /// abilities of its own that harm and have drawn no blood yet
    WaitingStop waitingStop;
    Cast queued;                    /// tried again as soon as it can start
    Tick globalCooldownEnds;
    Cooldown[] cooldowns;
    Resting[] resting;              /// known to the server only
    Tally[] tallies;                /// begins anew with each round, and as another class
    Stored[SpellId] uses;
    byte[SpellId] moreUses;         /// from talents, on top of the spell's own, or fewer
    Ticks[SpellId] together;        /// likewise: its uses come back all at once, so long after the last was spent
    SpellId[] given;                /// passives that neither its class nor a talent gave it. They stay as long as the unit
    SpellId lent;                   /// ours: of the thing that it is using, for as long as it does
    Body lentAt;                    /// where that thing stands
    TalentId[] talents;             /// in the order in which they came into force
    TalentId[] planned;             /// chosen for rows that are still closed, and a vow for when there is calm
    TalentId[] shelved;             /// what belongs to classes that it was, or could be, in this match
    ClassId nextClass;              /// chosen while dead: as this one it comes back
    const(Worn)[] wholes;           /// the vow, the spirits and the nature of each other class that it has some for, see changing.d
    TalentId[] plannedWhole;        /// a whole choice, see spirits.d
    bool plansWhole;                /// it waits for calm, also when it is empty
    Tick[School.max + 1] lockedUntil;
    SpellId lastUsed;               /// the last ability of its own that went off
    SpellId lockedBy;               /// the last interrupt, for the picture
    Diminishing[] diminishing;

    UnitId attacking;               /// auto attack
    UnitId taughtBy;                /// whose blow has filled its ring
    Tick brims;                     /// valid while the ring is full: then it strikes back
    UnitId helps;                   /// it came to help this one, see helpers.d. Only the side that runs the rules knows
    Swing[Hand.max + 1] swings;
    UnitId comboTarget;
    ubyte comboPoints;
    CombatLink[] combat;

pure nothrow @nogc @safe:

    double stat(Stat which) const
    {
        return stats[which];
    }

    bool isCasting() const
    {
        return cast(bool) cast_.spell;
    }

    bool inCombat() const
    {
        return combat.length > 0;
    }
}

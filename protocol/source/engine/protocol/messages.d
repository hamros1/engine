/// The gate protocol, in opcode order. All wire values are ours, from audit 8 §4.5.
module engine.protocol.messages;

import engine.core.flags : Flags;
import engine.core.table : MaxLength;
import engine.protocol.duels;
import engine.protocol.errands;
import engine.protocol.party;
import engine.protocol.schema : AllowedIn, Channel, FlagBytes, Opcode, OnChannel, Rate, Secret,
    State, ToClient, ToServer;
import engine.protocol.social;
import std.meta : AliasSeq;

enum RefusedReason : ubyte
{
    wrongProtocol = 1, badTicket = 2, oldTicket = 3, full = 4, banned = 5, closing = 6,
}

enum GoodbyeReason : ubyte
{
    leaving = 1, closing = 2, replaced = 3, tooFast = 4, badMessage = 5, silent = 6, noStorage = 7,
}

@FlagBytes(1) enum MoveButton : ubyte
{
    forward = 0, back = 1, left = 2, right = 3, rise = 4, sink = 5, jump = 6,
}

@FlagBytes(2) enum MoverFlag : ubyte { inAir = 0, inWater = 1, alive = 2, mayTurn = 3, held = 4, travelling = 5, forced = 6, airJumped = 7, airTravelled = 8, grounded = 9, brakes = 10 }
enum UnitKind : ubyte { player = 1, creature = 2, pet = 3 }
enum PowerKind : ubyte { mana = 1, energy = 2, rage = 3, strain = 4, growths = 5, heat = 6, spite = 7, pressure = 8, rubble = 9 }
enum RemoveReason : ubyte { outOfRange = 1, hidden = 2, gone = 3 }
/// Triggered: a proc set it off. It ends no cast, and is told so that it can be seen, as WoW does with SMSG_SPELL_GO.
enum CastEnd : ubyte { launched = 1, stopped = 2, interrupted = 3, triggered = 4 }

enum CastResult : ubyte
{
    done = 0, unknownSpell = 1, dead = 2, stunned = 3, casting = 4, globalCooldown = 5, cooldown = 6,
    lockedOut = 7, inCombat = 8, needsStealth = 9, noTarget = 10, badTarget = 11, targetDead = 12,
    cannotSee = 13, outOfRange = 14, notFacing = 15, notInSight = 16, moving = 17, notEnoughPower = 18,
    needsComboPoints = 19, dropped = 20, cannotMove = 21, needsShield = 22, needsMarks = 23, forbidden = 26, eaten = 27, needsBleeding = 28,
    nothingToSpend = 29,
}

enum HitOutcome : ubyte { hit = 1, critical = 2, miss = 3, dodge = 4, parry = 5, immune = 6, countered = 7 }
@FlagBytes(1) enum HitFlag : ubyte { periodic = 0, offHand = 1, triggered = 2, heal = 3 }
enum AuraChange : ubyte { applied = 1, expired = 2, replaced = 3, broken = 4, removed = 5, died = 6 }
enum MatchPhase : ubyte { waiting = 1, running = 2, over = 3 }
enum CharacterResult : ubyte { created = 1, badName = 2, reservedName = 3, nameTaken = 4, hasCharacter = 5, badClass = 6, noCharacter = 7 }

@ToServer(Opcode.hello) @OnChannel(Channel.reliable) @AllowedIn(State.newConnection) @Rate(1) @Secret
struct Hello
{
    ulong protocol;
    uint build;
    @MaxLength(256) ubyte[] ticket;
}

@ToClient(Opcode.refused) @OnChannel(Channel.reliable) @AllowedIn(State.newConnection)
struct Refused
{
    ubyte reason;       /// Old clients must be able to read new reasons.
    ushort retrySeconds;
}

@ToClient(Opcode.welcome) @OnChannel(Channel.reliable) @AllowedIn(State.newConnection)
struct Welcome
{
    uint session, tick;
    ubyte tickRate;
}

@ToServer(Opcode.ping) @OnChannel(Channel.unreliable) @AllowedIn(State.afterLogin) @Rate(4)
struct Ping
{
    uint sequence, clientTime;
}

@ToClient(Opcode.pong) @OnChannel(Channel.unreliable) @AllowedIn(State.afterLogin)
struct Pong
{
    uint sequence, clientTime, tick;
}

@ToServer(Opcode.goodbye) @ToClient(Opcode.goodbye) @OnChannel(Channel.reliable) @AllowedIn(State.all) @Rate(1)
struct Goodbye
{
    GoodbyeReason reason;
}

struct Input
{
    Flags!MoveButton flags;
    ushort facing;
    byte pitch;
}

@ToServer(Opcode.moveInput) @OnChannel(Channel.unreliable) @AllowedIn(State.inArea) @Rate(60)
struct MoveInput
{
    uint newest, lastSnapshot;
    @MaxLength(12) Input[] inputs;       /// Oldest first.
}

@ToServer(Opcode.castSpell) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(20)
struct CastSpell
{
    uint request, spell;
    ushort target;
    uint tick;
    uint stopInput;              /// last sample on release or first sampled stop, zero otherwise
    @MaxLength(1) Input[] travelInput; /// direction at press, never a movement sample
    bool again;                  /// pressed once more while its player saw it being cast
}

@ToServer(Opcode.stopCasting) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(20)
struct StopCasting
{
    uint request;      /// The cast to stop, or zero for any cast.
}

@ToServer(Opcode.setAttack) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(10)
struct SetAttack
{
    ushort target;
}

@ToServer(Opcode.cancelAura) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(10)
struct CancelAura
{
    uint spell;
}

/// Also for a row that is still closed. Then it waits. A vow is saved with the character, and can be sworn before one goes into the world.
@ToServer(Opcode.chooseTalent) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin) @Rate(10)
struct ChooseTalent
{
    uint talent;
}

@ToServer(Opcode.setTarget) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(20)
struct SetTarget
{
    ushort target;
}

@ToClient(Opcode.enterArea) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct EnterArea
{
    uint tick, map, matchId, rules;     /// the map's number in `maps`, and that of this one area
    ushort you;
    float[3] origin;
    ubyte sendRate;                     /// snapshots a second
    uint mode;                          /// how one wins here, its number in `match_modes`, or 0
}

struct AuraState
{
    ubyte slot;
    uint spell;
    ushort caster;
    ubyte stacks;
    uint remainingMs, durationMs, tickDamage;
}

@ToClient(Opcode.spawnUnit) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct SpawnUnit
{
    uint tick;
    ushort unit;
    UnitKind kind;
    uint definition;
    ushort owner;
    ubyte side, level;
    @MaxLength(24) string name;
    float[3] position;
    ushort facing;
    uint health, maxHealth;
    PowerKind powerKind;
    ushort power, maxPower;
    Flags!MoverFlag flags;
    @MaxLength(64) AuraState[] auras;
    ubyte secondary;
    @MaxLength(8) uint[] looks;             /// what it wears and brings, and whose body it has if that is not its class's
}

@ToClient(Opcode.removeUnit) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct RemoveUnit
{
    uint tick;
    ushort unit;
    RemoveReason why;
}

struct TravelState
{
    uint travelSerial, request;
    float[2] velocity;         /// the average
    float remaining;           /// fractional ticks
    ubyte wait;                /// ticks that it still stands first
    float length, start;       /// ticks of the whole, and the share of the average speed at its start
    ubyte leap;                /// yards a second of a jump out of it, 0 for none
}

struct Self
{
    float[3] position, velocity;
    float forwardSpeed, backwardSpeed;
    Flags!MoverFlag flags;
    ushort facing;
    uint handledRequest;
    @MaxLength(1) TravelState[] travel;
    ubyte remembers, ledge;     /// steps, see Body
}

struct Mover
{
    ushort unit;
    ushort[3] position;
    ushort facing;
    Flags!MoverFlag flags;
}

@ToClient(Opcode.snapshot) @OnChannel(Channel.unreliable) @AllowedIn(State.inArea)
struct Snapshot
{
    uint tick, lastInput;
    Self self;
    @MaxLength(88) Mover[] movers;
    uint jumpSerial;
    ushort jumpsOpen;           /// so many inputs before lastInput the first one lies that may still get a jump's answer
}

@ToClient(Opcode.vitals) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct Vitals
{
    uint tick;
    ushort unit;
    uint health;
    ushort power;
    ubyte comboPoints, secondary;
    ushort nextPowerMs;        /// owner only, until the next whole point. 0 at the maximum and for other powers
}

@ToClient(Opcode.castStarted) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct CastStarted
{
    uint tick;
    ushort caster;
    uint spell;
    ushort target, castMs, elapsedMs;    /// elapsed on re-entry, zero on a new cast
}

@ToClient(Opcode.castEnded) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct CastEnded
{
    uint tick;
    ushort caster;
    uint spell;
    ushort target;
    CastEnd how;
    ushort by;
}

@ToClient(Opcode.castAnswer) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct CastAnswer
{
    uint tick, request, spell;
    CastResult result;
    uint cooldownMs;
    ushort globalMs;
}

@ToClient(Opcode.combatHit) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct CombatHit
{
    uint tick;
    ushort source, target;
    uint spell;
    ubyte schools;
    HitOutcome outcome;
    Flags!HitFlag flags;
    uint amount, absorbed, overkill;
}

@ToClient(Opcode.auraChanged) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct AuraChanged
{
    uint tick;
    ushort unit;
    ubyte slot;
    AuraChange change;
    uint spell;
    ushort caster;
    ubyte stacks;
    uint remainingMs, durationMs, tickDamage;
}

@ToClient(Opcode.matchState) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct MatchState
{
    uint tick;
    MatchPhase phase;
    ushort secondsLeft;
    ubyte winner;       /// 255 means nobody.
    @MaxLength(10) ushort[] deaths;
    ushort startsInMs;  /// while it counts down before it begins, or before a round. Not in the pause after a round
    ubyte round;        /// which one, from 1. 0: it has none
    @MaxLength(10) ubyte[] won;     /// rounds, by side
    uint begins;        /// the tick from which this round counts
}

@ToClient(Opcode.castDelayed) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct CastDelayed
{
    uint tick;
    ushort caster, ms;
}

struct Cooldown
{
    uint spell, ms;     /// 0 ms: it can be used now.
    ubyte uses;
    uint rechargeMs;    /// time to the next use, 0 when full
}

@ToClient(Opcode.cooldowns) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct Cooldowns
{
    uint tick;
    @MaxLength(64) Cooldown[] list;
    ushort globalMs;
}

/// Follows EnterArea before the first command for its match (audit 8 §4.5).
@ToServer(Opcode.areaReady) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(4)
struct AreaReady
{
    uint matchId;
}

enum JumpResultKind : ubyte { started = 1, refused = 2, coalesced = 3, expired = 4 }

@ToClient(Opcode.jumpResult) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct JumpResult
{
    uint tick, serial, input, usedInput;
    JumpResultKind result;
}

struct TravelStart
{
    uint request, throughInput;
}

@ToClient(Opcode.travelPoint) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct TravelPoint
{
    uint tick, travelSerial;
    Mover mover;
    @MaxLength(1) TravelStart[] owner;
}

/// Reliable final self state at a forced boundary. No owner cast request.
@ToClient(Opcode.forcedOwner) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct ForcedOwner
{
    uint tick, travelSerial, lastInput, jumpSerial;
    ushort jumpsOpen;           /// as in Snapshot
    Self self;
}

/// Something lies on the ground. Sent again under the same number when its end moves.
@ToClient(Opcode.zoneAppeared) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct ZoneAppeared
{
    uint tick, zone, definition;
    ushort owner;              /// 0 when the player cannot see them
    ubyte side;
    float[3] position;
    ushort facing;
    float[3] end;              /// of one that lies on a path, else nothing
    uint remainingMs, durationMs;
}

@ToClient(Opcode.zoneGone) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct ZoneGone
{
    uint tick, zone;
    ushort by;                 /// who took it, or 0
}

/// All that this unit has now. Sent when that changes.
@ToClient(Opcode.talents) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct Talents
{
    uint tick;
    ushort unit;
    @MaxLength(16) uint[] active;
    @MaxLength(16) uint[] planned;      /// for the player's own unit only
    @MaxLength(16) uint[] later;        /// of the active ones: those that have become what they are later
}

struct Diminished
{
    ubyte group, uses;
    ushort resetsMs;        /// 0 while one of the group is on the unit
}

/// What the next stun or root would do to this unit, and which schools an interrupt has locked. All of it, when it changes.
@ToClient(Opcode.controlState) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct ControlState
{
    uint tick;
    ushort unit;
    @MaxLength(16) Diminished[] groups;
    uint lockedBy;
    ubyte lockedSchools;
    ushort lockedMs;
}

/// Of an enemy who lets everybody see them (the aura `revealed`). Only what changed.
@ToClient(Opcode.openCooldowns) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct OpenCooldowns
{
    uint tick;
    ushort unit;
    @MaxLength(64) Cooldown[] list;
}

/// The player wants a match, or no longer does. In a place where nobody can win.
@ToServer(Opcode.seekMatch) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(4)
struct SeekMatch
{
    bool on;
}

/// To somebody who stands near and is not played by anybody.
@ToServer(Opcode.talk) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(4)
struct Talk
{
    ushort unit;
}

/// What they say, by its number in `talks`. The client has the words.
@ToClient(Opcode.talkPage) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct TalkPage
{
    uint tick;
    ushort unit;
    uint talk;
    uint offers;                        /// a mission, or 0. Then AnswerTalk says whether they want it
}

struct CharacterRow
{
    @MaxLength(24) string name;
    uint class_, played;                /// the class that was played last, and matches to their end
    uint vow;                           /// a talent, or 0
}

/// Which ones this account has, after Welcome and whenever that has changed. There is one at the most, as long as that is the rule.
@ToClient(Opcode.characters) @OnChannel(Channel.reliable) @AllowedIn(State.loggedIn)
struct Characters
{
    @MaxLength(10) CharacterRow[] all;
}

@ToServer(Opcode.createCharacter) @OnChannel(Channel.reliable) @AllowedIn(State.loggedIn) @Rate(2)
struct CreateCharacter
{
    uint request;
    @MaxLength(48) string name;
    uint class_;
}

@ToClient(Opcode.characterAnswer) @OnChannel(Channel.reliable) @AllowedIn(State.loggedIn)
struct CharacterAnswer
{
    uint request;
    CharacterResult result;
}

/// Into the world, as this class. It may come before Characters, from somebody who knows already whom they play. EnterArea is the answer, or CharacterAnswer when it cannot be.
@ToServer(Opcode.playCharacter) @OnChannel(Channel.reliable) @AllowedIn(State.loggedIn) @Rate(2)
struct PlayCharacter
{
    uint request, class_;
}

alias Messages = AliasSeq!(Hello, Refused, Welcome, Ping, Pong, Goodbye, MoveInput, CastSpell, StopCasting,
    SetAttack, CancelAura, SetTarget, EnterArea, SpawnUnit, RemoveUnit, Snapshot, Vitals, CastStarted,
    CastEnded, CastAnswer, CombatHit, AuraChanged, MatchState, CastDelayed, Cooldowns, AreaReady, JumpResult, TravelPoint, ForcedOwner, ZoneAppeared, ZoneGone, ChooseTalent, Talents, ControlState, OpenCooldowns, SeekMatch, Talk, TalkPage,
    Characters, CreateCharacter, CharacterAnswer, PlayCharacter,
    Speak, Spoken, Relate, Report, Relations, RelationChanged, SocialNotice,
    PartyWish, AnswerQuestion, Question, QuestionGone, PartyState, PartyNews, SeekState,
    AnswerTalk, PlaceList, ChoosePlace, LeaveArea, MissionState, Rewarded, UnitLooks, Attention, Challenge, WatchedMoves);

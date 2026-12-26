/// What a player does with a target and a spell, what becomes of it, and when it can be done again.
module engine.protocol.casting;

import engine.core.table : MaxLength;
import engine.protocol.movement : Input;
import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, Rate, State, ToClient, ToServer;

/// Triggered: a proc set it off. It ends no cast, and is told so that it can be seen, as WoW does with SMSG_SPELL_GO.
enum CastEnd : ubyte { launched = 1, stopped = 2, interrupted = 3, triggered = 4 }

enum CastResult : ubyte
{
    done = 0, unknownSpell = 1, dead = 2, stunned = 3, casting = 4, globalCooldown = 5, cooldown = 6,
    lockedOut = 7, inCombat = 8, needsStealth = 9, noTarget = 10, badTarget = 11, targetDead = 12,
    cannotSee = 13, outOfRange = 14, notFacing = 15, notInSight = 16, moving = 17, notEnoughPower = 18,
    needsComboPoints = 19, dropped = 20, cannotMove = 21, needsShield = 22, needsMarks = 23, forbidden = 26, eaten = 27, needsBleeding = 28,
    nothingToSpend = 29, lost = 30, standsFirm = 31,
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

@ToServer(Opcode.setTarget) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(20)
struct SetTarget
{
    ushort target;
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

@ToClient(Opcode.castDelayed) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct CastDelayed
{
    uint tick;
    ushort caster, ms;
}

@ToClient(Opcode.castAnswer) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct CastAnswer
{
    uint tick, request, spell;
    CastResult result;
    uint cooldownMs;
    ushort globalMs;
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

/// Of an enemy who lets everybody see them (the aura `revealed`). Only what changed.
@ToClient(Opcode.openCooldowns) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct OpenCooldowns
{
    uint tick;
    ushort unit;
    @MaxLength(64) Cooldown[] list;
}

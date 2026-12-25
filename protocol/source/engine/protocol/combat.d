/// What blows and auras do to a unit.
module engine.protocol.combat;

import engine.core.flags : Flags;
import engine.core.table : MaxLength;
import engine.protocol.schema : AllowedIn, Channel, FlagBytes, OnChannel, Opcode, Rate, State, ToClient, ToServer;

enum HitOutcome : ubyte { hit = 1, critical = 2, miss = 3, dodge = 4, parry = 5, immune = 6, countered = 7 }
@FlagBytes(1) enum HitFlag : ubyte { periodic = 0, offHand = 1, triggered = 2, heal = 3 }
enum AuraChange : ubyte { applied = 1, expired = 2, replaced = 3, broken = 4, removed = 5, died = 6 }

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

struct AuraState
{
    ubyte slot;
    uint spell;
    ushort caster;
    ubyte stacks;
    uint remainingMs, durationMs, tickDamage;
    ubyte slow;             /// in percent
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
    ubyte slow;             /// in percent
}

@ToServer(Opcode.cancelAura) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(10)
struct CancelAura
{
    uint spell;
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

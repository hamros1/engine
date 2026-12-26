/// What happened. Procs, the match, the combat log, sounds and effects read it. None of them changes it.
module engine.game.events;

import engine.game.defs : AuraKind, Hand, Power, School, Schools, SpellId, TalentId;
import engine.game.unit : UnitId;
import std.sumtype : SumType;

enum Outcome : ubyte { hit, critical, miss, dodge, parry, immune, countered }

bool landed(Outcome outcome) pure nothrow @nogc @safe
{
    return outcome == Outcome.hit || outcome == Outcome.critical;
}

/// In the order in which they are checked: the first one is the answer.
enum CastFailure : ubyte
{
    none, unknownSpell, dead, stunned, casting, globalCooldown, cooldown, lockedOut, inCombat, needsStealth,
    noTarget, badTarget, targetDead, cannotSee, outOfRange, notFacing, notInSight, moving, notEnoughPower, needsComboPoints, cannotMove,
    needsShield,        /// ours: there is none to give away
    needsMarks,         /// ours: none of the caster's on the target
    forbidden,          /// ours: something on the caster rules this ability out
    eaten,              /// ours: it was used up, and somebody else had it
    needsBleeding,      /// ours: the target does not bleed from the caster
    nothingToSpend,     /// ours: the target has nothing of the caster's that this would use up
    lost,               /// ours: as helpless as stunned, but it is no stun
    standsFirm,         /// ours: an enemy has just moved the target, and nobody else may yet
}

/// The request is the number that the player gave to what was asked for; 0 for everything else.
struct CastStarted { UnitId caster; SpellId spell; UnitId target; uint castMs; uint request; }
struct CastDelayed { UnitId caster; SpellId spell; uint ms; }
struct CastStopped { UnitId caster; SpellId spell; UnitId by; }
struct CastFailed { UnitId caster; SpellId spell; CastFailure reason; uint request; }
struct CastLaunched { UnitId caster; SpellId spell; UnitId target; uint request; }
/// A proc set a spell off. Nobody pressed anything, and no cast has ended.
struct SpellTriggered { UnitId caster; SpellId spell; UnitId target; }

/// A spell reached a target, whether or not it did damage.
struct SpellLanded { UnitId caster; UnitId target; SpellId spell; Outcome outcome; ubyte comboPoints; bool triggered; }

/// The spell is none for an auto attack. Amount is what health lost.
align(8) struct Damaged
{
    UnitId source, target;
    SpellId spell;
    Schools schools;
    Outcome outcome;
    bool periodic;
    int amount, absorbed, overkill;
    Hand hand;              /// that struck, for an auto attack
}

struct AuraApplied { UnitId target; UnitId caster; SpellId spell; }

/// Diminishing returns left nothing of it.
struct AuraBlocked { UnitId target; UnitId caster; SpellId spell; }
enum AuraEnd : ubyte { expired, replaced, broken, removed, died }
struct AuraRemoved { UnitId target; UnitId caster; SpellId spell; AuraEnd reason; }
/// Amount is what the health bar gained.
struct Healed
{
    UnitId source, target;
    SpellId spell;
    int amount, tooMuch;
    Outcome outcome;
    bool periodic;
}

struct TalentGained { UnitId unit; TalentId talent; }
struct PowerGained { UnitId unit; Power power; int amount; }
struct ComboPointsChanged { UnitId unit; UnitId target; ubyte points; }
/// Somebody stepped on what a spell had left on the ground.
struct ZoneTaken { uint zone; UnitId by; }
struct UnitDied { UnitId unit; UnitId killer; }
struct MatchEnded { ubyte winner; bool draw; }

alias GameEvent = SumType!(CastStarted, CastDelayed, CastStopped, CastFailed, CastLaunched, SpellTriggered, SpellLanded, Damaged, AuraApplied,
    AuraBlocked, AuraRemoved, PowerGained, Healed, TalentGained, ComboPointsChanged, ZoneTaken, UnitDied, MatchEnded);

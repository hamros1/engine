module engine.server.results;

import engine.core.flags : Flags;
import engine.core.time : fromMs, Tick;
import engine.game.defs : Hand, SpellId;
import engine.game.rounds : isBreak;
import engine.game.events : AuraEnd, AuraRemoved, Damaged, GameEvent, Healed, Outcome, SpellLanded;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol : CombatHit, HitFlag, MatchPhase;
import engine.server.translate : fitting, msUntil, outcomeOf;
import std.algorithm : canFind;
import std.sumtype : match;

/// Why this aura is gone, from the events of the step.
package AuraEnd endOf(const GameEvent[] events, UnitId unit, SpellId spell, UnitId caster) @safe
{
    auto reason = AuraEnd.removed;
    foreach (ref event; events)
        event.match!(
            (const AuraRemoved gone) {
                if (gone.target == unit && gone.spell == spell && gone.caster == caster)
                    reason = gone.reason;
            },
            (const _) {},
        );
    return reason;
}

/// Of what hurt or healed: did something else set it off?
package bool wasTriggered(T)(const GameEvent[] events, const T hit) @safe
{
    return events.canFind!((ref event) => event.match!(
        (const SpellLanded landed) => landed.triggered && landed.caster == hit.source && landed.target == hit.target && landed.spell == hit.spell,
        (const _) => false));
}

package bool didDamage(const GameEvent[] events, const SpellLanded landed) @safe
{
    return events.canFind!((ref event) => event.match!(
        (const Damaged hit) => !hit.periodic && hit.source == landed.caster && hit.target == landed.target && hit.spell == landed.spell,
        (const Healed help) => !help.periodic && help.source == landed.caster && help.target == landed.target && help.spell == landed.spell,
        (const _) => false));
}

/// Of these three, source and target are what the listener calls them, and 0 whoever they cannot see.
package CombatHit damage(uint now, ushort source, ushort target, const Damaged hit, bool triggered) @safe
{
    Flags!HitFlag flags;
    if (hit.periodic)
        flags.add(HitFlag.periodic);
    if (hit.hand == Hand.off)
        flags.add(HitFlag.offHand);
    if (hit.spell && !hit.periodic && triggered)
        flags.add(HitFlag.triggered);
    return CombatHit(now, source, target, hit.spell.value, cast(ubyte) hit.schools.bits, outcomeOf(hit.outcome), flags,
        fitting!uint(hit.amount), fitting!uint(hit.absorbed), fitting!uint(hit.overkill));
}

/// Health that came back. What was too much stands where a hit has what went beyond death.
package CombatHit healing(const World world, uint now, ushort source, ushort target, const Healed help, bool triggered) @safe
{
    Flags!HitFlag flags;
    flags.add(HitFlag.heal);
    if (help.periodic)
        flags.add(HitFlag.periodic);
    else if (triggered)
        flags.add(HitFlag.triggered);
    return CombatHit(now, source, target, help.spell.value, cast(ubyte) world.rules.spell(help.spell).schools.bits,
        outcomeOf(help.outcome), flags, help.amount, 0, help.tooMuch);
}

/// A hit that did no damage.
package CombatHit hitWithout(const World world, uint now, ushort source, ushort target, SpellId spell, Outcome outcome, bool triggered) @safe
{
    Flags!HitFlag flags;
    if (triggered)
        flags.add(HitFlag.triggered);
    return CombatHit(now, source, target, spell.value, cast(ubyte) world.rules.spell(spell).schools.bits, outcomeOf(outcome), flags);
}

package MatchPhase phaseOf(const World world) @safe
{
    return world.ended ? MatchPhase.over : world.now.number && !isBreak(world) ? MatchPhase.running : MatchPhase.waiting;
}

/// 0 also when the mode has no end.
package ushort secondsLeft(const World world) @safe
{
    foreach (ref row; world.rules.tables.matchModes)
        if (row.id == world.mode && row.limitMs)
            return fitting!ushort((long(msUntil(Tick.init + fromMs(row.limitMs), world.now)) + 999) / 1000);
    return 0;
}

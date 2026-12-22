module engine.server.results;

import engine.core.flags : Flags;
import engine.core.time : fromMs, Tick;
import engine.game.defs : SpellId;
import engine.game.events : AuraEnd, AuraRemoved, Damaged, GameEvent, Outcome, SpellLanded;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol : CombatHit, HitFlag, MatchPhase;
import engine.server.translate : fitting, idOf, msUntil, outcomeOf;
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

package bool wasTriggered(const GameEvent[] events, const Damaged hit) @safe
{
    return events.canFind!((ref event) => event.match!(
        (const SpellLanded landed) => landed.triggered && landed.caster == hit.source && landed.target == hit.target && landed.spell == hit.spell,
        (const _) => false));
}

package bool didDamage(const GameEvent[] events, const SpellLanded landed) @safe
{
    return events.canFind!((ref event) => event.match!(
        (const Damaged hit) => !hit.periodic && hit.source == landed.caster && hit.target == landed.target && hit.spell == landed.spell,
        (const _) => false));
}

/// A hit that did no damage. The source is what the player may know of it.
package CombatHit hitWithout(const World world, ushort source, UnitId target, SpellId spell, Outcome outcome, bool triggered) @safe
{
    Flags!HitFlag flags;
    if (triggered)
        flags.add(HitFlag.triggered);
    return CombatHit(cast(uint) world.now.number, source, idOf(target), spell.value, cast(ubyte) world.rules.spell(spell).schools.bits, outcomeOf(outcome), flags);
}

package MatchPhase phaseOf(const World world) @safe
{
    return world.ended ? MatchPhase.over : world.now.number ? MatchPhase.running : MatchPhase.waiting;
}

/// 0 also when the mode has no end.
package ushort secondsLeft(const World world) @safe
{
    foreach (ref row; world.rules.tables.matchModes)
        if (row.id == world.mode && row.limitMs)
            return fitting!ushort((long(msUntil(Tick.init + fromMs(row.limitMs), world.now)) + 999) / 1000);
    return 0;
}

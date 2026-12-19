module engine.server.results;

import engine.game.defs : SpellId;
import engine.game.events : AuraEnd, AuraRemoved, Damaged, GameEvent, SpellLanded;
import engine.game.unit : UnitId;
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

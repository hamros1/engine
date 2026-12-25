/// What everybody hears of an event who sees the one it happens to. Audit 8, section 4.6, says who hears of what.
module engine.server.announcing;

import Event = engine.game.events;
import engine.game.events : AuraBlocked, CastLaunched, CastStopped, Damaged, GameEvent, Healed, Outcome, SpellLanded, SpellTriggered;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol : CastDelayed, CastEnd, CastEnded, CastStarted;
import engine.server.results;
import engine.server.translate : fitting;
import std.sumtype : match;

/// Hears what has happened in each step.
package interface Witness
{
    void follow(const GameEvent[] events) @safe;
}

@safe:

/// Known gives the number by which the listener knows a unit, and 0 for one whom they cannot see: nobody learns of anybody hidden. Now is on the listener's clock.
void announce(Voice)(const World world, const GameEvent[] events, const ref GameEvent event, uint now, scope ushort delegate(UnitId) @safe known, Voice send)
{
    event.match!(
        (const Event.CastStarted cast_) {
            if (const caster = known(cast_.caster))
                send(CastStarted(now, caster, cast_.spell.value, known(cast_.target), fitting!ushort(cast_.castMs)));
        },
        (const Event.CastDelayed cast_) {
            if (const caster = known(cast_.caster))
                send(CastDelayed(now, caster, fitting!ushort(cast_.ms)));
        },
        (const CastLaunched cast_) {
            if (const caster = known(cast_.caster))
                send(CastEnded(now, caster, cast_.spell.value, known(cast_.target), CastEnd.launched, 0));
        },
        (const SpellTriggered proc) {
            if (const caster = known(proc.caster))
                send(CastEnded(now, caster, proc.spell.value, known(proc.target), CastEnd.triggered, 0));
        },
        (const CastStopped cast_) {
            if (const caster = known(cast_.caster))
                send(CastEnded(now, caster, cast_.spell.value, 0, cast_.by == cast_.caster ? CastEnd.stopped : CastEnd.interrupted, known(cast_.by)));
        },
        (const Damaged hit) {
            if (const target = known(hit.target))
                send(damage(now, known(hit.source), target, hit, wasTriggered(events, hit)));
        },
        (const Healed help) {
            if (const target = known(help.target))
                send(healing(world, now, known(help.source), target, help, wasTriggered(events, help)));
        },
        (const SpellLanded landed) {
            const target = known(landed.target);
            if (target && !didDamage(events, landed))
                send(hitWithout(world, now, known(landed.caster), target, landed.spell, landed.outcome, landed.triggered));
        },
        (const AuraBlocked blocked) {
            if (const target = known(blocked.target))
                send(hitWithout(world, now, known(blocked.caster), target, blocked.spell, Outcome.immune, false));
        },
        (const _) {},                   // auras, power, health and points are compared instead
    );
}

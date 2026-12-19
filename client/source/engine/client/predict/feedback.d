/// What to show for a local cast while the server's answers and events arrive.
module engine.client.predict.feedback;

import engine.client.state : ClientState;
import engine.game.cast_ : mayQueue, timesOf, whyNot;
import engine.game.defs : SpellId;
import engine.game.events;
import engine.game.unit : UnitId;
import engine.game.world : World;
import wire = engine.protocol.messages;
import std.sumtype : match;

struct Feedback
{
    private SpellId aiming;
    private bool[uint] instant;
    private uint[uint] launched;            /// accepted instant motions awaiting CastEnded, by spell

    CastFailure press(ref ClientState client, World world, UnitId own, SpellId spell, UnitId target,
        ushort number, out wire.CastSpell message)
    {
        auto caster = world.unit(own);
        const reason = whyNot(world, caster, spell, target, false);
        // The target of combo points is not on the wire. Let the server check it.
        const unknownTarget = reason == CastFailure.needsComboPoints && caster.comboPoints;
        bool queued = mayQueue(world, caster, spell, reason);
        if (reason && !unknownTarget && !queued)
            return reason;
        // A wind-up can become instant. Predict which pose to start when the global
        // cooldown ends by this input, one step per input since the last snapshot.
        // Ordinary instant attacks keep their existing queue and strike timing.
        if (reason == CastFailure.globalCooldown && world.rules.spell(spell).castMs && client.world.own &&
            caster.globalCooldownEnds.number <= client.world.reported.at.number
                + client.world.own.state.lastInput - client.world.reported.lastInput)
        {
            caster.globalCooldownEnds = world.now;
            queued = whyNot(world, caster, spell, target, false) != CastFailure.none;
        }
        const times = timesOf(world, caster, world.rules.spell(spell));
        // The first bar can already be running while the server's reply is in flight.
        const waitForStart = queued || client.world.casts.shown.spell;
        message = client.press(spell, number, times.castMs, times.globalMs, waitForStart);
        if (!times.castMs && !waitForStart)
            instant[message.request] = true;
        return CastFailure.none;
    }

    bool predictInstant(uint request) const
    {
        return instant.get(request, false);
    }

    /// Only undo a motion that actually began on this request.
    bool refused(const ref wire.CastAnswer answer)
    {
        if (!instant.remove(answer.request))
            return false;
        if (answer.result != wire.CastResult.done)
            return true;
        ++launched[answer.spell];
        return false;
    }

    bool corrected(SpellId spell)
    {
        if (!launched.get(spell.value, 0))
            return false;
        --launched[spell.value];
        return true;
    }

    /// The launch of an accepted instant has already been shown once.
    bool predicted(UnitId own, const ref GameEvent event)
    {
        bool shown;
        event.match!(
            (const CastLaunched done) {
                if (done.caster == own)
                {
                    aiming = SpellId.init;
                    if (launched.get(done.spell.value, 0))
                    {
                        --launched[done.spell.value];
                        shown = true;
                    }
                }
            },
            (const CastStopped stop) { if (stop.caster == own) aiming = SpellId.init; },
            (const _) {},
        );
        return shown;
    }

    bool followCast(SpellId spell, out SpellId ended)
    {
        if (aiming == spell)
            return false;
        ended = aiming;
        aiming = spell;
        return true;
    }
}

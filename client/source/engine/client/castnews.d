/// What the server says about casts and blows that everybody sees. The answers to the player's own are in `standing`. Handlers of ClientState, which mixes them in.
module engine.client.castnews;

import engine.client.seen : SeenCast;
import engine.core.bytes : WireException;
import engine.core.time : fromMs, Tick;
import engine.game.defs : SpellId;
import engine.protocol;

/// A start among what else was heard in the same step.
struct Begun
{
    ushort caster;
    Tick began;
    size_t ends, hits;                 /// so many had been heard before it
}

package mixin template CastNews()
{
    @Handles(State.inArea) void on(in CastStarted m)
    {
        const at = heard(m.tick);
        if (m.elapsedMs > m.castMs)
            throw new WireException("cast duration exceeded");
        const start = at - fromMs(m.elapsedMs);
        auto running = &known(m.caster).casting;
        const end = start + fromMs(m.castMs);
        // A refresh can restore the target of an existing cast without a new answer.
        if (running.spell == m.spell && running.start == start && running.end == end)
        {
            running.target = m.target;
            return;
        }
        // Told again while it runs, it is still the same one
        const began = running.spell == m.spell && m.elapsedMs ? running.began : start;
        *running = SeenCast(m.spell, m.target, start, end, began);
        world.begun ~= Begun(m.caster, began, world.ended.length, world.hits.length);
        if (m.caster == world.area.you)
        {
            world.castRequest = takeAnswer(m.tick, m.spell);
            if (const request = world.casts.started(SpellId(m.spell), m.castMs, nowMs - m.elapsedMs))
                world.corrected[request] = SpellId(m.spell);
        }
    }

    @Handles(State.inArea) void on(in CastDelayed m)
    {
        heard(m.tick);
        auto running = &known(m.caster).casting;
        if (!running.spell)
            return;                         // no start in view
        running.start = running.start + fromMs(m.ms);
        running.end = running.end + fromMs(m.ms);
        if (m.caster == world.area.you)
            world.casts.delay(m.ms, nowMs);
    }

    @Handles(State.inArea) void on(in CastEnded m)
    {
        const at = heard(m.tick);
        world.ended ~= m;
        world.hitsBeforeEnd ~= world.hits.length;
        if (m.how == CastEnd.triggered)     // it ends no cast
        {
            world.endRequests ~= 0;
            return;
        }
        auto running = &known(m.caster).casting;
        if (m.how == CastEnd.launched && running.spell && running.spell != m.spell)     // beside a cast, which goes on. One that it breaks has ended before
        {
            const own = m.caster == world.area.you ? takeAnswer(m.tick, m.spell) : 0;
            if (own)
                world.casts.beside(own);
            world.endRequests ~= own;
            return;
        }
        uint request;
        if (m.caster == world.area.you)
        {
            const stopped = m.how != CastEnd.launched;
            request = stopped ? 0 : takeAnswer(m.tick, m.spell);
            if (!request && running.spell == m.spell)
                request = world.castRequest;
            world.castRequest = 0;
            if (stopped)
                world.globalEnds = at;
            world.casts.over(stopped, request);
        }
        world.endRequests ~= request;
        *running = SeenCast.init;
    }

    @Handles(State.inArea) void on(in CombatHit m)
    {
        heard(m.tick);
        world.hits ~= m;
    }
}

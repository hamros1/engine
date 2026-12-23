/// What the server says about the connection and to the player alone, not about the place. Handlers of ClientState, which mixes them in: the
/// dispatcher takes them from one struct.
module engine.client.standing;

import engine.core.time : fromMs, Tick, toMs;
import engine.game.defs : SpellId;
import engine.game.unit : Stored;
import engine.protocol;

package mixin template Standing()
{
    @Handles(State.newConnection) void on(in Welcome m)
    {
        welcome = m;
        state = State.loggedIn;
    }

    @Handles(State.loggedIn) void on(in Characters m)
    {
        characters = m.all.dup;
        isListed = true;
    }

    @Handles(State.loggedIn) void on(in CharacterAnswer m)
    {
        choice = m;
    }

    @Handles(State.newConnection) void on(in Refused m)
    {
        refusal = m;
        closed = true;
    }

    @Handles(State.afterLogin) void on(in Pong m)
    {
        pong = m;
        if (state == State.inArea && m.tick)
            heard(m.tick);
    }

    @Handles(State.all) void on(in Goodbye m)
    {
        goodbye = m;
        closed = true;
        world = Picture.init;
    }

    @Handles(State.inArea) void on(in CastAnswer m)
    {
        const at = heard(m.tick);
        world.answers ~= m;
        if (m.result == CastResult.done)
            world.accepted = m;
        else if (world.own)
            world.own.refused(m.request);
        cooldown(m.spell, at, m.cooldownMs);
        world.casts.answer(m.request, m.result == CastResult.done);
        globalCooldown(at, m.globalMs);
    }

    private uint takeAnswer(uint tick, uint spell)
    {
        const answer = world.accepted;
        if (answer.spell != spell || answer.tick != tick)
            return 0;
        world.accepted = CastAnswer.init;
        return answer.request;
    }

    @Handles(State.inArea) void on(in Cooldowns m)
    {
        const at = heard(m.tick);
        globalCooldown(at, m.globalMs);
        foreach (entry; m.list)
        {
            cooldown(entry.spell, at, entry.ms);
            if (entry.uses || entry.rechargeMs)
                world.uses[SpellId(entry.spell)] = Stored(entry.uses, entry.rechargeMs ? at + fromMs(entry.rechargeMs) : Tick.init);
        }
    }

    private void globalCooldown(Tick at, uint ms)
    {
        const end = at + fromMs(ms);
        if (end == world.globalEnds)
            return;                         // a late refusal cannot restart the same timer
        world.globalEnds = end;
        world.casts.global(toMs(end - world.latest), nowMs);
    }

    private void cooldown(uint spell, Tick at, uint ms)
    {
        if (ms)
            world.cooldowns[spell] = at + fromMs(ms);
        else
            world.cooldowns.remove(spell);
    }
}

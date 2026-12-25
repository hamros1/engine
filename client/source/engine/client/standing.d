/// What the server says about the connection and to the player alone, not about the place. Handlers of ClientState, which mixes them in: the
/// dispatcher takes them from one struct.
module engine.client.standing;

import engine.core.time : fromMs, Tick, toMs;
import engine.game.defs : SpellId;
import engine.game.unit : Stored;
import engine.protocol;
import std.sumtype : SumType;

/// Somebody has forged this for the player.
struct Gift { string from; DesignRow design; }

/// What stands in the chat: somebody's words, what became of a wish, how a duel came out, or a gift.
alias Heard = SumType!(Spoken, SocialNotice, DuelFlag, Gift);

package mixin template Standing()
{
    @Handles(State.inArea) void on(in Returning m)
    {
        heard(m.tick);
        world.returning = m;
    }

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

    @Handles(State.afterLogin) void on(in Spoken m)
    {
        said ~= Heard(Spoken(m.kind, m.unit, m.name.idup, m.words.idup));
    }

    @Handles(State.afterLogin) void on(in SocialNotice m)
    {
        if (m.result != SocialResult.forgedForYou)
            said ~= Heard(SocialNotice(m.result, m.name.idup));
        else if (const piece = goods.newestOf(m.name))      // now: before the next picture there may be another one
            said ~= Heard(Gift(piece.maker, piece.design));
    }

    @Handles(State.afterLogin) void on(in Question m) { together.ask(m); }
    @Handles(State.afterLogin) void on(in QuestionGone m) { together.end(m.number); }
    @Handles(State.afterLogin) void on(in PartyState m) { together.set(m); }
    @Handles(State.afterLogin) void on(in PartyNews m) { together.news = PartyNews(m.all.dup); }
    @Handles(State.afterLogin) void on(in SeekState m) { together.seeks = m; }
    @Handles(State.afterLogin) void on(in Ratings m) { together.rate(m.all, m.isResult); }

    @Handles(State.inArea) void on(in SeatNews m) { together.seat = m; }
    @Handles(State.afterLogin) void on(in Rewarded m) { rewards ~= m; }
    @Handles(State.afterLogin) void on(in MissionBook m) { book = m.all.dup; }
    @Handles(State.afterLogin) void on(in FormsKnown m) { deeds.own = copyOf(m); }
    @Handles(State.afterLogin) void on(in FirstWins m) { deeds.everybodys = copyOf(m); }
    @Handles(State.afterLogin) void on(in FormWon m) { deeds.won ~= FormWon(m.tupleof[0 .. $ - 2], m.vows.dup, m.gained.dup); }

    @Handles(State.afterLogin) void on(in Progress m) { levels.own = m; }
    @Handles(State.afterLogin) void on(in ExperienceGained m) { levels.gained ~= copyOf(m); }

    @Handles(State.inArea) void on(in Deeds m)
    {
        heard(m.tick);
        known(m.unit).shown = m;
    }

    @Handles(State.afterLogin) void on(in WholeKept m)
    {
        whole = WholeKept(m.failure, m.matches.dup, m.missions.dup);
        if (m.failure)              // the answer for the other ground may follow at once, and must not hide it
        {
            wholeRefusal = m.failure;
            wholeRefusals++;
        }
    }

    @Handles(State.afterLogin) void on(in Relations m)
    {
        others = null;
        foreach (ref one; m.all)
            others[one.name.idup] = Relation(one.name.idup, one.kind, one.isOnline, one.class_, one.map);
        isOthersNew = true;
    }

    @Handles(State.afterLogin) void on(in RelationChanged m)
    {
        others[m.one.name.idup] = Relation(m.one.name.idup, m.one.kind, m.one.isOnline, m.one.class_, m.one.map);
        if (m.one.kind == RelationKind.none)
            others.remove(m.one.name);
        isOthersNew = true;
    }

    private uint takeAnswer(uint tick, uint spell)
    {
        const answer = world.accepted;
        if (answer.spell != spell || answer.tick != tick)
            return 0;
        world.accepted = CastAnswer.init;
        return answer.request;
    }

    @Handles(State.inArea) void on(in LuckCount m)
    {
        heard(m.tick);
        world.luck = m.all.dup;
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

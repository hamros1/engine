/// One ordered connection. The app supplies the open link and elapsed local steps.
module engine.client.online;

import engine.client.camera : FollowCamera;
import engine.client.duelbars : tellDuel;
import engine.client.ending : CountDown;
import engine.client.errand : Errand;
import engine.client.input.controls : Controls;
import engine.client.targeting : Targeting;
import engine.client.view.fighter : bodyFor, Side;
import engine.client.hunted : tellHunted;
import engine.client.play : Notice, Play;
import engine.client.predict.feedback : Feedback;
import engine.client.social : Social;
import engine.client.state : ClientState;
import engine.client.view.matchview : MatchView;
import engine.core.bytes : ByteWriter;
import engine.core.time : ticksPerSecond;
import engine.game.collision : CollisionMap;
import engine.game.defs : ClassId, SpellId, TalentId;
import engine.game.events : CastFailed, GameEvent;
import engine.game.rules : isSteered, Rules;
import engine.game.step : StartAttack, StopAttack, UseSpell;
import engine.game.travel : airborneOf, displace, wayOf;
import engine.game.unit : Medium, UnitId;
import engine.uimodel.views : ScreenView, SeekView;
import engine.net : Connection, LinkState, NetChannel = Channel, Packet;
import engine.protocol;
import wire = engine.protocol.messages;
import std.conv : text;
import std.sumtype : match;

final class Online
{
    private Connection link;
    private ulong nextPing;
    private uint sequence;
    private uint choices;           /// requests about characters
    private Feedback feedback;
    private const(Side)[] outfits;
    private ulong localStep, waited;        /// steps since the login, and those of them before there was a fight
    private uint lastSample;
    private bool finished;
    private ubyte points;
    ClientState client;
    MatchView view;
    private bool entered, begun;
    private bool again;             /// into the match that is on the screen already: the next round of it
    private bool stays;             /// on the map that is on the screen already. There is nothing to load
    private AreaReady arrival;      /// not answered yet
    bool loads;                     /// the app calls arrived when it shows the place, and until then nobody plays
    private Social social;
    private Errand errand;
    private CountDown countDown;
    string stopped;

    /// The map that a number stands for is needed at once, the picture of it only for arrived.
    this(Connection link, const(ubyte)[] ticket, const Rules rules, const(CollisionMap) delegate(uint number) mapOf)
    {
        this.link = link;
        client = ClientState(null, rules.movement);
        client.mapOf = mapOf;
        view = new MatchView(rules, null);
        social = new Social(this);
        errand = new Errand(this);
        send(Hello(protocolHash, 1, ticket.dup));
        link.flush();
    }

    void send(T)(const T message)
    {
        ByteWriter writer;
        encode(writer, message);
        enum info = messageInfoFor!T;
        link.send(cast(NetChannel) info.channel, info.op, writer.bytes);
    }

    /// Into the world as this class. The server need not have said yet whom they have. Gives the number of the request.
    uint enter(ClassId class_)
    {
        send(wire.PlayCharacter(++choices, class_.value));
        link.flush();
        return choices;
    }

    /// The answer is in client.choice.
    uint create(string name, ClassId class_)
    {
        send(wire.CreateCharacter(++choices, name, class_.value));
        link.flush();
        return choices;
    }

    /// Before one goes into the world. The server says it back in client.characters.
    void swear(TalentId vow)
    {
        send(wire.ChooseTalent(vow.value));
        link.flush();
    }

    /// The server has put them somewhere.
    bool hasArea() const
    {
        return client.world.area.matchId != 0;
    }

    /// One step while there is no fight yet to show.
    void attend()
    {
        waited++;
        read(++localStep);
    }

    /// There is something to play with, and the fight has seen it. All of it can have come while one still attended.
    bool ready() const
    {
        return isTold && begun;
    }

    private bool isTold() const
    {
        return !stopped.length && client.world.own !is null;
    }

    bool playing() const
    {
        return ready && !arriving && client.world.match.phase != MatchPhase.over && !isStarting;
    }

    /// The match has not begun, or the next round. One looks around and chooses a target, and keys that are held count when it does. The server would hear no command.
    bool isStarting() const
    {
        return ready && !arriving && client.world.hasMatch && client.world.match.phase == MatchPhase.waiting;
    }

    /// The server tells everything anew for the next round or for another place on the same map, and the last picture stays until it is all there.
    bool goesOn() const
    {
        return stays && !ready && !stopped.length;
    }

    /// The number of the map that is to be loaded before anybody can play, or 0.
    uint arriving() const
    {
        return arrival.matchId ? client.world.area.map : 0;
    }

    /// The place is there. From now on the server listens.
    void arrived()
    {
        send(arrival);
        arrival = AreaReady.init;
    }

    /// The simulated transport can consume a packet without delivering one yet.
    private void read(ulong step)
    {
        client.beginStep(step);
        while (!client.closed)
        {
            Packet packet;
            const before = link.statistics.receivedPackets, match = client.world.area.matchId, map = client.world.area.map;
            if (!link.receive(packet))
            {
                if (before == link.statistics.receivedPackets)
                    break;
                continue;
            }
            const reply = client.read(packet.op, packet.body_);
            if (reply.matchId)
            {
                // A place that is still being loaded, or not shown yet, is not on the screen
                stays = client.world.area.map == map && !arrival.matchId && (!entered || stays);
                again = reply.matchId == match && stays && (!entered || again);
                arrival = reply;
                entered = true;
                if (!loads || stays)
                    arrived();
            }
        }
        if (client.closed || link.state == LinkState.closed)
        {
            stopped = client.refusal.reason ? text("refused: ", cast(RefusedReason) client.refusal.reason)
                : client.goodbye.reason == GoodbyeReason.noStorage ? "the server cannot save right now, try again later"
                : client.closed ? text("goodbye: ", client.goodbye.reason) : "connection closed";
            return;
        }
        if (client.isLost)
        {
            stopped = "the server does not answer";
            link.close();
            return;
        }
        if (client.welcome.session && step >= nextPing)
        {
            send(Ping(++sequence, cast(uint) client.nowMs));
            nextPing = step + ticksPerSecond;
        }
        link.flush();
    }

    void flush() { link.flush(); }

    void close()
    {
        if (!client.closed && link.state == LinkState.open)
            send(Goodbye(GoodbyeReason.leaving));
        link.close();
    }

    ulong retries() const { return link.statistics.resent; }

    /// A target choice precedes the commands that depend on it, on this same press.
    void give(Play play)
    {
        import engine.game.step : ChooseTalent, StopCasting;

        bool selected;
        auto commands = play.take(selected);
        if (!playing)                           // the server hears talents before a round, or they wait until it does. Nothing else is kept
        {
            foreach (ref command; commands)
                command.action.match!((const ChooseTalent choice) {
                    if (isStarting && client.world.match.round)
                        send(wire.ChooseTalent(choice.talent.value));
                    else
                        play.give(choice);
                }, (const _) {});
            return;
        }
        if (play.wantsSeek && social.maySeek)
            social.seek(!client.together.seeks.on);
        play.wantsSeek = false;
        social.speak(play, play.wantsTalk);
        play.wantsTalk = UnitId.init;
        if (selected)
            send(wire.SetTarget(view.number(play.targeting.target)));
        foreach (ref command; commands)
            command.action.match!(
                (const StartAttack action) => attack(action.target),
                (const StopAttack _) => attack(UnitId.init),
                (const StopCasting _) {
                    foreach (request; client.world.casts.cancellations())
                        send(wire.StopCasting(request));
                },
                (const UseSpell action) => use(play, action),
                (const ChooseTalent choice) => send(wire.ChooseTalent(choice.talent.value)),
                (const _) { assert(0); },
            );
    }

    private void attack(UnitId target)
    {
        view.attack(target);
        send(wire.SetAttack(view.number(target)));
    }

    private void use(Play play, const UseSpell action)
    {
        const spell = action.spell;
        wire.CastSpell message;
        bool predict;
        const winding = client.world.casts.shown.spell;         // on the screen, so this press can be a second thought about it
        const reason = feedback.press(client, play.world, play.own, spell, action.target,
            view.number(action.target), message, predict, play.actions.controls.pendingJump,
            play.actions.controls.pendingRelease,
            play.actions.controls.pendingRelease || play.actions.controls.sampledStop ? lastSample : 0, action.travelInput);
        if (reason)
        {
            const failed = GameEvent(CastFailed(play.own, spell, reason));
            play.presentation.failed(failed);
            play.describe(failed);
            return;
        }
        const way = wayOf(play.world, play.world.unit(play.own), spell, action.target);
        if (isSteered(way))
        {
            import engine.client.predict.snapshots : inputOf;
            message.travelInput = [inputOf(action.travelInput.buttons, action.travelInput.facing)];
        }
        message.again = action.again && winding == spell;
        send(message);
        if (predict)
            if (way)
            {
                auto caster = &play.world.unit(play.own);
                if (displace(play.world, caster.body_, *way, action.target, message.request, action.travelInput))
                    client.world.own.submit(caster.body_.travel, airborneOf(*way));
            }
        if (play.presentation.press(spell, action.target, predict ? message.request : 0))
            feedback.shown(message.request, spell);
        followCast(play);
        play.notices ~= Notice(message);
    }

    /// The bar, pose and loop all follow the same prediction.
    private void followCast(Play play)
    {
        const bar = client.world.casts.shown;
        const spell = bar.spell;
        play.presentation.visuals.predict(spell, cast(float) bar.filled(client.nowMs));
        SpellId stopped;
        if (!feedback.followCast(spell, stopped))
            return;
        play.presentation.followCast(stopped, spell);
    }

    void begin(const(Side)[] sides)
    {
        outfits = sides;
    }

    /// Animation time can be capped, but beginStep counts even a pause. Do not
    /// send a burst of old inputs after the server has already guessed them.
    bool read(Play play)
    {
        const until = waited + cast(ulong) play.elapsedSteps;
        if (until > localStep + ticksPerSecond / 4)
            localStep = until - 1;
        while (localStep < until && !stopped.length)
        {
            read(++localStep);
            if (!isTold)
            {
                play.presentation.speaker.hush();
                continue;
            }
            if (client.isQuiet)
                play.presentation.hud.error("The server does not answer");
            if (entered)
                play.notices ~= Notice(client.world.area);
            return begun = true;
        }
        return false;
    }

    /// Apply this step's input and answers before showing the corresponding events.
    void advance(Play play)
    {
        auto picture = &client.world;
        if (entered)
            view.map = client.mapOf(picture.area.map);
        const changed = view.arrange(*picture);
        if (entered)
        {
            if (!again)
                play.actions.controls = Controls.init;
            play.actions.controls.restart(picture.own.state.body_.facing);
            feedback = Feedback.init;
            countDown = CountDown.init;
            lastSample = 0;
            finished = false;
            points = 0;
        }
        const before = picture.own.state.body_;
        if (playing)
        {
            play.actions.controls.pass(1.0f / ticksPerSecond, picture.own.state.body_.medium == Medium.air);
            if (!picture.own.state.mayTurn)
                play.actions.controls.facing = picture.own.state.body_.facing;
            const grounded = picture.own.state.body_.medium == Medium.ground;
            auto sample = client.move(play.actions.controls.take, play.actions.controls.facing);
            lastSample = grounded && picture.own.state.body_.medium == Medium.ground ? sample.newest : 0;
            send(sample);
        }
        else if (isStarting)
        {
            play.actions.controls.pass(1.0f / ticksPerSecond, false);
            play.actions.controls.take();           // a jump is not kept
            picture.own.rest();
        }
        const serverTime = picture.clock.tick(localStep);
        view.update(*picture, serverTime);
        play.world = view.world;
        if (entered || changed)
            arrange(play, changed);
        if (countDown.show(client.world.match, client.nowMs, play.presentation))
            play.changed();                         // the server has not heard of the target yet
        foreach (ref unit; play.world.units)
        {
            auto travel = &play.presentation.travel(unit.id);
            if (unit.id == play.own)
                travel.grounded(before, unit.body_);
            else
                travel.estimated(picture.units[view.number(unit.id)].track, serverTime, localStep);
        }
        play.presentation.wears.length = play.world.units.length;
        foreach (i, ref wears; play.presentation.wears)
            wears = picture.units[view.number(UnitId(cast(uint) i + 1))].looks;
        play.presentation.flight = picture.own.currentFlight;
        entered = false;
        if (playing || isStarting)
            play.click();
        if (playing || isStarting && client.world.match.round)
            give(play);
        if (points != play.world.unit(play.own).comboPoints)
        {
            // Vitals reports the count but not which target owns it.
            points = play.world.unit(play.own).comboPoints;
            play.notices ~= Notice(points);
        }
        foreach (ref answer; client.world.answers)
        {
            play.notices ~= Notice(answer);
            const accepted = answer.result == wire.CastResult.done;
            if (!feedback.wasWrong(answer.request, SpellId(answer.spell), accepted))
                continue;
            play.presentation.refused(answer.request);
            // It is another spell there, and that one carries nobody.
            if (accepted && !play.world.rules.displacement(SpellId(answer.spell)))
                client.world.own.refused(answer.request);
        }
        foreach (request, spell; client.world.corrected)
            if (feedback.wasWrong(request, spell, false))
                play.presentation.refused(request);
    }

    /// The chat goes on whether they play or a match is over.
    void converse(Play play)
    {
        if (!ready || arriving)
            return;
        social.converse(play);
        errand.follow(play);
    }

    /// How many motions were shown that the server has not spoken about yet.
    size_t unconfirmed() const { return feedback.unconfirmed; }

    void hearServer(Play play)
    {
        foreach (i, ref event; play.world.events)
        {
            const request = view.launchRequests.get(i, 0);
            play.presentation.heard(event, feedback.predicted(play.own, event, request), request);
            play.describe(event);
        }
        followCast(play);
        if (play.world.ended && !finished)
        {
            finished = true;
            play.notices ~= Notice(client.world.match);
        }
    }

    /// Somebody came or left, or a match begins. Whoever stays goes on with what they do.
    private void arrange(Play play, bool changed)
    {
        play.own = view.own;
        const(Side)[] sides;
        foreach (ref unit; play.world.units)
            sides ~= bodyFor(outfits, unit.class_, client.world.units[view.number(unit.id)].looks);
        if (!entered)
        {
            const moves = view.moves;
            const selected = play.targeting.target, focus = play.targeting.focus;
            play.targeting.renumber(moves);
            if (selected && !play.targeting.target)
                play.presentation.hud.targetChanged();
            if (focus && !play.targeting.focus)
                play.presentation.focused();
            play.presentation.arrange(play.own, sides, moves);
        }
        else
        {
            play.presentation.speaker.hush();
            play.presentation.hud.clearFeedback();
            if (changed)                        // in the next round of a match they are still the same, and otherwise nobody is
            {
                const moves = view.moves;
                play.targeting.renumber(moves);
            }
            play.presentation.hud.targetChanged();
            play.presentation.focused();
            play.presentation.begin(play.world, play.own, sides);
            if (!again)
                play.actions.controls.camera = FollowCamera(sides[play.own.value - 1].fighter.eyes, play.world.rules.movement.bodyHeight);
            play.fillBar(sides[play.own.value - 1].bar);
        }
    }

    ScreenView screen(Play play)
    {
        auto all = play.macroUse.screen((const ref abilities, targets) => play.presentation.models.connected(play.world, play.own, play.targeting.target,
            play.targeting.focus, abilities, play.actions.plates, view.names, client.world.casts.shown, client.nowMs, targets));
        all.seek = SeekView(social.maySeek, client.together.seeks.on, client.together.seeks.together);
        all.question = social.questionOf(play);
        if (!client.world.hasMatch)             // in a match everybody on one's own side has a frame
            all.friends = social.partyOf(play);
        all.player.leads = !client.world.hasMatch && social.leads;
        all.talk = social.talkOf(play);
        all.goals = errand.goalsOf(play);
        all.paper = errand.paperOf(play);
        tellHunted(all, client.world, view);
        tellDuel(all, client.world, view);
        if (social.maySeek)
            all.names = social.namesOf(play, all.talk.unit);
        return all;
    }
}

/// One ordered connection. The app supplies the open link and elapsed local steps.
module engine.client.online;

import engine.client.camera : FollowCamera;
import engine.client.input.controls : Controls;
import engine.client.targeting : Targeting;
import engine.client.view.fighter : Side;
import engine.client.play : Notice, Play;
import engine.client.predict.feedback : Feedback;
import engine.client.state : ClientState;
import engine.client.view.matchview : MatchView;
import engine.core.bytes : ByteWriter;
import engine.core.time : ticksPerSecond;
import engine.game.collision : CollisionMap;
import engine.game.defs : ClassId, SpellId;
import engine.game.events : CastFailed, GameEvent;
import engine.game.people : mayTalk, TalkId;
import engine.game.rules : isSteered, Rules;
import engine.game.space : distance;
import engine.game.step : StartAttack, StopAttack, UseSpell;
import engine.game.unit : Medium, UnitId;
import engine.uimodel.views : NameView, ScreenView, SeekView, TalkView;
import engine.net : Connection, LinkState, NetChannel = Channel, Packet;
import engine.protocol;
import wire = engine.protocol.messages;
import engine.client.banner : Mood;
import std.algorithm : max;
import std.conv : text;
import std.math : ceil;
import std.sumtype : match;

final class Online
{
    private Connection link;
    private ulong nextPing;
    private uint sequence;
    private Feedback feedback;
    private Side[ClassId] outfits;
    private ulong localStep;
    private uint lastSample;
    private bool finished;
    private ubyte points;
    ClientState client;
    MatchView view;
    private bool entered;
    private AreaReady arrival;      /// not answered yet
    bool loads;                     /// the app calls arrived when it shows the place, and until then nobody plays
    private bool seeks_;
    private double counts;          /// since when, on the client's clock. Not a number while nothing counts down
    private uint counted;           /// the last number that was said
    string stopped;

    /// The map that a number stands for is needed at once, the picture of it only for arrived.
    this(Connection link, string ticket, const Rules rules, const(CollisionMap) delegate(uint number) mapOf)
    {
        this.link = link;
        client = ClientState(null, rules.movement);
        client.mapOf = mapOf;
        view = new MatchView(rules, null);
        send(Hello(protocolHash, 1, (cast(const(ubyte)[]) ticket).dup));
        link.flush();
    }

    void send(T)(const T message)
    {
        ByteWriter writer;
        encode(writer, message);
        enum info = messageInfoFor!T;
        link.send(cast(NetChannel) info.channel, info.op, writer.bytes);
    }

    bool ready() const
    {
        return !stopped.length && client.world.own !is null;
    }

    bool playing() const
    {
        return ready && !arriving && client.world.match.phase != MatchPhase.over && !isStarting;
    }

    /// The match has not begun. One looks around and chooses a target, and keys that are held count when it does. The server would hear no command.
    bool isStarting() const
    {
        return ready && !arriving && client.world.hasMatch && client.world.match.phase == MatchPhase.waiting;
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

    /// Whether one can look for a match here, and whether the player does.
    bool maySeek() const
    {
        return playing && !client.world.hasMatch;
    }

    bool seeks() const
    {
        return seeks_;
    }

    void seek(bool on)
    in (maySeek)
    {
        seeks_ = on;
        send(SeekMatch(on));
    }

    /// The simulated transport can consume a packet without delivering one yet.
    private void read(ulong step)
    {
        client.beginStep(step);
        while (!client.closed)
        {
            Packet packet;
            const before = link.statistics.receivedPackets;
            if (!link.receive(packet))
            {
                if (before == link.statistics.receivedPackets)
                    break;
                continue;
            }
            const reply = client.read(packet.op, packet.body_);
            if (reply.matchId)
            {
                arrival = reply;
                entered = true;
                seeks_ = false;
                if (!loads)
                    arrived();
            }
        }
        if (client.closed || link.state == LinkState.closed)
        {
            stopped = client.refusal.reason ? text("refused: ", cast(RefusedReason) client.refusal.reason)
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
        if (!playing)                           // talents wait until it has begun, and nothing else does
        {
            foreach (ref command; commands)
                command.action.match!((const ChooseTalent choice) => play.give(choice), (const _) {});
            return;
        }
        if (play.wantsSeek && maySeek)
            seek(!seeks);
        play.wantsSeek = false;
        speak(play, play.wantsTalk);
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

    /// To somebody whom nobody plays. The order is that of the client's HandleOnRightClick: first the distance, then the question.
    private void speak(Play play, UnitId target)
    {
        const number = view.number(target);
        if (!number || client.world.units[number].kind != wire.UnitKind.creature || !play.world.unit(play.own).alive)
            return;
        if (mayTalk(play.world, play.world.unit(play.own), play.world.unit(target)))
            send(wire.Talk(number));
        else
            play.presentation.hud.error("You are too far away");
    }

    /// Until the player closes it, goes away or dies, or whoever spoke does.
    private TalkView talkOf(Play play)
    {
        auto said = &client.world.talk;
        auto closed = &play.presentation.hud.talk.closed;
        if (said.talk)
        {
            const who = view.local(said.unit);
            if (*closed || !who || !mayTalk(play.world, play.world.unit(play.own), play.world.unit(who)))
                *said = wire.TalkPage.init;
        }
        *closed = false;
        if (!said.talk)
            return TalkView.init;
        return TalkView(client.world.units[said.unit].name, play.presentation.looks.textOf(TalkId(said.talk)), view.local(said.unit).value, said.tick);
    }

    /// Of everybody within 30 yards, ours, but whoever speaks.
    private NameView[] namesOf(Play play, uint speaker)
    {
        NameView[] names;
        foreach (id, ref unit; client.world.units)
        {
            const who = view.local(id);
            if (who && who != play.own && who.value != speaker && distance(play.world.unit(play.own), play.world.unit(who)) <= 30)
                names ~= NameView(who.value, unit.name, unit.kind == wire.UnitKind.creature);
        }
        return names;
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
        if (isSteered(play.world.rules.displacement(spell)))
        {
            import engine.client.predict.snapshots : inputOf;
            message.travelInput = [inputOf(action.travelInput.buttons, action.travelInput.facing)];
        }
        message.again = action.again && winding == spell;
        send(message);
        if (predict)
            if (auto effect = play.world.rules.displacement(spell))
            {
                import engine.game.travel : displace;
                auto caster = &play.world.unit(play.own);
                if (displace(play.world, caster.body_, *effect, action.target, message.request, action.travelInput))
                    client.world.own.submit(caster.body_.travel);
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
        foreach (side; sides)
            outfits[side.class_] = side;
    }

    /// Animation time can be capped, but beginStep counts even a pause. Do not
    /// send a burst of old inputs after the server has already guessed them.
    bool read(Play play)
    {
        const until = cast(ulong) play.elapsedSteps;
        if (until > localStep + ticksPerSecond / 4)
            localStep = until - 1;
        while (localStep < until && !stopped.length)
        {
            read(++localStep);
            if (!ready)
            {
                play.presentation.speaker.hush();
                continue;
            }
            if (client.isQuiet)
                play.presentation.hud.error("The server does not answer");
            if (entered)
                play.notices ~= Notice(client.world.area);
            return true;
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
            play.actions.controls = Controls.init;
            play.actions.controls.facing = picture.own.state.body_.facing;
            feedback = Feedback.init;
            counts = double.nan;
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
        }
        const serverTime = picture.clock.tick(localStep);
        view.update(*picture, serverTime);
        play.world = view.world;
        if (entered || changed)
            arrange(play);
        countDown(play);
        foreach (ref unit; play.world.units)
        {
            auto travel = &play.presentation.travel(unit.id);
            if (unit.id == play.own)
                travel.grounded(before, unit.body_);
            else
                travel.estimated(picture.units[view.number(unit.id)].track, serverTime, localStep);
        }
        play.presentation.flight = picture.own.currentFlight;
        entered = false;
        if (playing || isStarting)
            play.click();
        if (playing)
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

    /// Three, two, one, and then the server lets everybody go.
    private void countDown(Play play)
    {
        const match = &client.world.match;
        if (match.startsInMs && counts != counts)
        {
            counts = client.nowMs;
            counted = uint.max;
        }
        if (counts != counts)
            return;
        if (match.phase != MatchPhase.waiting)
        {
            if (match.phase == MatchPhase.running)
            {
                play.presentation.hud.banner.say("FIGHT!", Mood.fight);
                play.changed();                     // the server has not heard of the target yet
            }
            counts = double.nan;
            return;
        }
        const left = cast(uint) ceil(max(1, match.startsInMs - (client.nowMs - counts)) / 1000);
        if (left < counted)
            play.presentation.hud.banner.say(text(counted = left), Mood.count);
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
    private void arrange(Play play)
    {
        play.own = view.own;
        Side[] sides;
        foreach (ref unit; play.world.units)
            sides ~= outfits[unit.class_];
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
            play.targeting = Targeting.init;
            play.presentation.hud.targetChanged();
            play.presentation.focused();
            play.presentation.begin(play.world, play.own, sides);
            play.actions.controls.camera = FollowCamera(sides[play.own.value - 1].fighter.eyes, play.world.rules.movement.bodyHeight);
            play.fillBar(sides[play.own.value - 1].bar);
        }
    }

    ScreenView screen(Play play)
    {
        auto all = play.macroUse.screen((const ref abilities, targets) => play.presentation.models.connected(play.world, play.own, play.targeting.target,
            play.targeting.focus, abilities, play.actions.plates, view.names, client.world.casts.shown, client.nowMs, targets));
        all.seek = SeekView(maySeek, seeks);
        all.talk = talkOf(play);
        if (maySeek)
            all.names = namesOf(play, all.talk.unit);
        return all;
    }
}

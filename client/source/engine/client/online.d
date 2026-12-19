/// One ordered connection. The app supplies the open link and elapsed local steps.
module engine.client.online;

import engine.client.play : Notice, Play;
import engine.client.predict.feedback : Feedback;
import engine.client.state : ClientState;
import engine.client.view.matchview : MatchView;
import engine.core.bytes : ByteWriter;
import engine.core.time : ticksPerSecond;
import engine.game.collision : CollisionMap;
import engine.game.defs : SpellId;
import engine.game.events : CastFailed, GameEvent;
import engine.game.rules : Rules;
import engine.game.step : StartAttack, StopAttack, UseSpell;
import engine.game.unit : UnitId;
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
    Feedback feedback;
    ClientState client;
    MatchView view;
    bool entered;
    string stopped;

    this(Connection link, string ticket, const Rules rules, const CollisionMap map)
    {
        this.link = link;
        client = ClientState(map, rules.movement);
        view = new MatchView(rules, map);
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
        return ready && client.world.match.phase != MatchPhase.over;
    }

    /// The simulated transport can consume a packet without delivering one yet.
    void read(ulong step)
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
                send(reply);
                entered = true;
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
        import engine.game.step : StopCasting;

        bool selected;
        auto commands = play.take(selected);
        if (selected)
            send(wire.SetTarget(view.number(play.targeting.target)));
        foreach (ref command; commands)
            command.action.match!(
                (const StartAttack action) => attack(action.target),
                (const StopAttack _) => attack(UnitId.init),
                (const StopCasting _) => send(wire.StopCasting(client.world.casts.shown.requestNumber)),
                (const UseSpell action) => use(play, action.spell),
                (const _) { assert(0); },
            );
    }

    private void attack(UnitId target)
    {
        view.attack(target);
        send(wire.SetAttack(view.number(target)));
    }

    private void use(Play play, SpellId spell)
    {
        wire.CastSpell message;
        const reason = feedback.press(client, play.world, play.own, spell, play.targeting.target, view.number(play.targeting.target), message);
        if (reason)
        {
            const failed = GameEvent(CastFailed(play.own, spell, reason));
            play.presentation.failed(failed);
            play.describe(failed);
            return;
        }
        send(message);
        play.presentation.press(spell, feedback.predictInstant(message.request) ? message.request : 0);
        followCast(play);
        play.notices ~= Notice(message);
    }

    /// The bar, pose and loop all follow the same prediction.
    void followCast(Play play)
    {
        const spell = client.world.casts.shown.spell;
        SpellId stopped;
        if (!feedback.followCast(spell, stopped))
            return;
        play.presentation.followCast(stopped, spell);
    }
}

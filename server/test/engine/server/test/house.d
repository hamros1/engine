/// A whole server for tests, with guests who speak to it in bytes.
module engine.server.test.house;

import engine.core.bytes : ByteWriter;
import engine.core.math : Vec3;
import engine.game.defs : ClassId;
import engine.game.rules : Rules;
import engine.game.unit : Body;
import engine.net : Connection, LinkSimulation, LinkState, memoryPair, NetChannel = Channel, Packet, simulate;
import engine.protocol;
import engine.server.areamaker : AreaMaker, Character;
import engine.server.arearows : AreaPlan;
import engine.server.computers : Opponent;
import engine.server.gate;
import engine.server.people : PersonPlan;
import engine.server.test.support;
import engine.server.whereabouts;
import std.math : PI;

/// A server and its clients, with a clock that the test moves.
struct House
{
    Gate gate;
    Whereabouts matches;
    double now = 0;
    private double*[] clocks;
    ClassId[ulong] chosen;          /// instead of mage for odd accounts and rogue for even ones

    /// Without a yard everybody goes straight to a match.
    static House open(GateRules rules = GateRules.init, bool yard = false, const(PersonPlan)[] people = null, bool countdown = false,
        const Opponent[] opponents = null)
    {
        House house;
        house.gate = new Gate(rules, (const(ubyte)[] ticket) =>
            ticket.length == 1 ? Admission(true, ticket[0]) : Admission(false, 0, RefusedReason.oldTicket));
        auto chosen = house.chosen = new ClassId[ulong];
        auto tables = withoutLuck;
        auto rows = areaRows;
        if (!countdown)
            rows.kinds[0].startMs = 0;      // it begins at once
        const plan = AreaPlan(rows.areas[0], rows.kinds[0], flatGround, [Body(Vec3(0, 0, 0), 0), Body(Vec3(20, 0, 0), PI)]);
        const quiet = AreaPlan(rows.areas[1], rows.kinds[1], flatGround, [Body(Vec3(0, 0, 0), 0), Body(Vec3(5, 0, 0), 0)], people);
        house.matches = new Whereabouts(new AreaMaker(new Rules(tables), 8, yard ? [plan, quiet] : [plan], 1, opponents), account => Character(account % 2 ? "Erna" : "Bo", chosen.get(account, account % 2 ? mage : rogue), 80));
        return house;
    }

    /// Slow: a tenth of a second each way, and one packet in fifty lost.
    Guest connect(bool slow = false)
    {
        auto pair = memoryPair;
        gate.connected(pair.server);
        // a clock of its own, since this struct may move
        auto time = new double;
        *time = now;
        clocks ~= time;
        return Guest(slow ? simulate(pair.client, LinkSimulation(100, 0, 2, 100), 40 + clocks.length, () => *time) : pair.client);
    }

    Guest login(ubyte account, bool slow = false)
    {
        auto guest = connect(slow);
        guest.send(Hello(protocolHash, 1, [account]));
        return guest;
    }

    /// These read in every step, as a client does.
    void run(double seconds, Guest*[] between...)
    {
        foreach (_; 0 .. cast(int)(seconds * 60 + 0.5))
        {
            now += 1 / 60.0;
            foreach (clock; clocks)
                *clock = now;
            foreach (guest; between)
                guest.read();
            matches.step(gate, gate.poll(now, &matches.tickOf), now);
            gate.flush();
        }
    }
}

struct Guest
{
    Connection link;
    ushort[] ops;
    Packet last;
    EnterArea area;                 /// the last one
    MatchState match;               /// the same
    bool loads;                     /// does not say that it has the place
    SpawnUnit[ushort] units;        /// that are known there
    TalkPage[] pages;               /// all that was said
    size_t places;                  /// how many others the last snapshot had

    void send(T)(const T message)
    {
        ByteWriter writer;
        encode(writer, message);
        link.send(cast(NetChannel) messageInfoFor!T.channel, messageInfoFor!T.op, writer.bytes);
        link.flush();
    }

    void sendRaw(ushort op, const(ubyte)[] body_)
    {
        link.send(NetChannel.reliable, op, body_);
        link.flush();
    }

    void read()
    {
        Packet packet;
        for (;;)
        {
            // a slow line can take a packet without giving one yet
            const before = link.statistics.receivedPackets;
            if (!link.receive(packet))
            {
                if (before == link.statistics.receivedPackets)
                    break;
                continue;
            }
            if (packet.op == Opcode.enterArea)
            {
                area = decode!EnterArea(packet.body_);
                units = null;
                match = MatchState.init;
                if (!loads)
                    send(AreaReady(area.matchId));
            }
            if (packet.op == Opcode.matchState)
                match = decode!MatchState(packet.body_);
            if (packet.op == Opcode.talkPage)
                pages ~= decode!TalkPage(packet.body_);
            if (packet.op == Opcode.spawnUnit)
                units[decode!SpawnUnit(packet.body_).unit] = decode!SpawnUnit(packet.body_);
            if (packet.op == Opcode.removeUnit)
                units.remove(decode!RemoveUnit(packet.body_).unit);
            if (packet.op == Opcode.snapshot)
                places = decode!Snapshot(packet.body_).movers.length;
            ops ~= packet.op;
            last = packet;
        }
        link.flush();
    }

    size_t got(ushort op) const
    {
        import std.algorithm : count;

        return ops.count(op);
    }

    /// The last message, which must be of this kind.
    T final_(T)()
    {
        read();
        assert(last.op == messageInfoFor!T.op);
        return decode!T(last.body_);
    }
}

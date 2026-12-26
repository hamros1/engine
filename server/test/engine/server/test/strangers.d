/// Many who come at once, and those who are inside already.
module engine.server.test.strangers;

import engine.net : Connection, LinkState, LinkStatistics, memoryPair, NetChannel = Channel, Packet, ServerConnection;
import engine.protocol;
import engine.core.bytes : ByteWriter;
import engine.server.gate;
import std.algorithm : filter;
import std.range : walkLength;

private void say(T)(Connection link, const T message)
{
    ByteWriter writer;
    encode(writer, message);
    link.send(cast(NetChannel) messageInfoFor!T.channel, messageInfoFor!T.op, writer.bytes);
    link.flush();
}

private size_t heard(Connection link, ushort op)
{
    size_t many;
    Packet packet;
    while (link.receive(packet))
        many += packet.op == op;
    return many;
}

unittest // time for three strangers in a step: seven who come together are in after three steps, and whoever is inside is answered in each of them
{
    double time = 0;            // each look at the clock is a millisecond later: until is 1 + 3, and it is 2, 3 and 4 after the first, second and third stranger
    auto gate = new Gate(GateRules.init, (const(ubyte)[] ticket) => Admission(true, ticket[0]), () => time += 0.001);
    Connection come(ubyte account)
    {
        auto pair = memoryPair;
        gate.connected(pair.server);
        pair.client.say(Hello(protocolHash, 1, [account]));
        return pair.client;
    }
    size_t arrived(double now)
    {
        const many = gate.poll(now, null).filter!(event => event.kind == FromGate.Kind.arrived).walkLength;
        gate.flush();
        return many;
    }
    auto inside = come(1);
    assert(arrived(0) == 1 && inside.heard(Opcode.welcome) == 1);
    Connection[] others;
    foreach (ubyte account; 2 .. 9)
        others ~= come(account);
    foreach (step, many; [3, 3, 1, 0])
    {
        inside.say(Ping(cast(uint) step, 0));
        assert(arrived(0.1 + step * 0.1) == many);
        assert(inside.heard(Opcode.pong) == 1);
    }
    foreach (other; others)
        assert(other.heard(Opcode.welcome) == 1);
}

unittest // of a hundred who say nothing none is forgotten: all are sent away after 5 s, though few have a turn in a step
{
    double time = 0;
    auto gate = new Gate(GateRules.init, (const(ubyte)[] ticket) => Admission.init, () => time += 0.001);
    foreach (_; 0 .. 100)
        gate.connected(memoryPair.server);
    gate.poll(4.9, null);
    assert(gate.count == 100);
    gate.poll(5.1, null);               // told
    gate.poll(6.2, null);               // and a second later gone
    assert(gate.count == 0);
}

private final class From : ServerConnection
{
    private ServerConnection link;
    private string place;

    this(string place)
    {
        link = memoryPair.server;
        this.place = place;
    }

    override void send(NetChannel channel, ushort op, scope const(ubyte)[] body_) { link.send(channel, op, body_); }
    override void flush() { link.flush(); }
    override bool receive(out Packet packet) { return link.receive(packet); }
    override LinkState state() const { return link.state; }
    override LinkStatistics statistics() const { return link.statistics; }
    override void close() { link.close(); }
    override void accept() { link.accept(); }
    override string address() const { return place; }
}

unittest // twenty from one place, and the twenty-first is closed. Another place still gets in, and so does the first when one has gone
{
    auto gate = new Gate(GateRules.init, (const(ubyte)[] ticket) => Admission.init);
    auto first = new From("100.64.0.2");
    gate.connected(first);
    foreach (_; 1 .. 20)
        gate.connected(new From("100.64.0.2"));
    auto late = new From("100.64.0.2");
    gate.connected(late);
    assert(gate.count == 20 && late.state == LinkState.closed);
    gate.connected(new From("100.64.0.3"));
    assert(gate.count == 21);
    first.close();
    gate.poll(0, null);
    gate.connected(new From("100.64.0.2"));
    assert(gate.count == 21);
}

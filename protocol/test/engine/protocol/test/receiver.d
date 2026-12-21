module engine.protocol.test.receiver;

import engine.core.bytes : ByteWriter, WireException;
import engine.core.random : Random;
import engine.protocol;
import std.exception : assertThrown, collectException;

private struct Receiver(Direction side, ushort omit = 0, bool duplicate = false, bool wrongState = false)
{
    Opcode seen;
    uint handled;

    static foreach (T; Messages)
        static if ((messageInfoFor!T.direction & side) && messageInfoFor!T.op != omit)
            mixin("@Handles(wrongState ? State.all : messageInfoFor!" ~ T.stringof ~ ".states)
                void receive(in " ~ T.stringof ~ " message)
                {
                    seen = messageInfoFor!" ~ T.stringof ~ ".op;
                    ++handled;
                }");

    static if (duplicate)
    {
        @Handles(State.inArea)
        void anotherCast(in CastSpell message) {}
    }
}

private alias Server = Receiver!(Direction.toServer);
private alias Client = Receiver!(Direction.toClient);
private alias ToGate = Dispatcher!(Direction.toServer, Server);
private alias ToGameClient = Dispatcher!(Direction.toClient, Client);

unittest
{
    static assert(!__traits(compiles, Dispatcher!(Direction.toServer, Receiver!(Direction.toServer, Opcode.hello)).sizeof));
    static assert(!__traits(compiles, Dispatcher!(Direction.toClient, Receiver!(Direction.toClient, Opcode.welcome)).sizeof));
    static assert(!__traits(compiles, Dispatcher!(Direction.toServer, Receiver!(Direction.toServer, 0, true)).sizeof));
    static assert(!__traits(compiles, Dispatcher!(Direction.toServer, Receiver!(Direction.toServer, 0, false, true)).sizeof));
}

unittest // Both sides, including a bidirectional message.
{
    Server server;
    Client client;
    ToGate.dispatch(server, State.inArea, Opcode.castSpell,
        [1, 0, 0, 0, 116, 0, 0, 0, 22, 0, 3, 0, 0, 0, 0, 0, 0, 0, 0]);
    assert(server.seen == Opcode.castSpell);
    ToGameClient.dispatch(client, State.newConnection, Opcode.welcome,
        [11, 0, 0, 0, 12, 0, 0, 0, 60, 20]);
    assert(client.seen == Opcode.welcome);
    ToGate.dispatch(server, State.newConnection, Opcode.goodbye, [1]);
    ToGameClient.dispatch(client, State.inArea, Opcode.goodbye, [2]);
    assert(server.seen == Opcode.goodbye && client.seen == Opcode.goodbye);
    assert(server.handled == 2 && client.handled == 2);
}

unittest // A valid opcode with a malformed body is first refused for the wrong session state.
{
    Server server;
    auto wrong = collectException!WireException(ToGate.dispatch(server, State.loggedIn, Opcode.castSpell, []));
    assert(wrong && wrong.msg == "opcode in the wrong session state");
    assertThrown!WireException(ToGate.dispatch(server, State.inArea, Opcode.castSpell, []));
    assertThrown!WireException(ToGate.dispatch(server, State.inArea, Opcode.welcome, []));
    assertThrown!WireException(ToGate.dispatch(server, State.all, Opcode.goodbye, [1]));
    assertThrown!WireException(ToGate.dispatch(server, State.inArea, Opcode.castSpell,
        [1, 0, 0, 0, 116, 0, 0, 0, 22, 0, 3, 0, 0, 0]));
    // Previous body without a count, truncated input and two inputs.
    ubyte[] previous = [1, 0, 0, 0, 116, 0, 0, 0, 22, 0, 3, 0, 0, 0, 0, 0, 0, 0];
    foreach (body_; [previous, previous ~ cast(ubyte) 1, previous ~ cast(ubyte) 2])
        assertThrown!WireException(ToGate.dispatch(server, State.inArea, Opcode.castSpell, body_));
    assert(server.handled == 0);

    auto random = Random(19);
    foreach (attempt; 0 .. 2_000)
    {
        const op = cast(ushort)(Opcode.max + 1 + random.below(ushort.max - Opcode.max));
        assertThrown!WireException(ToGate.dispatch(server, State.inArea, op, []));
    }
    assertThrown!WireException(ToGate.dispatch(server, State.inArea, 0, []));
    assert(server.handled == 0);
}

unittest // An old Hello reads only the hash. The current schema applies once the hash matches.
{
    Server server;
    ByteWriter writer;
    writer.put(protocolHash ^ 1UL);
    ubyte[300] oldTail;
    writer.raw(oldTail);
    assert(ToGate.dispatch(server, State.newConnection, Opcode.hello, writer.bytes) == DispatchResult.wrongProtocol);
    assert(server.handled == 0);
    assertThrown!WireException(ToGate.dispatch(server, State.loggedIn, Opcode.hello, writer.bytes));

    writer.clear();
    writer.put(protocolHash);
    assertThrown!WireException(ToGate.dispatch(server, State.newConnection, Opcode.hello, writer.bytes));
    writer.raw(oldTail);
    assertThrown!WireException(ToGate.dispatch(server, State.newConnection, Opcode.hello, writer.bytes));
    writer.clear();
    const hello = Hello(protocolHash, 1, [ubyte(2)]);
    encode(writer, hello);
    assert(ToGate.dispatch(server, State.newConnection, Opcode.hello, writer.bytes) == DispatchResult.handled);
    assert(server.seen == Opcode.hello && server.handled == 1);
}

@safe pure unittest // Gate metadata is available without a handler or a body.
{
    const hello = messageInfo(1);
    assert(hello.direction == Direction.toServer && hello.channel == Channel.reliable);
    assert(hello.states == State.newConnection && hello.perSecond == 1 && hello.secret);
    const snapshot = messageInfo(16);
    assert(snapshot.direction == Direction.toClient && snapshot.channel == Channel.unreliable);
    assert(snapshot.states == State.inArea && snapshot.perSecond == 0 && snapshot.maxBodyBytes == 1_146);
    const jump = messageInfo(27);
    assert(jump.direction == Direction.toClient && jump.channel == Channel.reliable);
    assert(jump.states == State.inArea && jump.maxBodyBytes == 17);
    assert(messageInfo(6).direction == Direction.both);
    assert(checkIncoming(Direction.toClient, State.inArea, Opcode.enterArea, 30).op == Opcode.enterArea);
    assert(checkIncoming(Direction.toServer, State.newConnection, Opcode.hello, 510).maxBodyBytes == 270);
    assertThrown!WireException(checkIncoming(Direction.toServer, State.newConnection, Opcode.hello, 511));
    assertThrown!WireException(checkIncoming(Direction.toClient, State.inArea, Opcode.snapshot, 1_147));
}

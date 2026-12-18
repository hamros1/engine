/// The gate's message table and the layout hash sent in Hello.
module engine.protocol.catalog;

import engine.core.bytes : WireException;
import engine.core.hash : stableHash;
import engine.protocol.messages : Messages;
import engine.protocol.schema : AllowedIn, bodySize, Channel, Direction, maxHelloBodyBytes, OnChannel, Opcode, Rate,
    Secret, State, ToClient, ToServer, wireLayout;
import std.conv : text;
import std.traits : EnumMembers, getUDAs, hasUDA;

struct MessageInfo
{
    Opcode op;
    Direction direction;
    Channel channel;
    State states;
    ubyte perSecond;        /// Declared client rate. Zero for server-only messages.
    ushort maxBodyBytes;
    bool secret;
}

enum messageInfoFor(T) = describe!T();

private MessageInfo describe(T)() pure @safe
{
    alias Server = getUDAs!(T, ToServer);
    alias Client = getUDAs!(T, ToClient);
    alias Channels = getUDAs!(T, OnChannel);
    alias States = getUDAs!(T, AllowedIn);
    alias Rates = getUDAs!(T, Rate);

    static assert(Server.length <= 1 && Client.length <= 1 && Server.length + Client.length > 0,
        T.stringof ~ " needs a direction and opcode");
    static assert(Channels.length == 1 && States.length == 1, T.stringof ~ " needs a channel and states");
    static assert(States[0].states != 0 && !(States[0].states & ~State.all), T.stringof ~ " has invalid states");
    static assert(Rates.length == Server.length, T.stringof ~ " needs one @Rate if sent by a client");

    enum channel = Channels[0].channel;
    enum maxSize = bodySize!T.max;
    static if (Server.length)
        enum opcode = Server[0].op;
    else
        enum opcode = Client[0].op;
    static assert(maxSize <= ushort.max - 2, T.stringof ~ " body does not fit a frame length");
    static assert(channel != Channel.unreliable || maxSize <= 1_148, T.stringof ~ " exceeds the unreliable body limit");
    static assert(opcode != Opcode.hello || maxSize <= maxHelloBodyBytes, "Hello exceeds the pre-login body limit");

    MessageInfo info;
    info.op = opcode;
    static if (Server.length)
    {
        static assert(Rates[0].perSecond > 0, T.stringof ~ " needs a positive client rate");
        info.direction = Direction.toServer;
        info.perSecond = Rates[0].perSecond;
    }
    static if (Client.length)
    {
        static if (Server.length)
        {
            static assert(Server[0].op == Client[0].op, T.stringof ~ " must use the same opcode both ways");
            info.direction = Direction.both;
        }
        else
            info.direction = Direction.toClient;
    }
    info.channel = channel;
    info.states = States[0].states;
    info.maxBodyBytes = cast(ushort) maxSize;
    info.secret = hasUDA!(T, Secret);
    return info;
}

private immutable MessageInfo[Opcode.max + 1] table = buildTable();

private MessageInfo[Opcode.max + 1] buildTable() pure @safe
{
    MessageInfo[Opcode.max + 1] result;
    static foreach (T; Messages)
    {{
        enum info = messageInfoFor!T;
        assert(result[info.op].direction == 0, "duplicate opcode");
        result[info.op] = info;
    }}
    foreach (op; EnumMembers!Opcode)
        assert(result[op].direction != 0, "opcode without a message");
    return result;
}

/// Inspect the declared channel, state, rate and maximum size without decoding a body.
MessageInfo messageInfo(ushort op) pure @safe
{
    if (op >= table.length || table[op].direction == 0)
        throw new WireException("unknown opcode");
    return table[op];
}

/// The receiver and its current state are checked before the body's length or contents.
/// A new Hello is bounded by the handshake limit until its protocol hash has been read.
MessageInfo checkIncoming(Direction direction, State state, ushort op, size_t bodyLength) pure @safe
{
    const info = messageInfo(op);
    if ((direction != Direction.toServer && direction != Direction.toClient) || !(info.direction & direction))
        throw new WireException("opcode in the wrong direction");
    if ((state != State.newConnection && state != State.loggedIn && state != State.inArea) || !(info.states & state))
        throw new WireException("opcode in the wrong session state");
    const limit = info.op == Opcode.hello ? maxHelloBodyBytes : info.maxBodyBytes;
    if (bodyLength > limit)
        throw new WireException("body over the message limit");
    return info;
}

/// This hash is for the gate connection. An auth protocol has its own message set and hash.
enum ulong protocolHash = gateHash();

private ulong gateHash() pure @safe
{
    ulong hash = stableHash("gate");
    static foreach (T; Messages)
    {{
        enum info = messageInfoFor!T;
        hash = stableHash(text(cast(ushort) info.op, ":", cast(ubyte) info.direction, ":", wireLayout!T), hash);
    }}
    return hash;
}

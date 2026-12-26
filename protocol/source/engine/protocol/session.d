/// The connection itself: who comes in, who is turned away, and whether the other side still answers.
module engine.protocol.session;

import engine.core.table : MaxLength;
import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, Rate, Secret, State, ToClient, ToServer;

enum RefusedReason : ubyte
{
    wrongProtocol = 1, badTicket = 2, oldTicket = 3, full = 4, banned = 5, closing = 6,
}

enum GoodbyeReason : ubyte
{
    leaving = 1, closing = 2, replaced = 3, tooFast = 4, badMessage = 5, silent = 6, noStorage = 7,
}

@ToServer(Opcode.hello) @OnChannel(Channel.reliable) @AllowedIn(State.newConnection) @Rate(1) @Secret
struct Hello
{
    ulong protocol;
    uint build;         /// The number of the rows that both sides must have alike.
    @MaxLength(256) ubyte[] ticket;
}

@ToClient(Opcode.refused) @OnChannel(Channel.reliable) @AllowedIn(State.newConnection)
struct Refused
{
    ubyte reason;       /// Old clients must be able to read new reasons.
    ushort retrySeconds;
}

@ToClient(Opcode.welcome) @OnChannel(Channel.reliable) @AllowedIn(State.newConnection)
struct Welcome
{
    uint session, tick;
    ubyte tickRate;
}

@ToServer(Opcode.ping) @OnChannel(Channel.unreliable) @AllowedIn(State.afterLogin) @Rate(4)
struct Ping
{
    uint sequence, clientTime;
}

@ToClient(Opcode.pong) @OnChannel(Channel.unreliable) @AllowedIn(State.afterLogin)
struct Pong
{
    uint sequence, clientTime, tick;
}

@ToServer(Opcode.goodbye) @ToClient(Opcode.goodbye) @OnChannel(Channel.reliable) @AllowedIn(State.all) @Rate(1)
struct Goodbye
{
    GoodbyeReason reason;
}

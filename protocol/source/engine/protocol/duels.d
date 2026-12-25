/// Duels: challenging somebody, and what whoever looks on hears besides the messages of their own place.
module engine.protocol.duels;

import engine.core.table : MaxLength;
import engine.protocol.movement : Mover;
import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, Rate, State, ToClient, ToServer;

/// Two who fight in the middle of a place are in one of their own. Whoever looks on hears of them in the same messages as of anybody else, by numbers from here
/// on. No place has so many units of its own. They can be looked at, and nothing that one does reaches them.
enum ushort watchedFrom = 1000;

/// Likewise for what lies on the ground. Those numbers only grow, as long as the place is there.
enum uint watchedZones = 0x8000_0000;

bool isWatched(ushort unit) pure nothrow @nogc @safe
{
    return unit > watchedFrom;
}

/// To a duel, by name.
@ToServer(Opcode.challenge) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(4)
struct Challenge
{
    @MaxLength(48) string name;
}

/// Where the two are. Snapshot says it of everybody else, and carries much that is only for its receiver.
@ToClient(Opcode.watchedMoves) @OnChannel(Channel.unreliable) @AllowedIn(State.inArea)
struct WatchedMoves
{
    uint tick;                          /// by the clock of the place where people meet, which goes on while a duel counts down and when it is over
    @MaxLength(64) Mover[] movers;
}

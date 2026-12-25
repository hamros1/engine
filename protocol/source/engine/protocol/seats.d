/// Leaving a match in which one's seat goes on without oneself, and coming back to it.
module engine.protocol.seats;

import engine.core.table : MaxLength;
import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, Rate, State, ToClient, ToServer;

/// mayLeave: LeaveArea is answered with a question here. kept: the seat that one has left can be taken again.
enum SeatState : ubyte { none, mayLeave, kept }

/// Whenever it changes. The number is that of the match.
@ToClient(Opcode.seatNews) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct SeatNews
{
    SeatState state;
    uint matchId;
}

/// Somebody else plays this unit from now on. It is the same one, whatever anybody was doing with it.
@ToClient(Opcode.renamed) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct Renamed
{
    uint tick;
    ushort unit;
    @MaxLength(24) string name;
}

/// Back to this match, as the unit is now.
@ToServer(Opcode.takeSeat) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(2)
struct TakeSeat
{
    uint matchId;
}

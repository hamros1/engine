/// Leaving a match in which one's seat goes on without oneself, and coming back to it.
module engine.protocol.seats;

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

/// Back to this match, as the unit is now.
@ToServer(Opcode.takeSeat) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(2)
struct TakeSeat
{
    uint matchId;
}

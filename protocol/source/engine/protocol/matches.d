/// Matches: looking for one, and how it stands.
module engine.protocol.matches;

import engine.core.table : MaxLength;
import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, Rate, State, ToClient, ToServer;

/// The player wants a match, or no longer does. In a place where nobody can win.
@ToServer(Opcode.seekMatch) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(4)
struct SeekMatch
{
    bool on;
}

enum MatchPhase : ubyte { waiting = 1, running = 2, over = 3 }

@ToClient(Opcode.matchState) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct MatchState
{
    uint tick;
    MatchPhase phase;
    ushort secondsLeft;
    ubyte winner;       /// 255 means nobody.
    @MaxLength(10) ushort[] deaths;
    ushort startsInMs;  /// while it counts down before it begins, or before a round. Not in the pause after a round
    ubyte round;        /// which one, from 1. 0: it has none
    @MaxLength(10) ubyte[] won;     /// rounds, by side
    uint begins;        /// the tick from which this round counts
}

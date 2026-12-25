/// Matches: looking for one, how it stands, and how strong somebody is where they play for a rating.
module engine.protocol.matches;

import engine.core.table : MaxLength;
import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, Rate, State, ToClient, ToServer;

/// The player wants a match, or no longer does. In a place where nobody can win.
@ToServer(Opcode.seekMatch) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(4)
struct SeekMatch
{
    bool on;
    uint mode;          /// how one wins there
    ubyte size;         /// people on a side. The server says which there are of both
    bool rated;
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

struct RatingRow
{
    ubyte size;                         /// people on a side
    ushort rating, before;              /// now, and before the match that this news is about. The same where it is about none
    uint played, won;                   /// matches for this rating
}

/// The player's own. All of them after the login, if there are any, and then the one of each rated match, once that is saved.
@ToClient(Opcode.ratings) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct Ratings
{
    bool isResult;                      /// of a match that has just ended, also when the number is the same
    @MaxLength(10) RatingRow[] all;
}

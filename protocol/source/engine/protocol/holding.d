/// A place to hold, and coming back to life there.
module engine.protocol.holding;

import engine.core.table : MaxLength;
import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, Rate, State, ToClient, ToServer;

/// Whose the place is, whose the bar is and how full, and how much each side has of what wins the round. Told when it has changed, and the bar no more than five
/// times a second. 255 is no side.
@ToClient(Opcode.pointState) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct PointState
{
    uint tick;
    float[3] at;                        /// its middle
    ubyte holder, taker;
    ubyte bar;                          /// 255 is full
    @MaxLength(10) ubyte[] percent;     /// by side
}

/// The receiver's own: when they come back and as whom, both 0 while they live, and whether they may be another class now. In the pause after a round the
/// time is 0 too: the dead come back with everybody.
@ToClient(Opcode.returning) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct Returning
{
    uint tick;
    ushort ms;
    uint class_;
    bool mayChange;
}

/// Counts where the fallen come back: at once at one's own start, and while dead from then on.
@ToServer(Opcode.chooseClass) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(4)
struct ChooseClass
{
    uint class_;
}

/// As SeekMatch, but only for a match in this mode.
@ToServer(Opcode.seekMode) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(2)
struct SeekMode
{
    uint mode;
    bool on;
}

/// Duels around a flag, where the two stand.
module engine.protocol.flags;

import engine.core.table : MaxLength;
import engine.protocol.duels : watchedFrom, watchedZones;
import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, Rate, State, ToClient, ToServer;

/// Whoever fights at a flag sees the others around them too, by numbers from here on. Those of other duels have the numbers between watchedFrom and this.
enum ushort crowdFrom = 2000;

/// Each duel has so many numbers of its own, for units and for what lies on the ground.
enum ushort watchedEach = 10;
enum uint zonesEach = 0x0100_0000;

bool isCrowd(ushort unit) pure nothrow @nogc @safe
{
    return unit > crowdFrom;
}

enum FlagState : ubyte { standing = 1, fallen = 2, gone = 3 }

/// Why it fell. Even: nobody has won.
enum DuelEnd : ubyte { none = 0, defeated = 1, fled = 2, even = 3 }

struct DuelSide
{
    @MaxLength(24) string name;
    uint class_;
}

/// Sent when it changes, and to whoever comes while it stands. Whose: who asked and who was asked, or once it is decided who won and who lost.
@ToClient(Opcode.duelFlag) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct DuelFlag
{
    uint number;
    FlagState state;
    DuelEnd end;
    bool yours;                         /// the listener fights at it
    float[3] position;
    ushort facing;                      /// the way it falls
    @MaxLength(2) DuelSide[] sides;
}

/// The listener is too far from their flag and has so long to come back. 0: they are back.
@ToClient(Opcode.duelBorder) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct DuelBorder
{
    ushort leftMs;
}

/// Whoever is asked says no with it, whoever asks takes it back, and whoever fights at a flag has lost. WoW's word.
@ToServer(Opcode.forfeit) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(2)
struct Forfeit {}

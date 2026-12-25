/// People and things: what one can answer them, what they say unasked, who has a mission, what the player has taken and done, and what one can use.
module engine.protocol.world;

import engine.core.table : MaxLength;
import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, Rate, State, ToClient, ToServer;

/// One of the answers of the last TalkPage. The server asks once more whether it may be given.
@ToServer(Opcode.chooseOption) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(4)
struct ChooseOption
{
    ushort unit;
    uint talk, option;
}

/// Somebody says something of their own accord, to everybody who sees them or to this player alone. The client has the words.
@ToClient(Opcode.personActs) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct PersonActs
{
    uint tick;
    ushort unit;
    uint talk;
}

struct BookRow
{
    uint mission;
    bool taken;             /// said yes to, and not done since
    uint times;             /// won
}

/// Every mission that the player has taken or done, whole, after they come and whenever it changes.
@ToClient(Opcode.missionBook) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct MissionBook
{
    @MaxLength(64) BookRow[] all;
}

enum MarkKind : ubyte { again = 1, first = 2 }

struct MarkRow
{
    ushort unit;
    uint object;            /// or on this thing, and then the unit is 0
    MarkKind kind;
}

/// Who here has a mission for this player, whole, whenever it changes.
@ToClient(Opcode.marks) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct Marks
{
    @MaxLength(32) MarkRow[] all;
}

/// To use a thing that stands near, or to read what is on it. If that takes a spell it is a cast like any other, and is answered like one.
@ToServer(Opcode.useObject) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(4)
struct UseObject
{
    uint object;            /// its number in `objects`
    uint request;           /// counted with those of CastSpell. 0 where no spell is needed
}

struct ObjectRow
{
    uint object;
    bool used;
    bool closed;            /// a mission needs it, but not now
    float[3] position;
    ushort facing;
}

/// Everything here that one can use and how it stands, whole, after EnterArea and whenever something changes. An area without any never says so.
@ToClient(Opcode.objectState) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct ObjectState
{
    uint tick;
    @MaxLength(32) ObjectRow[] all;
}

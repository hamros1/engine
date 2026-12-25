/// How far the luck of somebody has counted who counts instead of rolling dice. Told to them alone. docs/PLANS.md, section 55.
module engine.protocol.luck;

import engine.core.table : MaxLength;
import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, State, ToClient;

enum ubyte mostCounts = 16;

struct Counted
{
    uint spell;             /// that comes when the count is full
    ushort count, latest;
}

/// Everything that counts now. What is not in it has not begun.
@ToClient(Opcode.luckCount) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct LuckCount
{
    uint tick;
    @MaxLength(mostCounts) Counted[] all;
}

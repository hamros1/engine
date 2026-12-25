/// Speaking to somebody whom nobody plays. What one answers is in `world`.
module engine.protocol.talks;

import engine.core.table : MaxLength;
import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, Rate, State, ToClient, ToServer;

/// To somebody who stands near and is not played by anybody.
@ToServer(Opcode.talk) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(4)
struct Talk
{
    ushort unit;
}

/// What they say, by its number in `talks`. The client has the words.
@ToClient(Opcode.talkPage) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct TalkPage
{
    uint tick;
    ushort unit;
    uint object;                        /// it is written on this thing, and then the unit is 0
    uint talk;
    @MaxLength(4) uint[] options;       /// what one can answer, by its number in `talk_options`. ChooseOption says which
}

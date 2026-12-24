/// Speaking to somebody whom nobody plays. The answer to what they offer is in `errands`.
module engine.protocol.talks;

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
    uint talk;
    uint offers;                        /// a mission, or 0. Then AnswerTalk says whether they want it
}

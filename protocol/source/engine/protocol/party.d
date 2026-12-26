/// Players who stay together, one way of asking somebody something, and looking for a match with them.
module engine.protocol.party;

import engine.core.table : MaxLength;
import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, Rate, State, ToClient, ToServer;

/// WoW's MAX_GROUP_SIZE. What is allowed at the moment is a row.
enum largestParty = 5;

enum PartyAct : ubyte { invite = 1, leave = 2, remove = 3, lead = 4 }

/// What somebody is asked: into a party, along on a mission, whether they go on with one or home, to a duel, whether they are ready for a match, whether they are
/// sure that they leave one, or that they end it, since nobody else is there, or whether they want what somebody would forge for them: see ForgeOffer.
enum QuestionKind : ubyte { party = 1, journey = 2, onwards = 3, duel = 4, match = 5, leaveMatch = 6, endMatch = 7, forge = 8 }

/// Name: of the other one, for everything but leave.
@ToServer(Opcode.partyWish) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(4)
struct PartyWish
{
    PartyAct act;
    @MaxLength(48) string name;
}

@ToServer(Opcode.answer) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(4)
struct AnswerQuestion
{
    uint question;
    bool yes;
}

@ToClient(Opcode.question) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct Question
{
    uint number;
    QuestionKind kind;
    @MaxLength(24) string from;
    ubyte seconds;                      /// left to answer
    uint mission;                       /// which one it is about, or 0
    ubyte form;                         /// and in which form, or 0 if it has no others
}

/// Answered, too late, or nobody asks any more.
@ToClient(Opcode.questionGone) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct QuestionGone
{
    uint number;
}

struct PartyMember
{
    @MaxLength(24) string name;
    uint class_;
    bool isHere;                        /// has a connection
}

/// Whenever it changes. Without members there is no party. You and leader count from 0.
@ToClient(Opcode.partyState) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct PartyState
{
    ubyte you, leader;
    @MaxLength(largestParty) PartyMember[] members;
}

/// Unit: in the listener's own area, or 0. Health counts to 255. Map 0: on the way.
struct MemberNews
{
    ubyte member;
    uint map;
    ushort unit;
    ubyte health;
    bool dead;
}

/// Of the others who are here, once a second.
@ToClient(Opcode.partyNews) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct PartyNews
{
    @MaxLength(largestParty) MemberNews[] all;
}

/// Whether a match is looked for, with how many of the party, and which one. Asked: one is ready and waits for so many to enter, and ready of them have. 0: none is.
@ToClient(Opcode.seekState) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct SeekState
{
    bool on;
    ubyte together;
    uint mode;
    ubyte size;
    bool rated;
    ubyte ready, asked;
}

/// What players say to each other, and whom they know. Everybody is called by their name, which is unique.
module engine.protocol.social;

import engine.core.table : MaxLength;
import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, Rate, State, ToClient, ToServer;

/// In bytes. WoW's.
enum longestLine = 255;

enum SpeakKind : ubyte { say = 1, yell = 2, whisper = 3, party = 4 }

/// Told: the listener's own whisper, on its way to this player.
enum SpokenKind : ubyte { say = 1, yell = 2, whisper = 3, told = 4, party = 5 }

/// Asked: they have not answered yet. Asks: they wait for an answer.
enum RelationKind : ubyte { none = 0, friend = 1, asked = 2, asks = 3, ignored = 4 }

/// Ask also accepts, and part also declines or takes back.
enum Wish : ubyte { ask = 1, part = 2, ignore = 3, unignore = 4 }

/// What somebody is told of it, with a name. The words are the client's.
enum SocialResult : ubyte
{
    asked = 1, asks = 2, friend = 3, parted = 4, ignored = 5, unignored = 6, online = 7, offline = 8, reported = 9,
    notFound = 10, yourself = 11, alreadyFriend = 12, alreadyAsked = 13, alreadyIgnored = 14, full = 15, theirsFull = 16, youIgnore = 17, ignoresYou = 18,
    notKnown = 19, notPlaying = 20, dead = 21, silenced = 22, nothingHeard = 23, cannotSave = 24,
    invited = 25, invitedBy = 26, declined = 27, joined = 28, left = 29, disbanded = 30, leads = 31, partyFull = 32, inParty = 33, notLeader = 34,
    noParty = 35, notMember = 36, saidNo = 37, removed = 38, memberAway = 39,
    askedParty = 40, journeyOff = 41,
    challenged = 42, tooFar = 43, noRing = 44, ringTaken = 45, isAsked = 46, duelOff = 47, wonDuel = 48, evenDuel = 49,
    noSuchMatch = 50, partyTooLarge = 51, matchOff = 52, searchOver = 53, unanswered = 54,
    flagTaken = 55, isHidden = 56, forgedFor = 57, lacksRoom = 58, lacksMaterial = 59,
    pieceGone = 60,
    forgeDeclined = 61, forgeBusy = 62, forgeTooFar = 63, forgeYourself = 64, forgedForYou = 65,
}

/// The letters that every font of ours is made with: ASCII and Latin-1.
bool isPrinted(dchar letter) pure nothrow @nogc @safe
{
    return letter >= 0x20 && letter <= 0x7E || letter > 0xA0 && letter <= 0xFF && letter != 0xAD;
}

/// As it is passed on: a question mark for a letter that no font has, no letter that cannot be seen, no space at the ends and no two together. As WoW, which refuses control signs and collapses spaces.
string tidyLine(string typed) @safe
{
    import std.uni : isControl, isFormat, isWhite;

    string line;
    bool gap;
    foreach (dchar letter; typed)
    {
        if (isWhite(letter))
            gap = true;
        else if (!isControl(letter) && !isFormat(letter))
        {
            if (gap && line.length)
                line ~= ' ';
            gap = false;
            line ~= isPrinted(letter) ? letter : '?';
        }
    }
    return line;
}

@safe unittest
{
    enum dchar turned = 0x202E, narrow = 0x200B;        // text that runs backwards, and a space without width
    string sly = "a";
    sly ~= turned;
    sly ~= "b\0c";
    sly ~= narrow;
    enum dchar smile = 0x1F600;
    string merry = "ß ";
    merry ~= smile;
    assert(tidyLine(merry) == "ß ?");
    assert(tidyLine("  hej   på\tdig\n") == "hej på dig" && tidyLine(" \r\n") == "" && tidyLine(sly) == "abc");
}

/// To: only for a whisper.
@ToServer(Opcode.speak) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(10)
struct Speak
{
    SpeakKind kind;
    @MaxLength(48) string to;
    @MaxLength(longestLine) string words;
}

/// Unit: who says it, 0 for a whisper and in a party. A client may not see them.
@ToClient(Opcode.spoken) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct Spoken
{
    SpokenKind kind;
    ushort unit;
    @MaxLength(24) string name;
    @MaxLength(longestLine) string words;
}

@ToServer(Opcode.relate) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(4)
struct Relate
{
    Wish wish;
    @MaxLength(48) string name;
}

@ToServer(Opcode.report) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(2)
struct Report
{
    @MaxLength(48) string name;
}

/// Where a friend is and as what, or 0 when they are not there. Of nobody else it is told.
struct Relation
{
    @MaxLength(24) string name;
    RelationKind kind;
    bool isOnline;
    uint class_, map;                   /// map 0: on the way
}

/// All of them, when one comes into the world. Whoever knows nobody is not sent it.
@ToClient(Opcode.relations) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct Relations
{
    @MaxLength(255) Relation[] all;
}

/// None: no longer in the list.
@ToClient(Opcode.relationChanged) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct RelationChanged
{
    Relation one;
}

@ToClient(Opcode.socialNotice) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct SocialNotice
{
    SocialResult result;
    @MaxLength(24) string name;
}

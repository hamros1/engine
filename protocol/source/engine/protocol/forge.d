/// Forging a piece of one's own: the wishes, and what one may forge with. What came of a wish is an ItemAnswer, and a friend is asked with a Question.
/// PLANS.md, section 65.
module engine.protocol.forge;

import engine.core.table : MaxLength;
import engine.protocol.names : isLetter;
import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, Rate, State, ToClient, ToServer;
import std.meta : AliasSeq;

/// The most forged pieces that somebody can be told of. How many they may have is in forge_rules.
enum ubyte mostForged = 32;

/// All that one chooses, by number. Sign: 0 is none.
struct DesignRow
{
    uint shape, material, cloth, edge, sign;
    @MaxLength(48) string name;
}

/// What is special about a forged piece among one's Belongings. Black: it has not been worn yet.
struct ForgedRow
{
    ulong id;
    DesignRow design;
    @MaxLength(24) string maker;
    bool isBlack;
}

/// Near somebody who forges. Whoever asks for this and the next three more than twice a second is only told so: see ItemResult.tooFast.
@ToServer(Opcode.forge) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(10)
struct Forge
{
    uint request;
    DesignRow design;
}

/// The same piece with other choices. Its shape stays.
@ToServer(Opcode.remake) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(10)
struct Remake
{
    uint request;
    ulong id;
    DesignRow design;
}

@ToServer(Opcode.melt) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(10)
struct Melt
{
    uint request;
    ulong id;
}

/// For somebody else who stands there too, and has to say yes. The answer to the request says only that they were asked, or why not.
@ToServer(Opcode.offerForge) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(10)
struct OfferForge
{
    uint request;
    @MaxLength(48) string name;
    DesignRow design;
}

/// The materials that one knows, when one comes into the world and whenever there are more.
@ToClient(Opcode.forgeKnown) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct ForgeKnown
{
    @MaxLength(255) uint[] materials;
}

/// What the question with this number is about. It comes just before the question.
@ToClient(Opcode.forgeOffer) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct ForgeOffer
{
    uint question;
    DesignRow design;
}

alias ForgeMessages = AliasSeq!(Forge, Remake, Melt, OfferForge, ForgeKnown, ForgeOffer);

/// What a forged piece may be called: the letters of names of characters, with single spaces between words. Asked by the client first, and by the server in any case.
bool isPieceName(string name, uint fewestLetters, uint longest) pure @safe
{
    import std.utf : byDchar;

    uint letters, all;
    dchar before = ' ', second = ' ';
    foreach (letter; name.byDchar)
    {
        if (letter == ' ' ? before == ' ' : !letter.isLetter || letter == before && letter == second)
            return false;
        letters += letter != ' ';
        all++;
        second = before;
        before = letter;
    }
    return before != ' ' && letters >= fewestLetters && all <= longest;
}

unittest
{
    foreach (good; ["Öga", "Night Rain", "The Coat of a Quiet Wolf", "all small"])     // the third has 24 with its spaces
        assert(good.isPieceName(3, 24), good);
    foreach (bad; ["", "Ab", "A b", "The Coat of a Quiet Wolfs", " Rain", "Rain ", "Night  Rain", "Rain1", "Ra\nin", "Raaain", "Дождь"])
        assert(!bad.isPieceName(3, 24), bad);
}

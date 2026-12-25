/// Attributes and compile-time descriptions of message layouts.
module engine.protocol.schema;

import engine.core.bytes : isWireScalar;
import engine.core.flags : Flags;
import engine.core.table : MaxLength;
import std.conv : text;
import std.traits : getUDAs, isDynamicArray, isStaticArray, OriginalType;

enum Opcode : ushort
{
    hello = 1, refused = 2, welcome = 3, ping = 4, pong = 5, goodbye = 6, moveInput = 7,
    castSpell = 8, stopCasting = 9, setAttack = 10, cancelAura = 11, setTarget = 12, enterArea = 13,
    spawnUnit = 14, removeUnit = 15, snapshot = 16, vitals = 17, castStarted = 18, castEnded = 19,
    castAnswer = 20, combatHit = 21, auraChanged = 22, matchState = 23,
    castDelayed = 24, cooldowns = 25, areaReady = 26, jumpResult = 27, travelPoint = 28, forcedOwner = 29,
    zoneAppeared = 30, zoneGone = 31,
    chooseTalent = 32, talents = 33, controlState = 34, openCooldowns = 35, seekMatch = 36,
    talk = 37, talkPage = 38,
    characters = 40, createCharacter = 41, characterAnswer = 42, playCharacter = 43,
    speak = 44, spoken = 45, relate = 46, report = 47, relations = 48, relationChanged = 49, socialNotice = 50,
    partyWish = 51, answer = 52, question = 53, questionGone = 54, partyState = 55, partyNews = 56, seekState = 57,
    placeList = 59, choosePlace = 60, leaveArea = 61, missionState = 62, rewarded = 63, unitLooks = 64, attention = 65,
    challenge = 66, watchedMoves = 67, ratings = 68,
    pointState = 69, returning = 70, chooseClass = 71, seatNews = 72, takeSeat = 73,
    chooseOption = 74, personActs = 75, missionBook = 76, marks = 77, useObject = 78, objectState = 79,
    duelFlag = 80, duelBorder = 81, forfeit = 82, renamed = 83,
    belongings = 90, knownLooks = 91, equipmentSets = 92, moveItem = 93, useItem = 94, sortBags = 95, showLook = 96, saveSet = 97, wearSet = 98, itemAnswer = 99,
    chooseForm = 100, formsKnown = 101, formWon = 102, deeds = 103, chooseDeeds = 104, buyWithMarks = 105, firstWins = 106,
    chooseWhole = 110, wholeKept = 111, luckCount = 112,
    placePieces = 120, changePieces = 121, removePieces = 122, undo = 123, redo = 124, setMood = 125, setRights = 126, saveBlueprint = 127, visitWorld = 128,
    worldBegins = 129, worldPieces = 130, piecesChanged = 131, worldRights = 132, buildRefused = 133, blueprints = 134,
    progress = 135, experienceGained = 136,
    forge = 140, remake = 141, melt = 142, offerForge = 143, forgeKnown = 144, forgeOffer = 145,
}

enum Direction : ubyte { none = 0, toServer = 1, toClient = 2, both = 3 }
enum Channel : ubyte { reliable, unreliable }

/// Single states for receivers, and masks for message and handler declarations.
enum State : ubyte
{
    newConnection = 1, loggedIn = 2, inArea = 4,
    afterLogin = loggedIn | inArea, all = newConnection | afterLogin,
}

struct ToServer { Opcode op; }
struct ToClient { Opcode op; }
struct OnChannel { Channel channel; }
struct AllowedIn { State states; }
struct Rate { ubyte perSecond; }
struct Secret {}
struct FlagBytes { ubyte count; }

package enum maxHelloBodyBytes = 510;

package template arrayLimit(alias field)
{
    alias Attributes = getUDAs!(field, MaxLength);
    static assert(Attributes.length == 1, __traits(identifier, field) ~ " needs one @MaxLength");
    enum arrayLimit = Attributes[0].value;
}

package template Count(uint limit)
{
    static assert(limit != uint.max, "a variable-length field needs @MaxLength");
    static assert(limit <= ushort.max, "array limit exceeds the two-byte count");
    static if (limit <= ubyte.max)
        alias Count = ubyte;
    else
        alias Count = ushort;
}

package template FlagStorage(E)
{
    alias Attributes = getUDAs!(E, FlagBytes);
    static assert(Attributes.length == 1, E.stringof ~ " needs one @FlagBytes");
    enum width = Attributes[0].count;
    static assert(width == 1 || width == 2, "wire flags take one or two bytes");
    static if (width == 1)
        alias FlagStorage = ubyte;
    else
        alias FlagStorage = ushort;
    static assert(E.max < FlagStorage.sizeof * 8, E.stringof ~ " does not fit its wire width");
}

package uint flagMask(E)() pure @safe
{
    uint mask;
    static foreach (name; __traits(allMembers, E))
        mask |= 1u << __traits(getMember, E, name);
    return mask;
}

package struct BodySize
{
    size_t min, max;
}

/// The encoded size, including count prefixes, with no struct padding.
package enum bodySize(T, uint limit = uint.max) = sizeOf!(T, limit)();

private BodySize sizeOf(T, uint limit)() pure @safe
{
    static if (is(T == Flags!E, E))
        return BodySize(FlagStorage!E.sizeof, FlagStorage!E.sizeof);
    else static if (isWireScalar!T)
        return BodySize(T.sizeof, T.sizeof);
    else static if (is(T == string))
        return BodySize(Count!limit.sizeof, Count!limit.sizeof + limit);
    else static if (isStaticArray!T)
    {
        enum element = bodySize!(typeof(T.init[0]));
        return BodySize(T.length * element.min, T.length * element.max);
    }
    else static if (is(T == E[], E))
        return BodySize(Count!limit.sizeof, Count!limit.sizeof + limit * bodySize!E.max);
    else static if (is(T == struct))
    {
        BodySize sizes;
        static foreach (i; 0 .. T.tupleof.length)
        {{
            alias Field = typeof(T.tupleof[i]);
            static if (isDynamicArray!Field)
                enum field = bodySize!(Field, arrayLimit!(T.tupleof[i]));
            else
                enum field = bodySize!Field;
            sizes.min += field.min;
            sizes.max += field.max;
        }}
        return sizes;
    }
    else
        static assert(false, T.stringof ~ " cannot be encoded on the wire");
}

/// The canonical field names, types, enum values, widths and limits used for the protocol hash.
package string wireLayout(T, uint limit = uint.max)() pure @safe
{
    static if (is(T == Flags!E, E))
        return "flags:" ~ FlagStorage!E.stringof ~ ":" ~ wireLayout!E;
    else static if (is(T == enum))
    {
        alias Base = OriginalType!T;
        string layout = T.stringof ~ ":" ~ Base.stringof ~ "{";
        static foreach (name; __traits(allMembers, T))
            layout ~= text(name, "=", cast(Base) __traits(getMember, T, name), ",");
        return layout ~ "}";
    }
    else static if (isWireScalar!T)
        return T.stringof;
    else static if (is(T == string))
        return text("string[", limit, "]");
    else static if (isStaticArray!T)
        return text(wireLayout!(typeof(T.init[0])), "[", T.length, "]");
    else static if (is(T == E[], E))
        return text(wireLayout!E, "[<=", limit, "]");
    else static if (is(T == struct))
    {
        string layout = T.stringof ~ "{";
        static foreach (i; 0 .. T.tupleof.length)
        {{
            alias Field = typeof(T.tupleof[i]);
            layout ~= __traits(identifier, T.tupleof[i]) ~ ":";
            static if (isDynamicArray!Field)
                layout ~= wireLayout!(Field, arrayLimit!(T.tupleof[i]));
            else
                layout ~= wireLayout!Field;
            layout ~= ";";
        }}
        return layout ~ "}";
    }
    else
        static assert(false, T.stringof ~ " has no wire layout");
}

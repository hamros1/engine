/// What a player owns, wears and may show, and the wishes to change it. The client only asks: everything that it shows is what the server said last.
module engine.protocol.items;

import engine.core.table : MaxLength;
import engine.protocol.forge : ForgedRow, mostForged;
import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, Rate, State, ToClient, ToServer;

/// Worn: the places on the body. BagPlaces: where bags hang. Bag1 and on: inside the bag that hangs there.
enum Box : ubyte { none = 0, worn = 1, bagPlaces = 2, backpack = 3, bag1 = 4, bag2 = 5, bag3 = 6, bag4 = 7, waiting = 8 }

/// The places of the backpack, and those for bags. WoW's.
enum ubyte backpackRoom = 16, bagPlaceCount = 4;

/// The places on the body, by slot of Box.worn: head, face, body, hands, waist, legs, feet, back.
enum ubyte wornPlaces = 8;

/// So many talents a set may name for matches, and so many for missions: a whole choice, by number. Ours.
enum ubyte chosenMost = 16;

/// The most that a bag can hold. WoW's.
enum ubyte largestBag = 36;

/// WoW's.
enum ubyte mostSets = 10;

struct Spot
{
    Box box;
    ubyte slot;
}

/// Look: what it shows when worn instead of its own, or 0.
struct ItemRow
{
    ulong id;
    uint item;
    ushort count;
    Spot spot;
    uint look;
    uint story;                             /// how they came by it: a text, and what it says in numbers. 0: it says nothing
    uint[3] numbers;
}

/// All of it, when one comes into the world and whenever it changes. Waiting: so many piles found no room.
@ToClient(Opcode.belongings) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct Belongings
{
    @MaxLength(255) ItemRow[] items;
    ushort waiting;
    @MaxLength(mostForged) ForgedRow[] forged;      /// more about some of these items
}

/// Theirs for good.
@ToClient(Opcode.knownLooks) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct KnownLooks
{
    @MaxLength(4096) uint[] looks;
}

/// One place on the body of a set. A place that it does not name is empty.
struct SetPiece
{
    ubyte place;
    ulong id;
    uint look;
}

/// What is in each socket, or 0: for matches and duels, and for missions. Nobody here knows what they mean.
struct SetRow
{
    ubyte number;
    @MaxLength(48) string name;
    uint icon;                              /// an item whose picture it has
    @MaxLength(wornPlaces) SetPiece[] pieces;
    uint class_;
    @MaxLength(chosenMost) uint[] inMatches, onMissions;
}

@ToClient(Opcode.equipmentSets) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct EquipmentSets
{
    @MaxLength(mostSets) SetRow[] all;
}

/// Dragged to there. Onto the same kind it fills the pile, onto another they change places. Count: fewer than all divide it, 0 is all.
@ToServer(Opcode.moveItem) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(10)
struct MoveItem
{
    uint request;
    ulong id;
    Spot to;
    ushort count;
}

/// The right click: put on, or taken off.
@ToServer(Opcode.useItem) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(10)
struct UseItem
{
    uint request;
    ulong id;
}

@ToServer(Opcode.sortBags) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(2)
struct SortBags
{
    uint request;
}

/// From now on this item shows that look, or its own again: 0.
@ToServer(Opcode.showLook) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(4)
struct ShowLook
{
    uint request;
    ulong id;
    uint look;
}

/// What is worn now, under this number. Keeps: only the name, the picture and the talents are new, and its clothes stay. Without a name the set is gone.
@ToServer(Opcode.saveSet) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(2)
struct SaveSet
{
    uint request;
    ubyte number;
    @MaxLength(48) string name;
    uint icon;
    @MaxLength(chosenMost) uint[] inMatches, onMissions;
    bool keeps;
}

@ToServer(Opcode.wearSet) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(2)
struct WearSet
{
    uint request;
    ubyte number;
}

/// What came of a wish. The words are the client's.
enum ItemResult : ubyte
{
    done = 0, notThere = 1, wrongPlace = 2, noRoom = 3, bagNotEmpty = 4, needsCalm = 5, notWhole = 6, twice = 7, notKnown = 8, badName = 9, cannotSave = 10, tooMany = 11, tooFar = 12,
    takenName = 13, tooFast = 14,
}

@ToClient(Opcode.itemAnswer) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct ItemAnswer
{
    uint request;
    ItemResult result;
}

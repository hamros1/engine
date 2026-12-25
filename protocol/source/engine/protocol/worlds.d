/// Worlds that players build themselves: going there, building, and who may do what. The client sends wishes. What became of one is told to everybody there.
module engine.protocol.worlds;

import engine.core.placing : NumberedPiece, Piece;
import engine.core.table : MaxLength;
import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, Rate, State, ToClient, ToServer;

/// So many pieces at once at the most, whether placed, changed, removed or kept as a blueprint. They go through whole or not at all.
enum largestGroup = 200;

/// Friends to whom the owner can give a right of their own.
enum mostNamed = 50;

/// What somebody may do in a world. Each includes those before it.
enum WorldRight : ubyte { none, visit, build, own }

/// Whom the owner lets in. Named: only friends who have a right of their own.
enum WhoVisits : ubyte { nobody, friends, named }

enum BuildRefusal : ubyte
{
    noRight = 1,            /// may not build here, or not do this
    tooManyPieces = 2,      /// the world would hold more than it can
    unknownThing = 3,       /// or a colour that no mood has
    outside = 4,
    badSize = 5,
    unknownPiece = 6,       /// somebody has removed it, or it was named twice
    nothing = 7,            /// to undo, to do again, or in the group
    changedSince = 8,       /// somebody else has changed one of the pieces, so this step can no longer be undone or done again. The one before it can
    tooFast = 9,
    cannotSave = 10,
    notOpen = 11,           /// there is no such friend, or their world is closed to this player. Which of them is not said
    full = 12,              /// as many people are there as can be
    badName = 13,           /// of a blueprint, or of somebody who is no friend
    tooMuchSolid = 14,      /// all that is solid in this world would cover too much together. What one walks through does not count
    tooCrowded = 15,        /// too much that is solid would stand in one place
}

// ---- going there

/// To the world of this friend. Without a name to one's own. Home again with LeaveArea.
@ToServer(Opcode.visitWorld) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(2)
struct VisitWorld
{
    @MaxLength(48) string name;
}

/// After EnterArea, and before the first WorldPieces.
@ToClient(Opcode.worldBegins) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct WorldBegins
{
    uint tick;
    @MaxLength(24) string owner;
    WorldRight yours;
    uint mood;                              /// its number in `world_moods`
    ushort count, most;                     /// pieces: about so many come now, and so many can be there
}

/// A part of all that stands there. What PiecesChanged says between two parts is newer than the parts before it and may come again in a later one: whoever
/// keeps the last word on each number is right. AreaReady belongs after the last part.
@ToClient(Opcode.worldPieces) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct WorldPieces
{
    bool isLast;
    @MaxLength(100) NumberedPiece[] pieces;
}

// ---- building

/// The request counts up from 1 in each connection. PiecesChanged or BuildRefused names it.
@ToServer(Opcode.placePieces) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(20)
struct PlacePieces
{
    uint request;
    @MaxLength(largestGroup) Piece[] pieces;
}

/// Each as it is to be from now on, whole. The thing stays the same.
@ToServer(Opcode.changePieces) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(20)
struct ChangePieces
{
    uint request;
    @MaxLength(largestGroup) NumberedPiece[] pieces;
}

@ToServer(Opcode.removePieces) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(20)
struct RemovePieces
{
    uint request;
    @MaxLength(largestGroup) uint[] numbers;
}

/// One's own last step. The owner can name somebody from WorldRights.guests instead: then everything that they did here and nobody has changed since is undone at
/// once. PiecesChanged can come several times for that, with the same tick and request.
@ToServer(Opcode.undo) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(20)
struct Undo
{
    uint request;
    @MaxLength(48) string name;
}

/// What one has undone last.
@ToServer(Opcode.redo) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(20)
struct Redo
{
    uint request;
}

/// One step of somebody. The pieces placed stand in the order of the wish. It counts from the step after this tick, for whoever walks there too.
@ToClient(Opcode.piecesChanged) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct PiecesChanged
{
    uint tick;
    ushort by;                              /// whose unit, or 0
    uint request;                           /// to whoever asked for it, else 0
    @MaxLength(largestGroup) NumberedPiece[] pieces;    /// new, or as they are now
    @MaxLength(largestGroup) uint[] gone;
}

/// Nothing was done. Request 0: about going there, about rights, the mood or a blueprint.
@ToClient(Opcode.buildRefused) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct BuildRefused
{
    uint request;
    BuildRefusal why;
}

// ---- the world itself

/// The owner wishes it, and everybody there is told in the same words.
@ToServer(Opcode.setMood) @ToClient(Opcode.setMood) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(4)
struct SetMood
{
    uint mood;
}

/// Somebody of whom the owner can undo something, a friend or not, there or not.
struct GuestName
{
    @MaxLength(24) string name;
}

struct NamedRight
{
    @MaxLength(24) string name;
    WorldRight right;                       /// visit or build
}

/// All of it anew, by the owner. Whoever may no longer be there goes home at once.
@ToServer(Opcode.setRights) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(4)
struct SetRights
{
    WhoVisits visitors;
    bool sendHome;                          /// every guest who is there now, whatever they may
    @MaxLength(mostNamed) NamedRight[] named;
}

/// What one may do here, whenever it changes. The rest is told to the owner only, also when they enter.
@ToClient(Opcode.worldRights) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct WorldRights
{
    WorldRight yours;
    WhoVisits visitors;
    @MaxLength(mostNamed) NamedRight[] named;
    @MaxLength(mostNamed) GuestName[] guests;
}

/// These pieces of the world where one stands, kept in this place of one's own, from 1. Without pieces the place becomes empty.
@ToServer(Opcode.saveBlueprint) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(2)
struct SaveBlueprint
{
    ubyte place;
    @MaxLength(48) string name;
    @MaxLength(largestGroup) uint[] numbers;
}

/// One of the player's own, after they enter a world and whenever it is saved. It stands around 0, with its lowest piece at height 0. Placed with PlacePieces.
/// Without pieces: the place is empty.
@ToClient(Opcode.blueprints) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct Blueprints
{
    ubyte place;
    @MaxLength(48) string name;
    @MaxLength(largestGroup) Piece[] pieces;
}

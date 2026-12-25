/// How everybody moves: the input of the player, and where the server has them and the others.
module engine.protocol.movement;

import engine.core.flags : Flags;
import engine.core.table : MaxLength;
import engine.protocol.schema : AllowedIn, Channel, FlagBytes, OnChannel, Opcode, Rate, State, ToClient, ToServer;

@FlagBytes(1) enum MoveButton : ubyte
{
    forward = 0, back = 1, left = 2, right = 3, rise = 4, sink = 5, jump = 6,
}

/// Alive, yielded and inCombat are no movement: they are public and stand here because every report has room for them.
@FlagBytes(2) enum MoverFlag : ubyte { inAir = 0, inWater = 1, alive = 2, mayTurn = 3, held = 4, travelling = 5, forced = 6, airJumped = 7, airTravelled = 8, grounded = 9, brakes = 10, yielded = 11, inCombat = 12 }

struct Input
{
    Flags!MoveButton flags;
    ushort facing;
    byte pitch;
}

@ToServer(Opcode.moveInput) @OnChannel(Channel.unreliable) @AllowedIn(State.inArea) @Rate(60)
struct MoveInput
{
    uint newest, lastSnapshot;
    @MaxLength(12) Input[] inputs;       /// Oldest first.
}

struct TravelState
{
    uint travelSerial, request;
    float[2] velocity;         /// the average
    float remaining;           /// fractional ticks
    ubyte wait;                /// ticks that it still stands first
    float length, start;       /// ticks of the whole, and the share of the average speed at its start
    ubyte leap;                /// yards a second of a jump out of it, 0 for none
}

struct Self
{
    float[3] position, velocity;
    float forwardSpeed, backwardSpeed;
    Flags!MoverFlag flags;
    ushort facing;
    uint handledRequest;
    @MaxLength(1) TravelState[] travel;
    ubyte remembers, ledge;     /// steps, see Body
}

struct Mover
{
    ushort unit;
    ushort[3] position;
    ushort facing;
    Flags!MoverFlag flags;
}

@ToClient(Opcode.snapshot) @OnChannel(Channel.unreliable) @AllowedIn(State.inArea)
struct Snapshot
{
    uint tick, lastInput;
    Self self;
    @MaxLength(88) Mover[] movers;
    uint jumpSerial;
    ushort jumpsOpen;           /// so many inputs before lastInput the first one lies that may still get a jump's answer
}

enum JumpResultKind : ubyte { started = 1, refused = 2, coalesced = 3, expired = 4 }

@ToClient(Opcode.jumpResult) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct JumpResult
{
    uint tick, serial, input, usedInput;
    JumpResultKind result;
}

struct TravelStart
{
    uint request, throughInput;
}

@ToClient(Opcode.travelPoint) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct TravelPoint
{
    uint tick, travelSerial;
    Mover mover;
    @MaxLength(1) TravelStart[] owner;
}

/// Reliable final self state at a forced boundary. No owner cast request.
@ToClient(Opcode.forcedOwner) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct ForcedOwner
{
    uint tick, travelSerial, lastInput, jumpSerial;
    ushort jumpsOpen;           /// as in Snapshot
    Self self;
}

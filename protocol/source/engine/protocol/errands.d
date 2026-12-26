/// Missions: taking one, the map of places at a gate, how it stands, and what one gets and wears.
module engine.protocol.errands;

import engine.core.table : MaxLength;
import engine.protocol.items : wornPlaces;
import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, Rate, State, ToClient, ToServer;

/// Why somebody cannot go there now, or that they can.
enum PlaceState : ubyte { open, notTaken, tooMany, notLeader }

struct PlaceRow
{
    uint mission;
    PlaceState state;
}

/// Where the gate leads in which they stand, again whenever it changes. Empty when they have left it.
@ToClient(Opcode.placeList) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct PlaceList
{
    @MaxLength(8) PlaceRow[] all;
}

/// With everybody in the party who wants to come.
@ToServer(Opcode.choosePlace) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(2)
struct ChoosePlace
{
    uint mission;
}

/// Home from a mission, whoever else stays, or out of a match that lets one go: see SeatNews. The number is that of the area.
@ToServer(Opcode.leaveArea) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(2)
struct LeaveArea
{
    uint matchId;
}

struct GoalNews
{
    uint goal;
    ubyte have, need;
}

enum MissionOutcome : ubyte { open, won, home, lost }
enum MissionLoss : ubyte { none, goal, fallen, time }

/// How the mission of this area stands, whole, whenever it changes and after EnterArea.
@ToClient(Opcode.missionState) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct MissionState
{
    uint tick, mission, stage;
    MissionOutcome outcome;
    MissionLoss why;
    uint broken;                            /// the goal that was lost, or 0
    @MaxLength(8) GoalNews[] goals;         /// of this stage, and then what holds for the whole mission
    ubyte form;                             /// that they are in, or 0 if the mission has no others
}

/// They have done it, and it is saved. Look: theirs from now on, or 0 if they had it before.
@ToClient(Opcode.rewarded) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct Rewarded
{
    uint mission, look;
}

/// Whom this unit goes for that a computer plays, or 0: nobody whom the player can see. Whenever it changes.
@ToClient(Opcode.attention) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct Attention
{
    uint tick;
    ushort unit, target;
}

/// All that this unit wears and brings. Whenever it changes after its SpawnUnit.
@ToClient(Opcode.unitLooks) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct UnitLooks
{
    uint tick;
    ushort unit;
    @MaxLength(16) uint[] looks;
    @MaxLength(wornPlaces) uint[] colours;  /// as in SpawnUnit
    ubyte rising;                           /// the place on the body whose clothes take their colours at this moment, as ItemPlace, or 0
}

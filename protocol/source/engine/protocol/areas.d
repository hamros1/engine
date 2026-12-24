/// The place that one is in, and what lies on its ground.
module engine.protocol.areas;

import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, Rate, State, ToClient, ToServer;

@ToClient(Opcode.enterArea) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct EnterArea
{
    uint tick, map, matchId, rules;     /// the map's number in `maps`, that of this one area, and that of the rows it plays by
    ushort you;
    float[3] origin;
    ubyte sendRate;                     /// snapshots a second
    uint mode;                          /// how one wins here, its number in `match_modes`, or 0
}

/// Follows EnterArea before the first command for its match (audit 8 §4.5).
@ToServer(Opcode.areaReady) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(4)
struct AreaReady
{
    uint matchId;
}

/// Something lies on the ground. Sent again under the same number when its end moves.
@ToClient(Opcode.zoneAppeared) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct ZoneAppeared
{
    uint tick, zone, definition;
    ushort owner;              /// 0 when the player cannot see them
    ubyte side;
    float[3] position;
    ushort facing;
    float[3] end;              /// of one that lies on a path, else nothing
    uint remainingMs, durationMs;
}

@ToClient(Opcode.zoneGone) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct ZoneGone
{
    uint tick, zone;
    ushort by;                 /// who took it, or 0
}

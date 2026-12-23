/// The rows that say which areas there are and how each kind runs. In data/server.
module engine.server.arearows;

import engine.core.ids : Id;
import engine.core.table : Key, MaxLength, Optional, Ref, Table;
import engine.game.collision : CollisionMap;
import engine.game.defs : MapId, MatchModeDef, ModeId;
import engine.game.mapdata : MapDef;
import engine.game.unit : Body;
import engine.server.people : PersonPlan;
import std.conv : text;

alias AreaKindId = Id!"area kind";
alias AreaId = Id!"area";

@Table("area_kinds") struct AreaKindDef
{
    @Key AreaKindId id;
    float sight = 0, sightEnds = 0;         /// yards: another unit appears within the first and goes beyond the second
    uint sendEvery;                         /// steps between two snapshots
    bool ends;                              /// it has a winner. Otherwise it runs from its first step for as long as the server does
    uint most;                              /// units at once, 0 for as many as its sides need
    bool oneSide;                           /// everybody is on the same side
    uint waitMs;                            /// whoever lost the connection stands so long, 0 for until the area ends. One that ends waits so long for the last
    uint loadMs;                            /// a match waits so long for whoever still loads the place
    uint startMs;                           /// and then counts down so long before the rules run. 0: it begins when everybody has come
    uint aloneMs;                           /// whoever has sought it for so long fights a computer player. 0: never
}

@Table("areas") struct AreaDef
{
    @Key AreaId id;
    @Ref!AreaKindDef AreaKindId kind;
    @Ref!MapDef MapId map;
    @Optional @Ref!MatchModeDef ModeId mode;    /// exactly when its kind ends
    @MaxLength(8) string[] starts;              /// markers of the map: one for each side, or in turn for everybody
    uint perSide = 1;
}

struct AreaTables
{
    AreaDef[] areas;
    AreaKindDef[] kinds;
    // only because the others name their rows
    MapDef[] maps;
    MatchModeDef[] modes;
}

/// An area as its maker needs it, with its map.
struct AreaPlan
{
    AreaDef area;
    AreaKindDef kind;
    const CollisionMap map;
    const(Body)[] starts;
    const(PersonPlan)[] people;             /// only where nobody can win

    /// Null, or what is wrong with the rows.
    string problem() const @safe
    {
        if (kind.ends != cast(bool) area.mode)
            return text("area ", area.id.value, kind.ends ? " needs a mode, since its kind ends" : " has a mode, but its kind never ends");
        if (kind.startMs > ushort.max)
            return text("area kind ", kind.id.value, ": startMs is too long for its message");
        if (kind.ends && people.length)
            return text("area ", area.id.value, " has people in it, but its kind ends");
        foreach (ref person; people)
            if (!person.stops.length)
                return text("the person ", person.def.id.value, " has no stop");
        if (!starts.length || kind.ends && !area.perSide || !kind.sendEvery || kind.sightEnds < kind.sight)
            return text("area ", area.id.value, " needs starts, players, a sight and snapshots");
        return null;
    }
}

@safe unittest // a mode exactly when the kind ends
{
    AreaKindDef match = {id: AreaKindId(1), sight: 533, sightEnds: 543, sendEvery: 3, ends: true};
    AreaKindDef yard = {id: AreaKindId(2), sight: 100, sightEnds: 110, sendEvery: 3};
    AreaDef won = {id: AreaId(1), mode: ModeId(1)}, lasting = {id: AreaId(2)};
    assert(!AreaPlan(won, match, null, [Body()]).problem && !AreaPlan(lasting, yard, null, [Body()]).problem);
    assert(AreaPlan(lasting, match, null, [Body()]).problem && AreaPlan(won, yard, null, [Body()]).problem);
    assert(AreaPlan(won, match, null, []).problem);
}

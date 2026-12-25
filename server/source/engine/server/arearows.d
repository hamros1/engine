/// The rows that say which areas there are and how each kind runs. In data/server.
module engine.server.arearows;

import engine.core.ids : Id;
import engine.core.math : Vec3;
import engine.core.table : Key, MaxLength, Optional, Ref, Table;
import engine.game.collision : CollisionMap;
import engine.game.defs : ClassId, MapId, MatchEnd, MatchModeDef, MatchObjectiveDef, ModeId, TalentId;
import engine.game.looks : LookDef;
import engine.game.mapdata : MapDef;
import engine.game.mission : MissionPlan;
import engine.game.objects : ObjectsPlan;
import engine.game.spirits : Worn;
import engine.game.talks : MissionDef, MissionId;
import engine.game.unit : Body;
import engine.protocol : Deeds;
import engine.server.duelrows : DuelPlace, DuelPlaceDef;
import engine.server.levelrows : ExperienceSourceDef, ExperienceSourceId;
import engine.server.people : PersonPlan;
import std.conv : text;

alias AreaKindId = Id!"area kind";
alias AreaId = Id!"area";
alias GateId = Id!"gate";

/// How one comes in: when one logs in, when enough have sought it, through a gate in a map, or challenged by somebody. Flag: challenged, and it begins where
/// the two stand. Door: into a world that somebody builds.
enum AreaEntry : ubyte { login, queue, gate, challenge, flag, door }

@Table("area_kinds") struct AreaKindDef
{
    @Key AreaKindId id;
    float sight = 0, sightEnds = 0;         /// yards: another unit appears within the first and goes beyond the second
    uint sendEvery;                         /// steps between two snapshots
    bool ends;                              /// it has a beginning and an end. Otherwise it runs from its first step for as long as the server does
    AreaEntry entry;
    uint most;                              /// units at once, 0 for as many as its sides need
    bool oneSide;                           /// everybody is on the same side
    uint waitMs;                            /// whoever lost the connection stands so long, 0 for until the area ends. One that ends waits so long for the last
    uint loadMs;                            /// one that ends waits so long for whoever still loads the place
    uint startMs;                           /// and then counts down so long before the rules run. 0: it begins when everybody has come, or after loadMs
    uint aloneMs;                           /// whoever has sought it for so long fights a computer player. 0: never
    uint restMs;                            /// between its end and the way back
    bool mayLeave;                          /// whoever wants to can go before its end and come back. A computer plays on as their unit
    uint standInMs;                         /// and it does so too for whoever has had no line for so long. 0: never
    float challengeYards = 0;               /// so near must be whom one challenges
    bool rated;                             /// everybody's rating follows from who won, and people of about the same meet
    uint readyMs;                           /// whoever was found a match with others has so long to say that they are ready. 0: nobody is asked
    @Optional @Ref!ExperienceSourceDef ExperienceSourceId experience;   /// what its end gives. A mission has rows of its own
}

/// A place on a map from which one goes to others.
@Table("gates") struct GateDef
{
    @Key GateId id;
    @Ref!MapDef MapId map;
    @MaxLength(32) string place;            /// the marker around which one has to stand
    float within = 0;                       /// yards
    @MaxLength(32) string back;             /// and that where whoever went away stands again. Not near the other
}

@Table("areas") struct AreaDef
{
    @Key AreaId id;
    @Ref!AreaKindDef AreaKindId kind;
    @Optional @Ref!MapDef MapId map;            /// none: that of the place where one stands
    @Optional @Ref!MatchModeDef ModeId mode;    /// how one wins there. Only what a gate leads to can end without one
    @MaxLength(8) string[] starts;              /// markers of the map: one for each side, or in turn for everybody
    uint perSide = 1;
    @Optional @Ref!GateDef GateId gate;         /// the one that leads to it
    @Optional @Ref!MissionDef MissionId mission;
    bool flagDuels;                             /// one may plant a flag here and fight a duel around it
}

struct AreaTables
{
    AreaDef[] areas;
    AreaKindDef[] kinds;
    GateDef[] gates;
    DuelPlaceDef[] duelPlaces;
    // only because the others name their rows
    MapDef[] maps;
    MatchModeDef[] modes;
    MatchObjectiveDef[] objectives;
    MissionDef[] missions;
    LookDef[] looks;
    ExperienceSourceDef[] sources;
}

/// A gate with the places of its markers.
struct GatePlan
{
    GateDef def;
    Body place, back;
}

/// Who takes part, and where they begin.
struct Seat
{
    string name;
    ClassId class_;
    ubyte level, side;
    Body start;
    const(TalentId)[] kept;         /// chosen in calm, and wishes for the rows of a match
    const(uint)[] looks;                    /// what they wear
    const(Worn)[] wholes;           /// chosen in calm for their other classes
    Deeds shown;                    /// what they show of their deeds, without a time and a unit
    const(uint)[] colours;          /// of what they wear
}

/// An area as its maker needs it, with its map.
struct AreaPlan
{
    AreaDef area;
    AreaKindDef kind;
    const CollisionMap map;
    const(Body)[] starts;
    const(PersonPlan)[] people;             /// not where sides are matched
    const(MissionPlan)* mission;
    ObjectsPlan things;
    Vec3 held;                              /// where the mode is about one place, its middle
    DuelPlace duel;                         /// of one that is entered by a challenge

    /// Null, or what is wrong with the rows.
    string problem() const @safe
    {
        if (area.mode && !kind.ends)
            return text("area ", area.id.value, " has a mode, but its kind never ends");
        if (kind.ends && !area.mode && kind.entry != AreaEntry.gate)
            return text("area ", area.id.value, " needs a mode, since its kind ends");
        if (kind.rated && (kind.entry != AreaEntry.queue || kind.aloneMs))
            return text("area kind ", kind.id.value, " is rated, so sides are matched there, and no computer takes a seat");
        if (kind.readyMs / 1000 > ubyte.max)
            return text("area kind ", kind.id.value, ": readyMs is too long for its message");
        if (kind.entry == AreaEntry.door && (kind.ends || !kind.oneSide || people.length))
            return text("area ", area.id.value, " is a world that somebody builds, so it never ends, all are on one side, and nobody lives there");
        if (kind.startMs > ushort.max)
            return text("area kind ", kind.id.value, ": startMs is too long for its message");
        if (kind.mayLeave && (kind.entry != AreaEntry.queue || !kind.ends || kind.rated))
            return text("area kind ", kind.id.value, ": only a match for practice can be left to a computer");
        if (kind.standInMs && !kind.mayLeave)
            return text("area kind ", kind.id.value, ": nobody stands in where nobody may leave");
        const isFlag = kind.entry == AreaEntry.flag;
        if (isFlag && (area.map || starts.length || area.perSide != 1 || kind.challengeYards <= 0))
            return text("area ", area.id.value, " lies where the two stand: it has no map and no starts, and needs a distance");
        if (!isFlag && !area.map && map)
            return text("area ", area.id.value, " names no map");
        if (area.flagDuels && kind.ends)
            return text("area ", area.id.value, " ends, so nobody can go back to it from a duel");
        if ((kind.entry == AreaEntry.queue || kind.entry == AreaEntry.challenge || isFlag) && people.length)      // the last side would never be alone
            return text("area ", area.id.value, " has people in it, but sides are matched there");
        if (area.mission && (!mission || !kind.oneSide || !kind.ends || kind.entry != AreaEntry.gate || !area.mode || !area.gate))
            return text("area ", area.id.value, " has a mission, so it needs a gate, a mode, one side and an end");
        if (kind.entry == AreaEntry.challenge && (starts.length != 2 || area.perSide != 1 || kind.challengeYards <= 0))
            return text("area ", area.id.value, " is for a duel, so it needs two starts, one on each side, and a distance");
        if (mission)
            if (const wrong = mission.problem)
                return wrong;
        if (const wrong = things.problem)
            return wrong;
        foreach (ref person; people)
            if (!person.stops.length)
                return text("the person ", person.def.id.value, " has no stop");
            else if (person.def.foe && person.stops.length > 1)
                return text("the foe ", person.def.id.value, " stands at one stop");
            else if (const wrong = person.problem)
                return wrong;
        if (!starts.length && !isFlag || kind.ends && !area.perSide || !kind.sendEvery || kind.sightEnds < kind.sight)
            return text("area ", area.id.value, " needs starts, players, a sight and snapshots");
        return null;
    }
}

@safe unittest // a mode when the kind ends, and never when it does not. Behind a gate it can also end without one, and people can live there
{
    AreaKindDef match = {id: AreaKindId(1), sight: 533, sightEnds: 543, sendEvery: 3, ends: true};
    AreaKindDef yard = {id: AreaKindId(2), sight: 100, sightEnds: 110, sendEvery: 3};
    AreaDef won = {id: AreaId(1), mode: ModeId(1)}, lasting = {id: AreaId(2)};
    assert(!AreaPlan(won, match, null, [Body()]).problem && !AreaPlan(lasting, yard, null, [Body()]).problem);
    assert(AreaPlan(lasting, match, null, [Body()]).problem && AreaPlan(won, yard, null, [Body()]).problem);
    assert(AreaPlan(won, match, null, []).problem);
    AreaKindDef errand = {id: AreaKindId(3), sight: 100, sightEnds: 110, sendEvery: 3, ends: true, entry: AreaEntry.gate};
    const lives = [PersonPlan(PersonPlan.init.def, [Body()])];
    assert(!AreaPlan(lasting, errand, null, [Body()], lives).problem && !AreaPlan(won, errand, null, [Body()]).problem);
}

@safe unittest // a rating only where sides are matched, and never against a computer
{
    AreaKindDef rated = {id: AreaKindId(1), sight: 533, sightEnds: 543, sendEvery: 3, ends: true, rated: true, entry: AreaEntry.queue};
    auto area = AreaDef(AreaId(1), AreaKindId(1), MapId(1), ModeId(1));
    assert(!AreaPlan(area, rated, null, [Body()]).problem);
    rated.aloneMs = 15_000;
    assert(AreaPlan(area, rated, null, [Body()]).problem);
    rated.aloneMs = 0;
    rated.mayLeave = true;
    assert(AreaPlan(area, rated, null, [Body()]).problem);
    rated.rated = false;
    assert(!AreaPlan(area, rated, null, [Body()]).problem);
    rated.rated = true;
    rated.mayLeave = false;
    rated.entry = AreaEntry.gate;
    assert(AreaPlan(area, rated, null, [Body()]).problem);
}

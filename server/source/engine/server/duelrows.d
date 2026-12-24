/// Where a duel is fought when somebody is challenged: in a place of its own that belongs to some ground, or around a flag where the two stand.
module engine.server.duelrows;

import engine.core.table : Key, MaxLength, Numbered, Ref, Table;
import engine.game.unit : Body;
import engine.server.arearows : AreaDef, AreaId;

@safe:

/// Without a row an area takes whoever stands on its map, and one duel at a time.
@Table("duel_places") struct DuelPlaceDef
{
    @Key @Numbered uint id;
    @Ref!AreaDef AreaId area;
    @MaxLength(32) string ground;           /// the marker in the middle of its ground: whoever is challenged there fights here
    float within = 0;                       /// yards around that marker. 0: the whole map
    uint atOnce = 1;                        /// so many duels in each place where people meet
    float apartYards = 0;                   /// between two flags
}

/// A row with the place of its marker.
struct DuelPlace
{
    DuelPlaceDef def;
    Body ground;

    bool holds(const Body who) const
    {
        import engine.core.math : length;
        return !def.within || length(who.position - ground.position) <= def.within;
    }
}

/// That of this area, or one without a ground. Marker gives the place of a marker on its map.
DuelPlace duelPlaceOf(const DuelPlaceDef[] rows, AreaId area, scope Body delegate(string) @safe marker)
{
    foreach (ref row; rows)
        if (row.area == area)
            return DuelPlace(row, row.ground.length ? marker(row.ground) : Body.init);
    return DuelPlace.init;
}

@safe unittest // within 40 yards of the marker, and everywhere without a ground
{
    import engine.core.math : Vec3;
    const rows = [DuelPlaceDef(1, AreaId(8), "ring", 40)];
    const ring = duelPlaceOf(rows, AreaId(8), name => Body(Vec3(20, 64, 0))), any = duelPlaceOf(rows, AreaId(9), name => Body.init);
    const Body corner = {position: Vec3(-8, 36, 0)}, street = {position: Vec3(20, 0, 0)};      // 28 and 28 away are 39.6, and 64
    assert(ring.holds(corner) && !ring.holds(street) && any.holds(street) && any.def.atOnce == 1);
}

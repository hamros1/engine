/// Ours. What a spell leaves standing somewhere, and to which the same spell brings its owner back. After Transcendence 101643.
module engine.game.places;

import engine.core.math : length, Vec3;
import engine.core.time : fromMs;
import engine.game.defs;
import engine.game.events : CastFailure;
import engine.game.rules : Rules;
import engine.game.travel : endTravel;
import engine.game.unit;
import engine.game.world : World;
import engine.game.zones : Zone;
import std.algorithm : canFind, filter;
import std.array : array;

@safe:

bool leavesPlace(const Rules rules, SpellId spell)
{
    return rules.zonesOf(spell).canFind!(def => def.returns > 0);
}

/// Where this spell would bring its owner back to now, or null.
const(Zone)* placeOf(const World world, UnitId owner, SpellId spell)
{
    foreach (i, ref zone; world.zones)
        if (zone.owner == owner)
        {
            const def = world.rules.zone(zone.def);
            if (def.spell == spell && def.returns > 0)
                return &world.zones[i];
        }
    return null;
}

/// Leaving it needs ground under the feet. Going back needs it near enough, and not in the same moment.
CastFailure whyNoPlace(const World world, const ref Unit unit, SpellId spell)
{
    if (!leavesPlace(world.rules, spell))
        return CastFailure.none;
    const place = placeOf(world, unit.id, spell);
    if (!place)
        return unit.body_.medium == Medium.ground ? CastFailure.none : CastFailure.cannotMove;
    const def = world.rules.zone(place.def);
    if (world.now < place.begins + fromMs(def.restMs))
        return CastFailure.cannotMove;
    return length(place.at - unit.body_.position) > def.returns ? CastFailure.outOfRange : CastFailure.none;
}

/// Whatever moved the unit is over: a throw, a pull or a path of its own.
void goBack(World world, ref Unit unit, uint id)
{
    foreach (ref zone; world.zones)
        if (zone.id == id)
        {
            unit.pendingForce = PendingForce.init;
            unit.thrown = Thrown.init;
            unit.rush = Rush.init;
            endTravel(unit.body_);
            unit.body_.position = zone.at;
            unit.body_.velocity = Vec3.init;
            unit.body_.medium = Medium.ground;
        }
    world.zones = world.zones.filter!(zone => zone.id != id).array;
}

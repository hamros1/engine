/// Ours. What a spell leaves standing somewhere, and to which the same spell brings its owner back. After Transcendence 101643.
module engine.game.places;

import engine.core.math : length, Vec3;
import engine.core.time : fromMs;
import engine.game.auras : hasAura;
import engine.game.defs;
import engine.game.events : CastFailure;
import engine.game.rules : Rules;
import engine.game.travel : endTravel;
import engine.game.unit;
import engine.game.verdicts : went;
import engine.game.world : World;
import engine.game.zones : inside, Zone;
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

package bool stepsBehind(const Rules rules, SpellId spell)
{
    return rules.effectsOf(spell).canFind!(row => row.kind == EffectKind.stepBehind);
}

/// The way behind an enemy leads only through a place that the button's first spell has left, and the target must be in it.
CastFailure whyNoStep(const World world, const ref Unit unit, const ref Unit target, const ref SpellDef spell)
{
    import engine.game.space : limitsOf;
    if (!stepsBehind(world.rules, spell.id))
        return CastFailure.none;
    if (limitsOf(world, unit).held || hasAura(world, unit, AuraKind.grounded))
        return CastFailure.cannotMove;
    foreach (ref zone; world.zones)
    {
        const def = world.rules.zone(zone.def);
        if (def.steps && zone.owner == unit.id && def.spell == spell.formOf && world.now >= zone.begins + fromMs(def.restMs)
            && inside(def, zone, target.body_.position))
            return CastFailure.none;
    }
    return CastFailure.outOfRange;
}

/// Shadowstep. On this side of a wall, and looking at the target's back. The button is its first spell again.
void stepBehind(World world, ref Unit unit, const ref Unit target, const ref SpellDef spell)
{
    import engine.game.auras : removeAuras;
    import engine.game.events : AuraEnd;
    import engine.game.sweep : sweep;
    import std.math : cos, sin;
    enum float behind = 2;      // ours, yards from middle to middle
    const from = unit.body_.position;
    const back = Vec3(cos(target.body_.facing), sin(target.body_.facing), 0) * -behind;
    const there = sweep(world.map, world.rules.movement, target.body_.position, target.body_.position + back).end;
    put(unit, there, target.body_.medium);
    went(world, unit, from);
    unit.body_.facing = target.body_.facing;
    const base = spell.formOf;
    removeAuras(world, unit, AuraEnd.removed, (const ref aura) => aura.spell == base);
}

/// Straight back from where it looks, on this side of a wall. In the air it goes on falling there.
void stepBack(World world, ref Unit unit, float yards)
{
    import engine.game.sweep : sweep;
    import std.math : cos, sin;
    const from = unit.body_.position;
    const back = Vec3(cos(unit.body_.facing), sin(unit.body_.facing), 0) * -yards;
    put(unit, sweep(world.map, world.rules.movement, unit.body_.position, unit.body_.position + back).end, unit.body_.medium);
    went(world, unit, from);
}

/// After Todo's clap. Each stands where the other stood, so no wall has to be asked, and keeps looking the way it looked. Only the first has done it.
void swapPlaces(const World world, ref Unit one, ref Unit other)
{
    const at = one.body_.position, medium = one.body_.medium;
    put(one, other.body_.position, other.body_.medium);
    put(other, at, medium);
    went(world, one, at);
}

/// Whatever moved the unit is over: a throw, a pull or a path of its own.
private void put(ref Unit unit, Vec3 at, Medium medium)
{
    unit.pendingForce = PendingForce.init;
    unit.thrown = Thrown.init;
    unit.rush = Rush.init;
    endTravel(unit.body_);
    unit.body_.position = at;
    unit.body_.velocity = Vec3.init;
    unit.body_.medium = medium;
    unit.body_.ledge = 0;
    unit.forgetJump();                      // it was meant for the old place
}

/// To this place, which is gone then.
void goBack(World world, ref Unit unit, uint id)
{
    const from = unit.body_.position;
    foreach (ref zone; world.zones)
        if (zone.id == id)
            put(unit, zone.at, Medium.ground);
    went(world, unit, from);
    world.zones = world.zones.filter!(zone => zone.id != id).array;
}

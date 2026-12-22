/// Places on the ground that spells lay down. A zone is plain data, and what is inside is one pure question for rules and pictures.
module engine.game.zones;

import engine.core.math : dot, length, Vec3;
import engine.core.time : fromMs, Tick;
import engine.game.cast_ : stopCast, whyNot;
import engine.game.defs;
import engine.game.events : CastFailed, ZoneTaken;
import engine.game.launch : trigger;
import engine.game.sweep : sweep;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : filter, remove;
import std.array : array;
import std.math : atan2, cos, PI, sin;

struct Zone
{
    uint id;                /// unique in the world
    ZoneDefId def;
    UnitId owner;           /// for a viewer who cannot see them, nobody
    ubyte side;             /// of the owner
    Vec3 at;                /// the middle of a circle, the beginning of a line
    float facing = 0;       /// of a line
    Tick begins, ends;      /// a cast that is delayed moves the end
}

@safe:

/// Ours: so far above or below still counts, so that nobody on a wall takes what lies at its foot. A line has no such limit: it goes to its target,
/// who may stand higher, and only a wall stops it.
package enum float reach = 2;

bool inside(const ref SpellZoneDef def, const ref Zone zone, Vec3 feet) pure nothrow @nogc
{
    const way = Vec3(feet.x - zone.at.x, feet.y - zone.at.y, 0);
    final switch (def.shape)
    {
        case ZoneShape.circle:
            const up = feet.z - zone.at.z;
            return length(way) <= def.radius && up <= reach && up >= -reach;
        case ZoneShape.line:
            const forward = Vec3(cos(zone.facing), sin(zone.facing), 0);
            const along = dot(way, forward), across = way.x * -forward.y + way.y * forward.x;
            return along >= 0 && along <= def.length && across <= def.width / 2 && across >= -def.width / 2;
    }
}

/// What the running cast of this unit has laid down, or null.
const(Zone)* zoneOf(const World world, UnitId owner, SpellId spell) pure
{
    foreach (i, ref zone; world.zones)
        if (zone.owner == owner)
        {
            const def = world.rules.zone(zone.def);
            if (def.spell == spell && def.start == ZoneStart.beforeLaunch)
                return &world.zones[i];
        }
    return null;
}

/// Is this unit in the way of what that spell of the caster will hit?
bool inZoneOf(const World world, UnitId owner, SpellId spell, const ref Unit unit)
{
    const zone = zoneOf(world, owner, spell);
    return zone && inside(world.rules.zone(zone.def), *zone, unit.body_.position);
}

/// The cast is over, whether it went off or not.
void clearCastZones(World world, UnitId owner)
{
    world.zones = world.zones.filter!(zone => zone.owner != owner
        || world.rules.zone(zone.def).start != ZoneStart.beforeLaunch).array;
}

/// The aura of this spell was used up on its owner. Its pieces fall around them, on the ground and on this side of a wall.
void dropPieces(World world, const ref Unit owner, SpellId spell)
{
    enum float fall = 20;       // ours, yards. Below that they are gone
    foreach (ref def; world.rules.zonesOf(spell))
    {
        if (def.start != ZoneStart.broken || !owner.alive)
            continue;
        const rules = world.rules.movement;
        enum float lift = 0.1f;     // ours, so that the ball does not begin inside the ground
        const ground = world.map.below(owner.body_.position + Vec3(0, 0, rules.bodyRadius + lift), rules.bodyRadius, fall);
        if (!ground.found)
            continue;
        const feet = owner.body_.position - Vec3(0, 0, ground.drop - lift);
        foreach (i; 0 .. def.count)
        {
            const angle = owner.body_.facing + 2 * cast(float) PI * i / def.count;
            const goal = feet + Vec3(cos(angle), sin(angle), 0) * def.away;
            Zone zone = {id: ++world.lastZoneId, def: def.id, owner: owner.id, side: owner.side,
                at: sweep(world.map, rules, feet, goal).end, begins: world.now, ends: world.now + fromMs(def.durationMs)};
            world.zones ~= zone;
        }
    }
}

/// Lays down what a cast needs, takes away what is over, and lets units take what they stand on.
void updateZones(World world)
{
    const now = world.now;
    world.zones = world.zones.filter!(zone => zone.ends > now && world.unit(zone.owner).alive).array;
    foreach (ref unit; world.units)
        if (unit.isCasting)
            followCast(world, unit);

    foreach (zone; world.zones.dup)
    {
        const def = world.rules.zone(zone.def);
        if (def.enemySpell && (now - zone.begins).count % fromMs(def.periodMs).count == 0)
            onEnemies(world, zone, def, def.enemySpell);
    }

    const count = world.units.length;
    foreach (n; 0 .. count)
    {
        // The same turn as everywhere: whoever is first changes with every step.
        auto unit = &world.units[now.number % 2 ? count - 1 - n : n];
        for (size_t i = 0; i < world.zones.length;)
        {
            const zone = world.zones[i];
            const def = world.rules.zone(zone.def);
            if (!mayTake(world, *unit, zone, def))
            {
                i++;
                continue;
            }
            world.zones = world.zones.remove(i);
            world.emit(ZoneTaken(zone.id, unit.id));
            if (unit.id == zone.owner)
                trigger(world, *unit, def.ownerSpell, unit.id);
        }
    }
}

/// A spell went off that leaves something on the ground.
void layDown(World world, const ref Unit caster, SpellId spell, UnitId target)
{
    foreach (ref def; world.rules.zonesOf(spell))
        if (def.start == ZoneStart.launched)
        {
            Zone zone = {id: ++world.lastZoneId, def: def.id, owner: caster.id, side: caster.side,
                at: def.place == ZonePlace.target ? world.unit(target).body_.position : caster.body_.position,
                begins: world.now, ends: world.now + fromMs(def.durationMs)};
            world.zones ~= zone;
        }
}

/// The target stands in something of the caster's that this spell lights.
void light(World world, ref Unit caster, const ref SpellDef spell, UnitId target)
{
    import engine.game.modifiers : shareTag;
    if (!spell.tags.length || !target)
        return;
    foreach (zone; world.zones.dup)
    {
        const def = world.rules.zone(zone.def);
        if (zone.owner != caster.id || !shareTag(def.litBy, spell.tags) || !inside(def, zone, world.unit(target).body_.position))
            continue;
        world.zones = world.zones.filter!(one => one.id != zone.id).array;
        onEnemies(world, zone, def, def.litSpell);
    }
}

/// Nobody is hit through a wall.
private void onEnemies(World world, const Zone zone, const ref SpellZoneDef def, SpellId spell)
{
    const up = Vec3(0, 0, world.rules.movement.bodyHeight);
    foreach (ref unit; world.units)
        if (unit.alive && unit.side != zone.side && inside(def, zone, unit.body_.position) && world.map.isClear(zone.at + up, unit.body_.position + up))
            trigger(world, world.unit(zone.owner), spell, unit.id);
}

private bool mayTake(const World world, const ref Unit unit, const ref Zone zone, const ref SpellZoneDef def)
{
    return def.start == ZoneStart.broken && unit.alive && (unit.id == zone.owner || unit.side != zone.side)
        && world.now >= zone.begins + fromMs(def.restMs) && inside(def, zone, unit.body_.position);
}

private void followCast(World world, ref Unit caster)
{
    foreach (ref def; world.rules.zonesOf(caster.cast_.spell))
    {
        if (def.start != ZoneStart.beforeLaunch)
            continue;
        foreach (ref zone; world.zones)
            if (zone.owner == caster.id && zone.def == def.id)
            {
                zone.ends = caster.cast_.ends + fromMs(1);      // the launch takes it away, not the clock
                return;
            }
        if (caster.cast_.ends - world.now > fromMs(def.leadMs))
            return;
        // From here on the target may go where it likes. So this is when it must be there.
        const cast_ = caster.cast_;
        if (const reason = whyNot(world, caster, cast_.spell, cast_.target, true))
        {
            stopCast(world, caster, caster.id);
            world.emit(CastFailed(caster.id, cast_.spell, reason, cast_.request));
            return;
        }
        const way = world.unit(cast_.target).body_.position - caster.body_.position;
        Zone zone = {id: ++world.lastZoneId, def: def.id, owner: caster.id, side: caster.side, at: caster.body_.position,
            facing: way.x || way.y ? atan2(way.y, way.x) : caster.body_.facing, begins: world.now, ends: cast_.ends + fromMs(1)};
        world.zones ~= zone;
        return;
    }
}

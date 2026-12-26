/// Places on the ground that spells lay down. A zone is plain data, and what is inside is one pure question for rules and pictures.
module engine.game.zones;

import engine.core.math : dot, length, Vec3;
import engine.core.time : fromMs, Tick;
import engine.game.cast_ : stopCast, whyNot;
import engine.game.chains : Together;
import engine.game.midcast : waitsToLand;
import engine.game.defs;
import engine.game.events : CastFailed, ZoneTaken;
import engine.game.habits : staysFor;
import engine.game.launch : trigger;
import engine.game.leading : aheadOf;
import engine.game.resting : startCooldown;
import engine.game.space : nearestOf, stretchOf;
import engine.game.sweep : sweep;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : canFind, countUntil, filter, map, max, min, remove;
import std.array : array;
import std.math : abs, atan2, cos, PI, sin;

struct Zone
{
    uint id;                /// unique in the world
    ZoneDefId def;
    UnitId owner;           /// for a viewer who cannot see them, nobody
    ubyte side;             /// of the owner
    Vec3 at;                /// the middle of a circle, the beginning of a line
    float facing = 0;       /// of a line
    Vec3 to;                /// the end of a path
    Tick begins, ends;      /// a cast that is delayed moves the end
    ubyte misses, wins;     /// in a row, of its owner's luck
    immutable(UnitId)[] within;     /// enemies inside after the last step, where somebody asks who steps over the edge
    bool lit;               /// its spell was a button that was lit up
    int points = -1;        /// of the power of its last spell, that its owner had when they laid it down
    UnitId target;          /// of its spell, or nobody
}

@safe:

/// Ours: so far above or below still counts. Nobody jumps out of it, twice either (2.69 yards), and nobody on a ledge (3 yards) takes what lies at its foot.
/// The line of a cast has no such limit: it goes to its target, who may stand higher, and only a wall stops it.
package enum float reach = 2.75;

/// From the point to the nearest part of the line, seen from above. Infinite for somebody above or below.
float beside(Vec3 from, Vec3 to, Vec3 point) pure nothrow @nogc
{
    const way = Vec3(to.x - from.x, to.y - from.y, 0), there = Vec3(point.x - from.x, point.y - from.y, 0);
    const squared = dot(way, way);
    const share = squared > 0 ? max(0f, min(1f, dot(there, way) / squared)) : 0;
    const up = point.z - from.z - (to.z - from.z) * share;
    return abs(up) <= reach ? length(there - way * share) : float.infinity;
}

/// With a line that begins at its owner, so many yards more or less than its row says.
bool inside(const ref SpellZoneDef def, const ref Zone zone, Vec3 feet, float stretch = 0) pure nothrow @nogc
{
    const way = Vec3(feet.x - zone.at.x, feet.y - zone.at.y, 0);
    final switch (def.shape)
    {
        case ZoneShape.circle:
            const up = feet.z - zone.at.z;
            return length(way) <= def.radius && length(way) >= def.innerRadius && up <= reach && up >= -reach;
        case ZoneShape.line:
            if (def.place == ZonePlace.path)
                return beside(zone.at, zone.to, feet) <= def.width / 2;
            const forward = Vec3(cos(zone.facing), sin(zone.facing), 0);
            const along = dot(way, forward), across = way.x * -forward.y + way.y * forward.x;
            const over = feet.z - zone.at.z;
            if (def.start == ZoneStart.launched && (over > reach || over < -reach))
                return false;
            return along >= 0 && along <= def.length + stretch && across <= def.width / 2 && across >= -def.width / 2;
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
    return zone && inside(world.rules.zone(zone.def), *zone, unit.body_.position, stretchOf(world, world.unit(owner), world.rules.spell(spell)));
}

/// The cast is over, whether it went off or not.
void clearCastZones(World world, UnitId owner)
{
    world.zones = world.zones.filter!(zone => zone.owner != owner
        || world.rules.zone(zone.def).start != ZoneStart.beforeLaunch).array;
}

/// The aura of this spell was used up on its owner.
void dropPieces(World world, const ref Unit owner, SpellId spell)
{
    foreach (ref def; world.rules.zonesOf(spell))
        if (def.start == ZoneStart.broken && owner.alive)
            layAround(world, owner, def);
}

/// Evenly around the owner, on the ground and on this side of a wall.
private void layAround(World world, const ref Unit owner, const ref SpellZoneDef def)
{
    const turned = def.touchSpell ? 0.5f : 0;       // images leave the front free: whoever is struck there must walk into one
    enum float fall = 20;       // ours, yards. Below that they are gone
    const rules = world.rules.movement;
    enum float lift = 0.1f;     // ours, so that the ball does not begin inside the ground
    const ground = world.map.below(owner.body_.position + Vec3(0, 0, rules.bodyRadius + lift), rules.bodyRadius, fall);
    if (!ground.found)
        return;
    const feet = owner.body_.position - Vec3(0, 0, ground.drop - lift);
    foreach (i; 0 .. def.count)
    {
        const angle = owner.body_.facing + 2 * cast(float) PI * (i + turned) / def.count;
        const goal = feet + Vec3(cos(angle), sin(angle), 0) * def.away;
        Zone zone = {id: ++world.lastZoneId, def: def.id, owner: owner.id, side: owner.side, lit: owner.lit,
            at: sweep(world.map, rules, feet, goal).end, begins: world.now, ends: world.now + staysFor(world, owner, def)};
        world.zones ~= zone;
    }
}

/// What a place does is its owner's work, and as strong as the button that laid it down.
private bool work(World world, const Zone zone, SpellId spell, UnitId target)
{
    auto owner = &world.unit(zone.owner);
    const before = owner.lit;
    owner.lit = zone.lit;
    scope (exit)
        owner.lit = before;
    return trigger(world, *owner, spell, target);
}

/// Lays down what a cast needs, takes away what is over, and lets units take what they stand on.
void updateZones(World world)
{
    const now = world.now;
    auto over = world.zones.filter!(zone => zone.ends <= now || !world.unit(zone.owner).alive).array;
    world.zones = world.zones.filter!(zone => zone.ends > now && world.unit(zone.owner).alive).array;
    foreach (zone; over)
    {
        if (world.unit(zone.owner).alive)
            spring(world, zone);
        lose(world, zone);
    }
    leaveBound(world);
    foreach (ref unit; world.units)
        if (unit.isCasting)
            followCast(world, unit);

    foreach (zone; world.zones.dup)
    {
        const def = world.rules.zone(zone.def);
        if (def.enemySpell && (now - zone.begins).count % fromMs(def.periodMs).count == 0)
            onEnemies(world, zone, def, def.enemySpell);
        if (def.friendSpell && (now - zone.begins).count % fromMs(def.periodMs).count == 0)
            foreach (ref unit; world.units)
                if (unit.alive && unit.side == zone.side && inside(def, zone, unit.body_.position))
                    work(world, zone, def.friendSpell, unit.id);
    }
    watchEdges(world);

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
            if (def.touchSpell)
                work(world, zone, def.touchSpell, unit.id);
            else if (unit.id == zone.owner)
                work(world, zone, def.ownerSpell, unit.id);
        }
    }
}

/// The place is gone, and nobody came back to it. Only now does the cooldown of such a spell begin.
private void lose(World world, const Zone zone)
{
    const def = world.rules.zone(zone.def);
    if (def.returns)
        startCooldown(world, world.unit(zone.owner), world.rules.spell(def.spell));
}

/// All places of somebody who leaves or is brought back, without their last spell, as in WoW's RemoveAllDynObjects.
package void loseAll(World world, UnitId owner)
{
    auto lost = world.zones.filter!(zone => zone.owner == owner).array;
    world.zones = world.zones.filter!(zone => zone.owner != owner).array;
    foreach (zone; lost)
        lose(world, zone);
}

/// Whoever comes, leaves or is brought back has not stepped over an edge. From here on they are where they are now.
package void appear(World world, const ref Unit unit)
{
    const id = unit.id;
    foreach (ref zone; world.zones)
    {
        const def = world.rules.zone(zone.def);
        if (!def.crossSpell)
            continue;
        zone.within = zone.within.filter!(other => other != id).array;
        if (isEnemyIn(def, zone, unit))
            zone.within ~= id;
    }
}

/// A spell went off that leaves something on the ground.
void layDown(World world, const ref Unit caster, SpellId spell, UnitId target, const ref PowerPool[Power.max + 1] had)
{
    foreach (ref def; world.rules.zonesOf(spell))
        if (def.touchSpell)
            layAround(world, caster, def);
        else if (def.start == ZoneStart.launched)
        {
            Zone zone = {id: ++world.lastZoneId, def: def.id, owner: caster.id, side: caster.side, target: target,
                lit: caster.lit, at: def.place == ZonePlace.target ? world.unit(target).body_.position : caster.body_.position,
                begins: world.now, ends: world.now + staysFor(world, caster, def)};
            if (def.endSpell)
                zone.points = max(had[world.rules.spell(def.endSpell).power].whole, world.rules.spell(spell).countsAtLeast);
            if (def.shape == ZoneShape.line)
            {
                layLines(world, caster, def, zone);
                continue;
            }
            zone.within = enemiesIn(world, zone);
            world.zones ~= zone;
        }
}

/// The way that a spell has carried its caster is over.
void layTrail(World world, const ref Unit owner, SpellId spell, Vec3 from, Vec3 to)
{
    foreach (ref def; world.rules.zonesOf(spell))
        if (def.place == ZonePlace.path)
        {
            Zone zone = {id: ++world.lastZoneId, def: def.id, owner: owner.id, side: owner.side, at: from, to: to,
                facing: atan2(to.y - from.y, to.x - from.x), begins: world.now, ends: world.now + staysFor(world, owner, def)};
            world.zones ~= zone;
        }
}

/// Through the place of the target, the first one straight from the caster. Behind a wall a line is only a picture, see isCaught.
private void layLines(World world, const ref Unit caster, const ref SpellZoneDef def, const Zone middle)
{
    const way = middle.at - caster.body_.position;
    const first = way.x || way.y ? atan2(way.y, way.x) : caster.body_.facing;
    foreach (i; 0 .. def.count)
    {
        Zone zone = middle;
        if (i)
            zone.id = ++world.lastZoneId;
        zone.facing = first + cast(float) PI * i / def.count + def.turned * cast(float) PI / 180;
        zone.at = middle.at - Vec3(cos(zone.facing), sin(zone.facing), 0) * (def.length / 2);
        world.zones ~= zone;
    }
}

private immutable(UnitId)[] enemiesIn(const World world, const ref Zone zone)
{
    immutable(UnitId)[] found;
    const def = world.rules.zone(zone.def);
    if (def.crossSpell)
        foreach (ref unit; world.units)
            if (isEnemyIn(def, zone, unit))     // also whoever floats, who crosses the edge without a price
                found ~= unit.id;
    return found;
}

/// Ours: places on the ground do nothing to this unit, because it floats or is shut out. The body stands where it stood, so sight, reach and walls do not change.
package bool isAloft(const World world, const ref Unit unit)
{
    import engine.game.auras : hasAura;
    return hasAura(world, unit, AuraKind.aloft) || hasAura(world, unit, AuraKind.shutOut);
}

private bool isEnemyIn(const ref SpellZoneDef def, const ref Zone zone, const ref Unit unit)
{
    return unit.alive && unit.side != zone.side && inside(def, zone, unit.body_.position);
}

/// Time is up: it takes hold of whoever is still inside.
private void spring(World world, const Zone zone)
{
    import engine.game.force : canBeForced, offerForce, showFirm;
    const def = world.rules.zone(zone.def);
    if (!def.endSpell)
        return;
    bool caught;
    const chosen = def.restSpell ? nearestOf(world, caughtBy(world, zone, def), zone.at, zone.target) : UnitId.init;
    auto together = Together(world, def.endSpell, def.restSpell ? null : caughtBy(world, zone, def));
    world.unit(zone.owner).counted = zone.points;
    scope (exit)
        world.unit(zone.owner).counted = -1;
    foreach (ref unit; world.units)
    {
        const owner = unit.id == zone.owner;
        if (unit.side == zone.side && !(owner && def.pushSpeed) || !isCaught(world, zone, def, unit))
            continue;
        const way = Vec3(zone.at.x - unit.body_.position.x, zone.at.y - unit.body_.position.y, 0);
        const far = length(way);
        const free = canBeForced(world, unit, zone.owner);      // the damage can end what holds them, and then they still stay
        // Whom it misses it does not move either.
        const landed = !owner && work(world, zone, def.restSpell && unit.id != chosen ? def.restSpell : def.endSpell, unit.id);
        caught |= landed;
        if (landed && (def.pushSpeed || def.pullSpeed))
            showFirm(world, unit, zone.owner);
        if (!owner && !landed || far <= 0 || !free)
            continue;
        if (def.pushSpeed)
            offerForce(world, unit, PendingForce(way / far * -def.pushSpeed, def.pushYards, def.pushSpeed, zone.owner));
        else if (def.pullSpeed)
            offerForce(world, unit, PendingForce(way / far * def.pullSpeed, far, def.pullSpeed, zone.owner));
    }
    if (caught && def.caughtSpell)
        work(world, zone, def.caughtSpell, zone.owner);
}

/// Some places last only while their owner stands in them.
private void leaveBound(World world)
{
    import engine.game.auras : removeAuras;
    import engine.game.events : AuraEnd;
    foreach (zone; world.zones.dup)
    {
        const def = world.rules.zone(zone.def);
        if (!def.bound || inside(def, zone, world.unit(zone.owner).body_.position))
            continue;
        world.zones = world.zones.filter!(one => one.id != zone.id).array;
        removeAuras(world, world.unit(zone.owner), AuraEnd.removed, (const ref aura) => aura.spell == def.spell && aura.caster == zone.owner);
    }
}

/// Whoever was inside and is not, or the other way round, has stepped over the edge.
private void watchEdges(World world)
{
    foreach (id; world.zones.map!(zone => zone.id).array)
    {
        // what one edge does can end another place, or its own
        const i = world.zones.countUntil!(zone => zone.id == id);
        if (i < 0)
            continue;
        const def = world.rules.zone(world.zones[i].def);
        if (!def.crossSpell)
            continue;
        const zone = world.zones[i], before = zone.within, now = enemiesIn(world, zone);
        world.zones[i].within = now;
        foreach (ref unit; world.units)
            if (before.canFind(unit.id) != now.canFind(unit.id) && unit.alive && !isAloft(world, unit))
                work(world, zone, def.crossSpell, unit.id);
    }
}

/// This unit has just used an ability, and paid for it. Some places make their owner's enemies pay more for that, and give it back to their owner.
void usedInside(World world, ref Unit unit, const ref SpellDef spell, int cost)
{
    if (spell.flags.has(SpellFlag.tooEarly))
        return;
    foreach (ref zone; world.zones)
    {
        const def = world.rules.zone(zone.def);
        if (def.luck && unit.id == zone.owner && spell.id != def.spell
            && !spell.flags.has(SpellFlag.usableWhileStunned) && inside(def, zone, unit.body_.position) && lucky(world, zone, unit, def))
        {
            import engine.game.uses : giveBack;
            giveBack(world, unit, spell, cost);
            trigger(world, unit, def.luckSpell, unit.id);
            break;
        }
    }
    foreach (zone; world.zones.dup)
    {
        const def = world.rules.zone(zone.def);
        if (def.useSpell && unit.alive && unit.side != zone.side && inside(def, zone, unit.body_.position) && !isAloft(world, unit))
            trigger(world, world.unit(zone.owner), def.useSpell, unit.id);
    }
}

/// What a place gives, with what changes that for its owner: as if it stood in the first row of the spell's effects.
package double givenBy(const World world, const ref Zone zone, double amount)
{
    import engine.game.modifiers : modified;
    const def = world.rules.zone(zone.def);
    return world.exists(zone.owner) ? modified(world.rules, world.unit(zone.owner), world.rules.spell(def.spell), SpellProperty.effect1, amount) : amount;
}

/// Ours: after three misses the next always wins, and nobody wins more than three times in a row. Whoever counts luck to no more than that has only the count.
private bool lucky(World world, ref Zone zone, ref Unit owner, const ref SpellZoneDef def)
{
    import engine.game.luck : chanceOf, comes, latestOf;
    enum most = 3;
    const share = givenBy(world, zone, def.luck), chance = chanceOf(world.rules, owner, def.luckSpell, share), latest = latestOf(world, owner, chance);
    if (latest && latest <= most + 1)
        return comes(world, owner, def.luckSpell, share);
    const wins = zone.wins < most && (zone.misses >= most || world.random.percent(chance));
    zone.wins = wins ? cast(ubyte)(zone.wins + 1) : 0;
    zone.misses = wins ? 0 : cast(ubyte)(zone.misses + 1);
    return wins;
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
    auto together = Together(world, spell, caughtBy(world, zone, def));
    foreach (ref unit; world.units)
        if (unit.side != zone.side && isCaught(world, zone, def, unit))
            work(world, zone, spell, unit.id);
}

private UnitId[] caughtBy(const World world, const Zone zone, const ref SpellZoneDef def)
{
    return world.units.filter!((ref const unit) => unit.side != zone.side && isCaught(world, zone, def, unit)).map!((ref const unit) => unit.id).array.dup;
}

private bool isCaught(const World world, const ref Zone zone, const ref SpellZoneDef def, const ref Unit unit)
{
    const up = Vec3(0, 0, world.rules.movement.bodyHeight);
    const middle = def.place == ZonePlace.path ? (zone.at + zone.to) / 2 : def.shape == ZoneShape.line ? zone.at + Vec3(cos(zone.facing), sin(zone.facing), 0) * (def.length / 2) : zone.at;
    return unit.alive && inside(def, zone, unit.body_.position) && (def.air || !isAloft(world, unit)) && world.map.isClear(middle + up, unit.body_.position + up);
}

private bool mayTake(const World world, const ref Unit unit, const ref Zone zone, const ref SpellZoneDef def)
{
    if (def.crushRadius && unit.side != zone.side && unit.alive && !isAloft(world, unit) && world.now >= zone.begins + fromMs(def.restMs)
        && length(unit.body_.position - zone.at) <= def.crushRadius)
        return true;
    return (def.touchSpell ? unit.side != zone.side : def.start == ZoneStart.broken && (unit.id == zone.owner || unit.side != zone.side)) && unit.alive && !isAloft(world, unit)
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
        if (caster.cast_.ends - world.now > fromMs(def.leadMs) || waitsToLand(world, caster))
            return;
        // From here on the target may go where it likes. So this is when it must be there.
        const cast_ = caster.cast_;
        if (const reason = whyNot(world, caster, cast_.spell, cast_.target, true))
        {
            stopCast(world, caster, caster.id);
            world.emit(CastFailed(caster.id, cast_.spell, reason, cast_.request));
            return;
        }
        const target = &world.unit(cast_.target);
        const way = (def.leads ? aheadOf(caster.body_.position, target.body_, caster.cast_.ends - world.now) : target.body_.position) - caster.body_.position;
        Zone zone = {id: ++world.lastZoneId, def: def.id, owner: caster.id, side: caster.side, at: caster.body_.position,
            facing: way.x || way.y ? atan2(way.y, way.x) : caster.body_.facing, begins: world.now, ends: cast_.ends + fromMs(1)};
        world.zones ~= zone;
        return;
    }
}

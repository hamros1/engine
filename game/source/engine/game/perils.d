/// What the partner does about attacks that a step aside is not enough for: several places that strike one after the other, a blow that spares only
/// whoever stands close, and a cast that different kinds of attack stop.
module engine.game.perils;

import engine.core.math : length, Vec3;
import engine.core.time : fromMs, Ticks, ticksPerSecond;
import engine.game.cast_ : freeFrom;
import engine.game.defs : AuraKind, EffectKind, Shape, SpellId, Stat, ZoneShape;
import engine.game.forms : baseOf;
import engine.game.kindstops : stopOf;
import engine.game.practiceways : open;
import engine.game.rules : Rules;
import engine.game.unit : Unit, UnitId;
import engine.game.uses : stored;
import engine.game.world : World;
import engine.game.zones : inside, Zone;
import std.algorithm : any, canFind, max, min;
import std.math : cos, PI, sin;

private enum float margin = 0.5f;       // ours, yards beyond an edge

/// The shadow of an enemy who winds up a blow that spares whoever is near, once there was the time to see it.
package struct Shadow
{
    float within = 0;           /// 0: there is none
    Vec3 middle;
    Ticks left;                 /// until it strikes
}

package Shadow shadowOver(const World world, const ref Unit unit, uint reactMs)
{
    foreach (ref other; world.units)
        if (other.side != unit.side && !other.gone && other.isCasting && other.cast_.length - (other.cast_.ends - world.now) >= fromMs(reactMs))
            foreach (ref effect; world.rules.effectsOf(other.cast_.spell))
                if (effect.kind == EffectKind.schoolDamage && effect.targets.shape == Shape.circle && effect.targets.innerRadius)
                    return Shadow(effect.targets.innerRadius - margin, other.body_.position, other.cast_.ends - world.now);
    return Shadow.init;
}

/// Must it leave where it stands, for a place that is free of more than one thing at once? For one place on the ground alone see practiceways.seesLine.
package bool mustGo(const World world, const ref Unit unit, uint reactMs, out Vec3 place)
{
    const shadow = shadowOver(world, unit, reactMs);
    const(Zone)*[] seen;
    foreach (i, ref zone; world.zones)
        if (zone.side != unit.side && world.now - zone.begins >= fromMs(reactMs) && world.rules.zone(zone.def).endSpell)
            seen ~= &world.zones[i];
    const oneAfterAnother = seen.canFind!(zone => zone.ends != seen[0].ends && world.rules.zone(zone.def).shape == ZoneShape.line);
    if (!shadow.within && !oneAfterAnother)
        return false;

    const at = unit.body_.position, speed = world.rules.movement.runSpeed;
    bool isIn(const Zone* zone, Vec3 spot, float room)
    {
        if (inside(world.rules.zone(zone.def), *zone, spot))
            return true;
        foreach (i; 0 .. room ? 4 : 0)
            if (inside(world.rules.zone(zone.def), *zone, spot + Vec3(cos(i * PI / 2), sin(i * PI / 2), 0) * room))
                return true;
        return false;
    }
    /// How many blows it would take there, and those first that it cannot escape any more.
    int blows(Vec3 spot, float room)
    {
        int count = shadow.within && length(Vec3(spot.x - shadow.middle.x, spot.y - shadow.middle.y, 0)) > shadow.within ? 10 : 0;     // ours: that one is worse than all others
        foreach (zone; seen)
            count += isIn(zone, spot, room);
        return count;
    }
    if (!blows(at, 0))
        return false;
    enum directions = 24, spacing = 1.0f, farthest = 24;     // ours, how finely it looks around
    auto best = blows(at, 0);
    place = at;
    foreach (ring; 1 .. farthest + 1)
        foreach (i; 0 .. directions)
        {
            const spot = at + Vec3(cos(i * 2 * PI / directions), sin(i * 2 * PI / directions), 0) * (ring * spacing);
            const count = blows(spot, margin);
            if (count < best && (ring * spacing <= speed * soonest(world, seen, shadow) / ticksPerSecond || shadow.within) && open(world, at, spot))
            {
                best = count;
                place = spot;
            }
            if (!best)
                return true;
        }
    if (place == at && shadow.within && length(Vec3(at.x - shadow.middle.x, at.y - shadow.middle.y, 0)) > shadow.within)
        place = shadow.middle;      // something stands in the way: around it
    return place != at;
}

private long soonest(const World world, const(Zone)*[] seen, Shadow shadow)
{
    long ticks = shadow.within ? shadow.left.count : long.max;
    foreach (zone; seen)
        ticks = min(ticks, (zone.ends - world.now).count);
    return ticks;
}

/// The kinds of attack with which this can strike, by what they teach.
SpellId[] kindsOf(const Rules rules, SpellId spell)
{
    SpellId[] kinds;
    foreach (ref row; rules.tables.spellKinds)
        if (row.kind && rules.strikesWith(spell, row.spell))
            foreach (ref lesson; rules.tables.lessonKinds)
                if (lesson.id == row.kind && !kinds.canFind(lesson.learnt))
                    kinds ~= lesson.learnt;
    return kinds;
}

/// Does the target cast something that kinds of attack stop, for long enough to be seen?
package bool isStoppable(const World world, const ref Unit target, uint reactMs)
{
    return stopOf(world, target.cast_.spell) && target.cast_.length - (target.cast_.ends - world.now) >= fromMs(reactMs);
}

/// Ours. Is the target almost where it may begin a cast that kinds of attack stop, and would the others of these moves be too few for that? What is not
/// ready again within the cast then waits for it.
package bool isKept(const World world, const ref Unit unit, const ref Unit target, SpellId spell, const SpellId[] moves)
{
    enum below = 10;            // ours, percent of health
    const lastChange = changesShape(world.rules, spell) && world.rules.spell(spell).maxUses && stored(unit, world.rules.spell(spell)).count <= 1;
    if (target.health * 100L >= cast(long) target.stat(Stat.maxHealth) * below || !kindsOf(world.rules, spell).length && !lastChange)
        return false;
    foreach (ref row; world.rules.tables.spellStops)
    {
        if (!lastChange && world.rules.spell(spell).cooldownMs <= world.rules.spell(row.spell).castMs
            || !world.rules.tables.classSpells.canFind!((ref const known) => known.class_ == target.class_ && known.spell == row.spell))
            continue;
        SpellId[] others;
        foreach (move; moves)
            if (move != spell)
                foreach (kind; kindsOf(world.rules, move))
                    if (!others.canFind(kind))
                        others ~= kind;
        if (others.length < row.kinds)
            return true;
    }
    return false;
}

/// Would this strike it with a kind that has not struck it yet? Or, if none of these moves can before the cast is over, does it change the shape of the
/// unit so that one of them could?
package bool helpsToStop(const World world, const ref Unit unit, const ref Unit target, SpellId spell, const SpellId[] moves)
{
    bool isNew(SpellId id)
    {
        return kindsOf(world.rules, id).any!(kind => !target.cast_.struck.canFind(kind));
    }

    if (!changesShape(world.rules, spell))
        return isNew(spell);
    return !moves.any!(move => isNew(move) && freeFrom(world, unit, move) < target.cast_.ends)
        && moves.any!(move => isNew(inShape(world.rules, spell, baseOf(world.rules.spell(move)))));
}

private bool changesShape(const Rules rules, SpellId spell)
{
    return rules.effectsOf(spell).any!((ref const effect) => effect.aura == AuraKind.shape);
}

/// What a button is in this shape.
private SpellId inShape(const Rules rules, SpellId shape, SpellId button)
{
    foreach (ref effect; rules.effectsOf(shape))
        if (effect.aura == AuraKind.overrides && rules.spell(effect.triggerSpell).formOf == button)
            return effect.triggerSpell;
    return button;
}

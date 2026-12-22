/// What the partner knows of the ground and of its own spells, without a plan or memory.
module engine.game.practiceways;

import engine.core.math : dot, length, normalized, Vec3;
import engine.core.time : fromMs;
import engine.game.defs : AuraKind, CastBreak, Shape, SpellId, ZoneShape, ZoneStart;
import engine.game.rules : Rules;
import engine.game.unit : Unit;
import engine.game.world : World;
import engine.game.zones : inside;
import std.algorithm : any, max;
import std.math : cos, sin;

/// Room for the body, also along a wall that it touches, above what it can step on.
package bool open(const World world, Vec3 from, Vec3 to)
{
    const rules = world.rules.movement;
    const way = to - from;
    if (length(way) < 0.001f)
        return true;
    const side = normalized(Vec3(-way.y, way.x, 0)) * (rules.bodyRadius * 0.9f);
    const up = Vec3(0, 0, rules.stepHeight + 0.1f);
    foreach (offset; [Vec3.init, side, side * -1])
        if (!world.map.isClear(from + offset + up, to + offset + up))
            return false;
    return true;
}

/// Does a step end the wind-up or the hold of this spell, now or later?
package bool breaksByStep(const Rules rules, SpellId spell)
{
    return rules.spell(spell).castBreaks.has(CastBreak.move);
}

/// Does it wait for a blow and answer it?
package bool counters(const Rules rules, SpellId spell)
{
    return rules.effectsOf(spell).any!(effect => effect.aura == AuraKind.counter);
}

/// The place that this unit left behind and may return to with the same spell, if there is one.
package bool leftBehind(const World world, const ref Unit unit, SpellId spell, out Vec3 at)
{
    foreach (ref zone; world.zones)
        if (zone.owner == unit.id && world.rules.zone(zone.def).spell == spell && world.rules.zone(zone.def).returns)
        {
            at = zone.at;
            return true;
        }
    return false;
}

/// How far a move finds somebody, aimed or all around. What only concerns oneself always does.
package float reachOf(const Rules rules, SpellId spell)
{
    float far = rules.spell(spell).range;
    foreach (ref effect; rules.effectsOf(spell))
        far = max(far, effect.targets.radius);
    return far ? far : float.max;
}

/// Does an enemy's line lie there, and has it had the time to see that? Then the nearest way out, or this place until it is over.
package bool seesLine(const World world, const ref Unit unit, uint reactMs, out Vec3 aside)
{
    enum float margin = 0.5f;       // ours, yards beyond the edge
    const at = unit.body_.position;
    foreach (ref zone; world.zones)
    {
        const def = world.rules.zone(zone.def);
        if (def.shape != ZoneShape.line && !def.endSpell || zone.side == unit.side || world.now - zone.begins < fromMs(reactMs))
            continue;
        if (def.shape != ZoneShape.line)
        {
            const way = Vec3(at.x - zone.at.x, at.y - zone.at.y, 0);
            aside = zone.at + (length(way) > 0 ? way / length(way) : Vec3(1, 0, 0)) * (def.radius + margin);
            if (inside(def, zone, at) && open(world, at, aside))
                return true;
            continue;
        }
        aside = at;
        if (!inside(def, zone, at))
        {
            if (def.start == ZoneStart.launched)
                continue;       // it stays where it is
            return true;
        }
        const left = Vec3(-sin(zone.facing), cos(zone.facing), 0);
        const across = dot(at - zone.at, left);
        foreach (sign; across < 0 ? [-1, 1] : [1, -1])
        {
            aside = at + left * (sign * (def.width / 2 + margin) - across);
            if (open(world, at, aside))
                return true;
        }
        return true;
    }
    return false;
}

/// Does this spell stun an enemy, at once or with the last spell of its place?
package bool stuns(const Rules rules, SpellId spell)
{
    return rules.effectsOf(spell).any!(e => e.aura == AuraKind.stun && e.targets.shape != Shape.caster)
        || rules.zonesOf(spell).any!(z => z.endSpell && rules.effectsOf(z.endSpell).any!(e => e.aura == AuraKind.stun));
}

/// What the partner knows of the ground and of its own spells, without a plan or memory.
module engine.apps.studio.practiceways;

import engine.core.math : length, normalized, Vec3;
import engine.game.defs : AuraKind, CastBreak, SpellId;
import engine.game.rules : Rules;
import engine.game.unit : Unit;
import engine.game.world : World;
import std.algorithm : any;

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

/// Whom an effect of a spell reaches from where its caster stands: by its shape, how far, what is in the way and who may be meant.
module engine.game.touch;

import engine.core.math : length, Vec3;
import engine.game.defs;
import engine.game.sight : sightOf;
import engine.game.space : distance, faces, isClear, mayAttack, mayHelp, mayRaise, rangeOf, stretchOf;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : min;

package bool reaches(const World world, const ref SpellEffectDef effect, const ref Unit caster, UnitId target,
    const ref Unit unit) @safe
{
    const spell = &world.rules.spell(effect.spell);
    const further = effect.targets.shape == Shape.line ? rangeOf(world, caster, *spell) - spell.range : 0;      // a line is as long as its spell reaches
    const radius = effect.targets.radius + further + world.rules.moreReach(unit.class_);      // whoever is wide is reached from further away
    final switch (effect.targets.shape)
    {
        case Shape.caster:
            return unit.id == caster.id;
        case Shape.target:
            return unit.id == target && mayAttack(caster, unit);
        case Shape.line:
            return mayAttack(caster, unit) && isOnWay(world, effect, caster, target, unit) && distance(caster, unit) <= min(radius + stretchOf(world, caster, world.rules.spell(effect.spell)), sightOf(world, caster))
                && isClear(world, caster, unit);
        case Shape.ally:
            return unit.id == target && (effect.kind == EffectKind.raise ? mayRaise(caster, unit) : mayHelp(caster, unit));
        case Shape.allies:
            return mayHelp(caster, unit) && distance(caster, unit) <= min(effect.targets.radius, sightOf(world, caster)) && isClear(world, caster, unit)
                && !(effect.divided && unit.health >= cast(int) unit.stat(Stat.maxHealth));
        case Shape.zone:
            import engine.game.zones : inZoneOf, isAloft;
            return mayAttack(caster, unit) && inZoneOf(world, caster.id, effect.spell, unit) && !isAloft(world, unit) && isClear(world, caster, unit);
        case Shape.ahead:
            return mayAttack(caster, unit) && distance(caster, unit) <= min(radius, sightOf(world, caster))
                && faces(caster, unit, world.rules.combat.castArc) && isClear(world, caster, unit);
        case Shape.circle:
            import engine.game.force : landingOf;
            const gap = length(landingOf(unit) - caster.body_.position);      // whoever leaps in strikes from there, and is hit there
            return mayAttack(caster, unit) && (!effect.targets.looking || faces(unit, caster, world.rules.combat.castArc))
                && gap <= min(radius, sightOf(world, caster)) && gap >= effect.targets.innerRadius
                && isClear(world, caster, unit);
    }
}

/// Straight from the caster through the target, and on for the whole length. Seen from above, on the slope between them.
private bool isOnWay(const World world, const ref SpellEffectDef effect, const ref Unit caster, UnitId target, const ref Unit unit) @safe
{
    import engine.game.zones : beside;
    if (!world.exists(target))
        return false;
    const way = world.unit(target).body_.position - caster.body_.position;
    const flat = length(Vec3(way.x, way.y, 0));
    return unit.id == target || flat > 0 && beside(caster.body_.position, caster.body_.position + way / flat * (effect.targets.radius + stretchOf(world, caster, world.rules.spell(effect.spell))), unit.body_.position) <= effect.targets.width / 2;
}

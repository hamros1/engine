/// A spirit has just done something. Everybody who sees the one it happens to is told, so that both sides can see it. Changes nothing. Ours, docs/PLANS.md, section 54.
module engine.game.workings;

import engine.core.flags : Flags;
import engine.game.defs;
import engine.game.events : SpellTriggered;
import engine.game.modifiers : concerns;
import engine.game.rules : Rules;
import engine.game.space : distance;
import engine.game.spiritdefs : ShownBy;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import std.algorithm : any;

@safe:

/// At this unit, and the other one is who has to do with it.
void works(World world, UnitId at, SpellId spirit, UnitId other)
{
    if (spirit)
        world.emit(SpellTriggered(at, spirit, other));
}

/// A button goes off. What answers to that does so now, and those are shown that have nothing of their own to do but change what is launched.
void showLaunch(World world, ref Unit caster, const ref SpellDef spell, UnitId target, const(SpellEffectDef)* way)
{
    import engine.game.answers : answer;
    if (way && way.spell != spell.id)
        showWay(world, caster, *way, target);
    answer(world, caster, Moment.launch, spell, UnitId.init);
    foreach (ref aura; caster.auras)
    {
        const by = shownBy(world.rules, aura.spell);
        if (by == ShownBy.itself || !world.rules.effectsOf(aura.spell).any!((ref const row) => concerns(world.rules, caster.class_, row, spell)))
            continue;
        if (by == ShownBy.launch || target != caster.id && world.exists(target) && isBeyond(world, caster, world.unit(target), spell, aura.spell))
            works(world, caster.id, aura.spell, target ? target : caster.id);
    }
}

/// Something that the unit wears has led it on another path. If the path reached further than its own row says, what made that is shown too.
private void showWay(World world, const ref Unit caster, const ref SpellEffectDef way, UnitId target)
{
    import engine.game.habits : rowOfKind;
    works(world, caster.id, way.spell, target ? target : caster.id);
    if (way.aura == AuraKind.stepsBehind && distance(caster, world.unit(target)) > way.within + 2 * world.rules.combat.combatReach)
        works(world, caster.id, rowOfKind(world.rules, caster, AuraKind.readsFurther).from, target);
}

/// A cast was only a feint.
void showFeint(World world, ref Unit caster, const ref SpellDef spell)
{
    import engine.game.answers : answer;
    works(world, caster.id, changedBy(world.rules, caster, spell, SpellProperty.feint), caster.id);
    answer(world, caster, Moment.feint, spell, UnitId.init);
}

/// Would it have been out of reach without this one?
private bool isBeyond(const World world, const ref Unit caster, const ref Unit target, const ref SpellDef spell, SpellId without)
{
    import engine.game.modifiers : modified;
    const own = spell.leapsFrom ? spell.leapsFrom : spell.range, bodies = spell.leapsFrom ? 0 : 2 * world.rules.combat.combatReach;
    return own && distance(caster, target) > modified(world.rules, caster, spell, SpellProperty.range, own, Flags!TargetState.init, without) + bodies;
}

private ShownBy shownBy(const Rules rules, SpellId passive)
{
    foreach (ref row; rules.tables.spirits)
        if (rules.talent(row.talent).spell == passive)
            return row.shown;
    return ShownBy.itself;
}

/// The passive that changes this number of the spell for the unit, or none.
SpellId changedBy(const Rules rules, const ref Unit unit, const ref SpellDef spell, SpellProperty property)
{
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            const row = &rules.effect(effect.def);
            if (row.property == property && (row.aura == AuraKind.modifierFlat || row.aura == AuraKind.modifierPercent) && concerns(rules, unit.class_, *row, spell))
                return aura.spell;
        }
    return SpellId.init;
}

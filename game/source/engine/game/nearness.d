/// Damage and healing that depend on how far apart the two are when it lands. WoW measures so for its hunters' shots, from middle to middle; the percentages are ours.
module engine.game.nearness;

import engine.game.defs;
import engine.game.rules : Rules, RulesException;
import engine.game.space : distance;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import std.conv : text;

@safe:

/// The factor on what this unit does to that one now. Oneself is near. Whoever has left does no more and no less.
/// Only what an ability itself does is measured: health that comes out of damage or healing already done has been measured there.
double nearnessFactor(const World world, UnitId source, const ref Unit target)
{
    if (!world.exists(source))
        return 1;
    const from = world.unit(source);
    double factor = 1;
    foreach (ref aura; from.auras)
        foreach (ref effect; aura.effects)
        {
            const def = world.rules.effect(effect.def);
            if (def.aura != AuraKind.modDoneAtPercent || def.affects.length && !hasSuch(world.rules, from.class_, def))
                continue;
            const gap = distance(from, target);
            if (def.within ? gap <= def.within : gap > def.beyond)
                factor *= 1 + effect.amount / 100;
        }
    return factor;
}

/// Has this class a button with one of these tags, and with such a range? Then the row is for it.
private bool hasSuch(const Rules rules, ClassId class_, const ref SpellEffectDef row)
{
    import engine.game.modifiers : concerns;
    foreach (ref known; rules.tables.classSpells)
        if (known.class_ == class_ && concerns(rules, class_, row, rules.spell(known.spell)))
            return true;
    return false;
}

package void checkNearness(const Rules rules)
{
    foreach (ref row; rules.tables.effects)
    {
        const measures = row.aura == AuraKind.modDoneAtPercent;
        if (measures ? !((row.within > 0) ^ (row.beyond > 0)) || row.targets.shape != Shape.caster || row.min < -100 || !row.min : row.within != 0 && row.aura != AuraKind.stepsBehind)
            throw new RulesException(text("spell_effects of spell ", row.spell.value, ": damage by distance is for its own unit, and either within or beyond so many yards"));
        const reaches = row.property == SpellProperty.range && (row.aura == AuraKind.modifierFlat || row.aura == AuraKind.modifierPercent);
        if ((row.fromRange || row.belowRange) && !((reaches || measures && row.affects.length) && (!row.fromRange || !row.belowRange || row.fromRange < row.belowRange)))
            throw new RulesException(text("spell_effects of spell ", row.spell.value, ": fromRange and belowRange are for modifiers of range, and for damage by distance that names a button"));
    }
}

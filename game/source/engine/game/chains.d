/// How a stun takes hold that somebody with such a passive puts on another: as a root, or on two at once. Ours, docs/PLANS.md, section 54.
module engine.game.chains;

import engine.game.auras : applyAura;
import engine.game.defs;
import engine.game.habits : rowOf;
import engine.game.paces : lastingOf;
import engine.game.space : canSee, distance, mayAttack;
import engine.game.unit : AuraEffect, Unit, UnitId;
import engine.game.workings : works;
import engine.game.world : World;
import std.algorithm : any;

@safe:

bool isStun(const World world, const AuraEffect[] effects)
{
    return effects.any!((ref const e) => world.rules.effect(e.def).aura == AuraKind.stun);
}

/// False if nothing changes it, and then it takes hold as always.
bool heldOtherwise(World world, UnitId from, ref Unit target, const ref SpellDef spell, const AuraEffect[] effects, ubyte points)
{
    const caster = &world.unit(from);
    const binds = rowOf(world.rules, *caster, AuraKind.binds, spell), chains = rowOf(world.rules, *caster, AuraKind.chains, spell);
    if (!binds.row && !chains.row)
        return false;
    SpellId what = spell.id;
    AuraEffect[] own = effects.dup;
    double share = 1;
    if (binds.row)
    {
        what = binds.row.triggerSpell;
        own = null;
        foreach (ref row; world.rules.effectsOf(what))
            own ~= AuraEffect(row.id, row.min);
        share = (100 + binds.row.min) / 100 * lastingOf(world.rules, *caster, spell, points).count / lastingOf(world.rules, *caster, world.rules.spell(what), 0).count;
        works(world, target.id, binds.from, from);
    }
    UnitId next;
    if (chains.row)
        foreach (ref other; world.units)
            if (other.id != target.id && mayAttack(*caster, other) && canSee(world, *caster, other) && distance(target, other) <= chains.row.targets.radius
                && (!next || distance(target, other) < distance(target, world.unit(next))))
                next = other.id;
    applyAura(world, from, target, world.rules.spell(what), own.dup, points, 1, false, chains.row ? share * chains.row.max / 100 : share);
    if (next)
    {
        works(world, next, chains.from, target.id);
        applyAura(world, from, world.unit(next), world.rules.spell(what), own, points, 1, false, share * chains.row.min / 100);
    }
    return true;
}

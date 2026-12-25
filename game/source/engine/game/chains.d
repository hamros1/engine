/// How a stun takes hold that somebody with such a passive puts on another: as a root, or on two at once. Ours, docs/PLANS.md, section 54.
module engine.game.chains;

import engine.game.auras : applyAura;
import engine.game.defs;
import engine.game.habits : goesOn, rowOf;
import engine.game.paces : lastingOf;
import engine.game.space : distance;
import engine.game.unit : AuraEffect, Unit, UnitId;
import engine.game.workings : works;
import engine.game.world : World;
import std.algorithm : any, canFind;

@safe:

/// Whom one use of a spell strikes at the same moment, while it does.
final class Strikes
{
    SpellId spell;
    UnitId[] whom;
    bool chained;           /// it holds one more already

    this(SpellId spell, UnitId[] whom)
    {
        this.spell = spell;
        this.whom = whom;
    }
}

/// Until this goes out of scope. Of nobody or one there is nothing to say, and what strikes several around it stays.
struct Together
{
    private World world;
    private Strikes before;

    @disable this(this);

    this(World world, SpellId spell, UnitId[] whom)
    {
        this(world, whom.length > 1 ? new Strikes(spell, whom) : world.strikes);
    }

    this(World world, Strikes strikes)
    {
        this.world = world;
        before = world.strikes;
        if (strikes)
            world.strikes = strikes;
    }

    ~this()
    {
        if (world)
            world.strikes = before;
    }
}

bool isStun(const World world, const AuraEffect[] effects)
{
    return effects.any!((ref const e) => world.rules.effect(e.def).aura == AuraKind.stun);
}

/// False if nothing changes it, and then it takes hold as always. A stun that strikes several itself is shorter for none of them, and holds one more
/// only who is not among them.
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
    auto strikes = world.strikes;
    const several = strikes && strikes.spell == spell.id && strikes.whom.canFind(target.id);
    UnitId next;
    if (chains.row && !(several && strikes.chained))
        foreach (ref other; world.units)
            if (other.id != target.id && !(several && strikes.whom.canFind(other.id)) && distance(target, other) <= chains.row.targets.radius && goesOn(world, *caster, target, other)
                && (!next || distance(target, other) < distance(target, world.unit(next))))
                next = other.id;
    applyAura(world, from, target, world.rules.spell(what), own.dup, points, 1, false, chains.row && !several ? share * chains.row.max / 100 : share);
    if (next)
    {
        if (several)
            strikes.chained = true;
        works(world, next, chains.from, target.id);
        applyAura(world, from, world.unit(next), world.rules.spell(what), own, points, 1, false, share * chains.row.min / 100);
    }
    return true;
}

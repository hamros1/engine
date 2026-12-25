/// Ours. What happens to one and is felt by another: a friend's damage, an enemy's own blow, and healing out of harm.
module engine.game.sharing;

import engine.game.auras : breakAuras, hasAura, removeAura;
import engine.game.combat : enterCombat;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.heal : heal;
import engine.game.helpless : isShutOut;
import engine.game.hit : isImmune;
import engine.game.marks : marksOn;
import engine.game.modifiers : shareTag;
import engine.game.space : distance, isClear, mayHelp;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, canFind, min;

@safe:

/// So much of what the unit's shields have let through goes to whoever has tied themselves to it. No shield of theirs helps, an immunity does, and it never kills them.
int shareOut(World world, const ref Unit unit, const ref Hit hit, int amount)
{
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            if (world.rules.effect(effect.def).aura != AuraKind.sharesPain || !world.exists(aura.caster) || !world.unit(aura.caster).alive || aura.caster == unit.id)
                continue;
            auto bearer = &world.unit(aura.caster);
            const part = min(cast(int)(amount * effect.amount / 100), bearer.health - 1);
            if (part <= 0 || isImmune(world, *bearer, hit.schools))
                return 0;
            enterCombat(world, hit.source, bearer.id);
            bearer.health -= part;
            world.emit(Damaged(hit.source, bearer.id, aura.spell, hit.schools, Outcome.hit, true, part, 0, 0, Hand.main));
            breakAuras(world, *bearer, AuraBreak.damage);
            return part;
        }
    return 0;
}

/// After a direct hit: whoever struck feels a part of it, if they carry the marks of whom they struck. As a tick, so two of them cannot throw it to and fro.
void shareFate(World world, const ref Unit unit, const ref Hit hit, int lost)
{
    if (hit.periodic || !world.exists(hit.source) || world.unit(hit.source).side == unit.side || !marksOn(world, unit.id, world.unit(hit.source)))
        return;
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            const def = world.rules.effect(effect.def);
            if (def.aura != AuraKind.sharesFate || !unit.auras.any!((ref const other) => shareTag(def.affects, world.rules.spell(other.spell).tags)))
                continue;
            Hit back = {source: unit.id, target: hit.source, spell: aura.spell, schools: world.rules.spell(aura.spell).schools, defense: Defense.magic,
                outcome: Outcome.hit, periodic: true, measured: true, amount: lost * effect.amount / 100};
            apply(world, back);
            return;
        }
}

/// The wounded of the caster's side within the spell's range share it, but nobody whom no healing reaches: their share would be lost. Whoever is tied to the caster needs neither range nor sight: the tie has its own.
void healFriends(World world, const ref Unit caster, const ref SpellDef spell, const ref SpellEffectDef effect, double amount)
{
    UnitId[] wounded;
    foreach (ref unit; world.units)
        if (unit.alive && unit.side == caster.side && !isShutOut(world, unit) && unit.health < cast(int) unit.stat(Stat.maxHealth)
            && (effect.affects.length ? wearsFrom(world, caster.id, unit, effect.affects) != 0 : distance(caster, unit) <= spell.range && isClear(world, caster, unit)))
            wounded ~= unit.id;
    if (!wounded.length && hasAura(world, caster, AuraKind.keepsSpare))     // then everybody gets a shield of it
        foreach (ref unit; world.units)
            if (mayHelp(caster, unit) && !isShutOut(world, unit) && distance(caster, unit) <= spell.range && isClear(world, caster, unit))
                wounded ~= unit.id;
    foreach (id; wounded)
        heal(world, caster.id, world.unit(id), spell.id, amount / wounded.length, Outcome.hit, false);
}

/// How much more a heal does to whoever has been prepared for it. That is used up if the heal says so.
double preparedFactor(World world, UnitId caster, ref Unit unit, const ref SpellEffectDef effect)
{
    const found = effect.prepared || effect.perAura ? wearsFrom(world, caster, unit, effect.affects) : 0;
    if (!found)
        return 1;
    double factor = effect.prepared ? effect.prepared : 1;
    if (effect.perAura)
        foreach (ref aura; unit.auras)
            if (aura.id == found)
                factor += effect.perAura * aura.stacks / effect.min;
    if (effect.usesUp)
        removeAura(world, unit, found, AuraEnd.removed);
    return factor;
}

/// The caster's aura with one of these tags on the unit, or 0.
private uint wearsFrom(const World world, UnitId caster, const ref Unit unit, const TagId[] tags)
{
    foreach (ref aura; unit.auras)
        if (aura.caster == caster && shareTag(tags, world.rules.spell(aura.spell).tags))
            return aura.id;
    return 0;
}

/// Before the amounts of a defence are known: is there anybody to share it with? What it loses by that it loses only then.
void findsFriend(World world, ref Unit caster, const ref SpellDef spell)
{
    import engine.game.habits : rowOf;
    if (const row = rowOf(world.rules, caster, AuraKind.sharesShield, spell).row)
        caster.hasShared = friendBeside(world, caster, *row) != UnitId.init;
}

private UnitId friendBeside(const World world, const ref Unit caster, const ref SpellEffectDef row)
{
    UnitId friend;
    foreach (ref other; world.units)
        if (other.id != caster.id && other.alive && mayHelp(caster, other) && distance(caster, other) <= row.targets.radius && isClear(world, caster, other)
            && (!friend || distance(caster, other) < distance(caster, world.unit(friend))))
            friend = other.id;
    return friend;
}

/// The unit has put up its defence. The nearest friend gets a part of the same: of the shield, or of the time of what is no shield. Ours, for a spirit.
void shareShield(World world, ref Unit caster, const ref SpellDef spell)
{
    import engine.game.auras : applyAura;
    import engine.game.habits : rowOf;
    import engine.game.workings : works;
    const shares = rowOf(world.rules, caster, AuraKind.sharesShield, spell);
    const friend = shares.row ? friendBeside(world, caster, *shares.row) : UnitId.init;
    if (!friend)
        return;
    foreach (ref aura; caster.auras.dup)
        if (aura.spell == spell.id && aura.caster == caster.id)
        {
            const shields = aura.effects.any!((ref const e) => world.rules.effect(e.def).aura == AuraKind.absorb);
            auto effects = aura.effects.dup;
            foreach (ref effect; effects)
                effect.amount *= shares.row.min / 100;
            works(world, friend, shares.from, caster.id);
            applyAura(world, caster.id, world.unit(friend), spell, effects, 0, 1, true, shields ? 1 : shares.row.min / 100);
            return;
        }
}

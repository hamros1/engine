/// Ours, after Void Metamorphosis of later versions: an aura that lives on a power of its unit. It takes some of it all the time, and what draws blood
/// gives some back. While it lasts the power comes from nowhere else.
module engine.game.burning;

import engine.core.time : ticksPerSecond;
import engine.game.auras : removeAura;
import engine.game.defs;
import engine.game.events : AuraEnd;
import engine.game.powers : gain;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : countUntil;

@safe:

private const(SpellEffectDef)* burnOf(const World world, const ref Unit unit, out uint aura)
{
    foreach (ref one; unit.auras)
        foreach (i, ref effect; one.effects)
        {
            const def = &world.rules.tables.effects[effect.def.value - 1];
            if (def.aura == AuraKind.burns)
            {
                aura = one.id;
                return def;
            }
        }
    return null;
}

/// Does this spell leave its cost for its aura to burn? Not once something has taken that row away from the unit.
bool leavesCost(const World world, const ref Unit unit, const ref SpellDef spell)
{
    import engine.game.modifiers : isGone;
    if (spell.flags.has(SpellFlag.leavesCost))
        foreach (ref row; world.rules.effectsOf(spell.id))
            if (row.aura == AuraKind.burns)
                return !isGone(world.rules, unit, spell, row);
    return false;
}

bool isBurning(const World world, const ref Unit unit, Power power)
{
    uint aura;
    const burn = burnOf(world, unit, aura);
    return burn && burn.power == power;
}

void updateBurning(World world, ref Unit unit)
{
    uint aura;
    const burn = burnOf(world, unit, aura);
    if (!burn || !unit.alive)
        return;
    auto pool = &unit.powers[burn.power];
    pool.parts -= cast(long)(burn.min * powerUnit / ticksPerSecond);
    if (pool.whole)         // the crumbs of a point feed nothing
        return;
    *pool = PowerPool.init;
    removeAura(world, unit, aura, AuraEnd.expired);
}

/// This blow has cost an enemy health. Only the first of each ability feeds, also when a place or an aura of it strikes, and nothing feeds what
/// has just been used up.
void feed(World world, ref Unit source, SpellId blow)
{
    const from = source.fresh.countUntil!(ability => world.rules.strikesWith(ability, blow));
    if (from < 0)
        return;
    source.fresh = source.fresh[0 .. from] ~ source.fresh[from + 1 .. $];
    uint aura;
    const burn = burnOf(world, source, aura);
    if (burn && source.alive && source.powers[burn.power].whole)
        gain(world, source, burn.power, burn.feeds);
}

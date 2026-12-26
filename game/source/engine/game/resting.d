/// When a button that has been used is there again.
module engine.game.resting;

import engine.core.time : fromMs;
import engine.game.amounts : cooldownMs;
import engine.game.dashes : goesTwice;
import engine.game.defs : SpellDef;
import engine.game.forms : cooldownKey;
import engine.game.powers : costOf, spend;
import engine.game.unit : Cooldown, Unit;
import engine.game.world : World;
import std.algorithm : filter, min;
import std.array : array;

package void startCooldown(World world, ref Unit caster, const ref SpellDef spell) @safe
{
    uint waits;
    const own = cooldownMs(world.rules, caster, spell);
    startCooldown(world, caster, spell, goesTwice(world, caster, spell, own, waits) ? waits : own);
}

/// Also after a feint, which costs less time.
package void startCooldown(const World world, ref Unit caster, const ref SpellDef spell, uint own) @safe
{
    const now = world.now;
    caster.cooldowns = caster.cooldowns.filter!(entry => entry.ends > now).array;
    if (own)
        caster.cooldowns ~= Cooldown(cooldownKey(spell), now + fromMs(own));
}

/// The price of a spell that does nothing.
package void forfeit(World world, ref Unit caster, const ref SpellDef spell) @safe
{
    import engine.game.uses : spendUse;
    spend(world, caster, spell.power, min(costOf(world, caster, spell), caster.powers[spell.power].whole));
    spendUse(world, caster, spell);
    startCooldown(world, caster, spell);
}

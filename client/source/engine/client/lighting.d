/// Why a button lights up, and how long it stays so. Asked of the rules alone. Ours.
module engine.client.lighting;

import engine.core.time : Ticks, ticksPerSecond;
import engine.game.auras : hasAura;
import engine.game.cast_ : freeFrom, isForbidden, timesOf;
import engine.game.defs : AuraKind, SpellDef, SpellFlag, SpellProperty;
import engine.game.forms : baseOf, isLit;
import engine.game.helpless : isHelpless;
import engine.game.hit : isSure;
import engine.game.modifiers : shareTag;
import engine.game.powers : costOf;
import engine.game.unit : forever, Unit;
import engine.game.world : World;
import engine.uimodel.views : Glow;
import std.algorithm : any, canFind, clamp, max, min;

struct Light
{
    Glow glow;
    float left = 1;             /// the share of its time that is left. 1 for what does not run out
    float seconds = float.max;  /// and how long that is
    bool lucky;                 /// a charge that lit up this very button, not only a kindness to all of a kind
}

@safe:

/// Regardless of the target, and but for the ultimate of the cooldown.
Light lightOf(const World world, const ref Unit unit, const ref SpellDef spell)
{
    if (isForbidden(world, unit, spell))
        return Light.init;
    if (isGreat(world, spell) && unit.powers[spell.power].whole >= costOf(world, unit, spell) && freeFrom(world, unit, spell.id) <= world.now)
        return Light(Glow.ultimate);
    if (isLit(world, unit, spell.id))
        return lasting!((ref const def) => def.aura == AuraKind.overrides && def.triggerSpell == spell.id)(world, unit, true);
    const built = stepsTo(world, unit, spell);
    if (built[1] && built[0] == built[1] || needsAll(world, unit, spell) || !isGreat(world, spell) && paysAll(world, unit, spell))
        return Light(Glow.full);
    if (hasBonus(world, unit, spell))
        return lasting!((ref const def) => shareTag(def.affects, spell.tags)
            && (def.aura == AuraKind.sure || def.property == SpellProperty.castTime && (def.aura == AuraKind.modifierFlat || def.aura == AuraKind.modifierPercent)))(world, unit, false);
    return Light.init;
}

/// The spell does more than usual now, as its text may say.
bool isBetter(const World world, const ref Unit unit, const ref SpellDef spell)
{
    const built = stepsTo(world, unit, spell);
    return built[1] && built[0] == built[1] || hasBonus(world, unit, spell) || isLit(world, unit, spell.id);
}

/// How many stacks of the bonus there are, and how many it takes.
ubyte[2] stepsTo(const World world, const ref Unit unit, const ref SpellDef spell)
{
    ubyte[2] most;
    foreach (ref aura; unit.auras)
        foreach (ref effect; world.rules.effectsOf(aura.spell))
            if (effect.atMaxStacks && shareTag(effect.affects, spell.tags) && (!most[1] || aura.stacks == world.rules.spell(aura.spell).maxStacks))
                most = [aura.stacks, cast(ubyte) world.rules.spell(aura.spell).maxStacks];
    return most;
}

/// How far the luck that lights this button up has counted, and at how many it comes at the latest. Only for whoever counts it.
ubyte[2] luckOf(const World world, const ref Unit unit, const ref SpellDef spell)
{
    foreach (ref tally; unit.tallies)
        foreach (ref effect; world.rules.effectsOf(tally.trigger))
            if (effect.aura == AuraKind.overrides && baseOf(world.rules.spell(effect.triggerSpell)) == baseOf(spell))
                return [cast(ubyte) min(tally.count, ubyte.max), cast(ubyte) min(tally.latest, ubyte.max)];
    return [0, 0];
}

/// One of the class's ultimates.
private bool isGreat(const World world, const ref SpellDef spell)
{
    return world.rules.tables.tags.any!(row => row.great && spell.tags.canFind(row.id));
}

private bool hasBonus(const World world, const ref Unit unit, const ref SpellDef spell)
{
    return spell.castMs && !timesOf(world, unit, spell).castMs || isSure(world, unit, spell);
}

/// Enough of the power that health lost fills. What frees from a stun waits for one.
private bool paysAll(const World world, const ref Unit unit, const ref SpellDef spell)
{
    const row = world.rules.secondary(unit.class_);
    const waits = spell.flags.has(SpellFlag.usableWhileStunned) && !isHelpless(world, unit);
    // One of several points that come by themselves is nothing special.
    return row && !world.rules.powers[row.power].pointMs && !waits && spell.power == row.power && spell.cost && unit.powers[row.power].whole >= costOf(world, unit, spell);
}

/// A form that is only there while the power is full.
private bool needsAll(const World world, const ref Unit unit, const ref SpellDef spell)
{
    if (spell.formOf)
        foreach (ref aura; unit.auras)
            foreach (ref effect; world.rules.effectsOf(aura.spell))
                if (effect.triggerSpell == spell.id && effect.needsPower)
                    return effect.needsPower >= world.maximumOf(unit, world.rules.class_(unit.class_).power);
    return false;
}

/// A proc, with the time of the aura that lasts longest among those with such an effect.
private Light lasting(alias counts)(const World world, const ref Unit unit, bool lucky)
{
    Light light = {glow: Glow.proc, left: 0, seconds: 0, lucky: lucky};
    bool found;
    foreach (ref aura; unit.auras)
        if (world.rules.effectsOf(aura.spell).any!counts)
        {
            found = true;
            if (aura.ends == forever || aura.length == Ticks.init)
                return Light(Glow.proc, 1, float.max, lucky);
            const seconds = max(0, (aura.ends - world.now).count / float(ticksPerSecond));
            if (seconds >= light.seconds)
            {
                light.seconds = seconds;
                light.left = clamp(seconds * ticksPerSecond / aura.length.count, 0, 1);
            }
        }
    return found ? light : Light(Glow.proc, 1, float.max, lucky);       // a stat did it
}

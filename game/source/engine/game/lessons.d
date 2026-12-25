/// Ours, after Mahoraga in Jujutsu Kaisen: a unit that learns the kind of attack that hits it again and again. It has one ring of teeth. The same kind
/// adds a tooth, another one starts the ring again, and a full ring that is broken leaves its unit open.
module engine.game.lessons;

import engine.core.flags : Flags;
import engine.core.time : fromMs;
import engine.game.auras : removeAura;
import engine.game.damage : Hit;
import engine.game.defs;
import engine.game.events : AuraEnd;
import engine.game.hit : isOpen;
import engine.game.launch : trigger;
import engine.game.rules : Rules;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, canFind, filter;
import std.array : array;

@safe:

enum uint whole = 10_000;       /// parts of a blow

/// Null for whoever does not learn.
const(LessonDef)* lessonOf(const World world, const ref Unit unit)
{
    foreach_reverse (i, ref row; world.rules.tables.lessons)
        if (unit.auras.any!((ref const aura) => aura.spell == row.spell))
            return &world.rules.tables.lessons[i];
    return null;
}

/// The aura of what it knows now. Never more than one.
const(Aura)* learntBy(const World world, const ref Unit unit)
{
    foreach (i, ref aura; unit.auras)
        if (world.rules.tables.lessonKinds.any!((ref const row) => row.learnt == aura.spell))
            return &unit.auras[i];
    return null;
}

/// The aura that this blow teaches, or none. Bleeding and poison teach nothing, but what somebody goes on holding does.
SpellId taughtBy(const World world, const ref Hit hit)
{
    if (!hit.spell || hit.periodic && !world.rules.spell(hit.spell).flags.has(SpellFlag.channelled))
        return SpellId.init;
    foreach (ref row; world.rules.tables.spellKinds)
        if (row.spell == hit.spell && row.kind)
            foreach (ref kind; world.rules.tables.lessonKinds)
                if (kind.id == row.kind)
                    return kind.learnt;
    return SpellId.init;
}

/// With so many teeth its ring is full.
uint teethOf(const World world, const ref LessonDef row, SpellId learnt)
{
    return row.teeth ? row.teeth : world.rules.spell(learnt).maxStacks;
}

bool isFull(const World world, const ref LessonDef row, const Aura* aura)
{
    return aura && aura.stacks >= teethOf(world, row, aura.spell);
}

/// How much of this blow gets through, of whole.
uint through(const World world, const ref Unit unit, const ref Hit hit)
{
    const row = lessonOf(world, unit);
    if (!row || hit.periodic && !taughtBy(world, hit) || isOpen(world, unit))
        return whole;
    const great = hit.spell && world.rules.spell(hit.spell).openFactor > 1;
    const knows = learntBy(world, unit);
    const teeth = knows && taughtBy(world, hit) == knows.spell ? knows.stacks : 0;
    return (100 - teeth * row.eachPercent) * (great ? row.closedPercent : 100);
}

/// After this blow has done its damage.
void learn(World world, ref Unit unit, const ref Hit hit)
{
    const row = lessonOf(world, unit);
    const taught = row ? taughtBy(world, hit) : SpellId.init;
    if (!taught || isOpen(world, unit))
        return;
    const knows = learntBy(world, unit);
    if (knows && knows.spell == taught)
    {
        if (world.now - (knows.ends - knows.length) < fromMs(row.sameMs))
            return;
    }
    else if (isFull(world, *row, knows))
        return open(world, unit, row.gap);
    else if (knows)
        removeAura(world, unit, knows.id, AuraEnd.replaced);
    import engine.game.brim : fill, hold;
    if (isFull(world, *row, knows) && knows.stacks < world.rules.spell(taught).maxStacks)
        return hold(world, unit, taught);
    trigger(world, unit, taught, unit.id);
    if (isFull(world, *row, learntBy(world, unit)))
        fill(world, unit, *row, hit.source);
}

/// A spell that reaches a unit without hurting it. If it has a kind it teaches, and helps to stop a cast, as a blow does. One that hurts later has its
/// own rules, see taughtBy.
void touch(World world, ref Unit unit, const ref SpellDef spell, UnitId source)
{
    import engine.game.kindstops : strike;
    if (!world.rules.tables.spellKinds.any!((ref const row) => row.spell == spell.id && row.kind) || hurts(world.rules, spell.id))
        return;
    const Hit hit = {source: source, target: unit.id, spell: spell.id, schools: spell.schools};
    strike(world, unit, hit);
    learn(world, unit, hit);
}

/// Does this spell itself take health from others, now or over time?
bool hurts(const Rules rules, SpellId spell)
{
    return rules.effectsOf(spell).any!((ref const row) => row.targets.shape != Shape.caster && (row.kind == EffectKind.schoolDamage
        || row.kind == EffectKind.weaponDamage || row.kind == EffectKind.bleedOut || row.aura == AuraKind.periodicDamage));
}

/// The ring goes with the stun that this is, see auraBreaks.
private void open(World world, ref Unit unit, SpellId how)
{
    trigger(world, unit, how, unit.id);
}

/// What an enemy lays on a unit, before it takes hold. Leaves the effects that the unit cannot shake off. False when none is left.
bool takesHold(World world, ref Unit unit, const ref SpellDef spell, ref AuraEffect[] effects)
{
    static bool stops(AuraKind kind)
    {
        return kind == AuraKind.stun || kind == AuraKind.pacifySilence;
    }

    if (effects.any!((ref const e) => stops(world.rules.effect(e.def).aura)))
        if (const row = lessonOf(world, unit))
            if (isFull(world, *row, learntBy(world, unit)))
                open(world, unit, row.broken);
    Flags!Mechanic immune;
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
            if (world.rules.effect(effect.def).aura == AuraKind.mechanicImmunity)
                immune.bits |= world.rules.effect(effect.def).mechanics.bits;
    if (immune.has(spell.mechanic))
        return false;
    effects = effects.filter!((ref e) => !immune.has(mechanicOf(world.rules.effect(e.def).aura))).array;
    return effects.length > 0;
}

/// Not every hold of ours names its mechanic, since no stat makes it shorter.
private Mechanic mechanicOf(AuraKind kind) pure nothrow @nogc
{
    switch (kind)
    {
        case AuraKind.stun: return Mechanic.stun;
        case AuraKind.lost: return Mechanic.lost;
        case AuraKind.root, AuraKind.hold: return Mechanic.root;
        case AuraKind.speedDown: return Mechanic.snare;
        case AuraKind.silence, AuraKind.pacifySilence: return Mechanic.silence;
        default: return Mechanic.none;
    }
}

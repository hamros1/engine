/// Ours, after OVERRIDE_ACTIONBAR_SPELLS, aura 332 of later versions: one button that is another spell from so much power on, or by a talent.
/// Whoever presses it names the button. What it is now is asked when it is tried, and again when it has waited.
module engine.game.forms;

import engine.game.defs;
import engine.game.rules : Rules;
import engine.game.spirits : spiritOf;
import engine.game.unit : Unit;
import engine.game.world : World;

@safe:

/// The spell on the button: the one that cooldowns and stored uses belong to.
SpellId baseOf(const ref SpellDef spell) pure nothrow @nogc
{
    return spell.formOf ? spell.formOf : spell.id;
}

/// What the cooldown of this spell counts for: the button, or only this form of it.
SpellId cooldownKey(const ref SpellDef spell) pure nothrow @nogc
{
    return spell.flags.has(SpellFlag.ownCooldown) ? spell.id : baseOf(spell);
}

private bool isButton(const Rules rules, SpellId id, SpellId base) pure
{
    return id == base || rules.spell(id).formOf == base;
}

/// Which form wins of those that need as much power: what lasts loses to a state that ends, that to what lights the button up once,
/// and all to what the button itself has left behind. Never the order of the auras alone, which a client does not know.
private uint rankOf(const ref SpellDef from, SpellId button) pure nothrow @nogc
{
    return baseOf(from) == button ? 3 : from.charges ? 2 : from.durationMs ? 1 : 0;
}

/// What the button of this spell is for the unit now. If that cannot be paid for, it is the quick form that an aura has for that case.
SpellId current(const World world, const ref Unit unit, SpellId id)
{
    const usual = usualOf(world.rules, unit, id);
    if (!world.rules.exists(id) || !isEmpty(world, unit, world.rules.spell(usual)))
        return usual;
    const base = baseOf(world.rules.spell(id));
    SpellId quick = usual;
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            ref const def = world.rules.effect(effect.def);
            if (!def.whenEmpty || world.rules.spell(def.triggerSpell).formOf != base)
                continue;
            if (def.insteadOf == usual)         // the one for this very form
                return def.triggerSpell;
            if (!def.insteadOf)
                quick = def.triggerSpell;
        }
    return quick;
}

/// Too few stored uses, or too little of its power. A cooldown, a lock and whatever else keeps the unit from it are something else.
private bool isEmpty(const World world, const ref Unit unit, const ref SpellDef spell)
{
    import engine.game.powers : costOf;
    import engine.game.uses : stored;
    return spell.maxUses && stored(unit, spell).count < spell.takesUses || unit.powers[spell.power].whole < costOf(world, unit, spell);
}

/// Is this the quick form that the unit's button has while the other cannot be paid for?
bool isStandIn(const World world, const ref Unit unit, SpellId form)
{
    return isStandIn(world.rules, unit, form);
}

private bool isStandIn(const Rules rules, const ref Unit unit, SpellId form)
{
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            ref const def = rules.effect(effect.def);
            if (def.whenEmpty && def.triggerSpell == form)
                return true;
        }
    return false;
}

/// From how far away the unit leaps with this, with what changes its reach. A quick form that leaps does so from as far as what it stands in for,
/// also with what makes only that one reach further.
float leapOf(const Rules rules, const ref Unit unit, const ref SpellDef spell)
{
    import engine.game.modifiers : modified;
    import std.algorithm : max;
    if (!spell.leapsFrom)
        return 0;
    float of(const ref SpellDef one) => cast(float) modified(rules, unit, one, SpellProperty.range, one.leapsFrom);
    if (!isStandIn(rules, unit, spell.id))
        return of(spell);
    const usual = &rules.spell(usualOf(rules, unit, spell.id));
    return usual.leapsFrom ? max(of(spell), of(*usual)) : of(spell);
}

/// The form that needs the most power wins, then the higher rank, then the later spell. An aura can also lead back to the button's first spell.
private SpellId usualOf(const Rules rules, const ref Unit unit, SpellId id)
{
    if (!rules.exists(id))
        return id;
    const base = baseOf(rules.spell(id));
    const whole = unit.powers[rules.class_(unit.class_).power].whole;
    SpellId best = base;
    long[3] highest = -1;
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            ref const def = rules.effect(effect.def);
            if (def.aura != AuraKind.overrides || def.insteadOf || def.whenEmpty || whole < def.needsPower || !isButton(rules, def.triggerSpell, base))
                continue;
            const rank = rankOf(rules.spell(aura.spell), base);
            const long[3] mine = [def.needsPower, rank, rank ? aura.spell.value : 0];     // passives lie in the same order everywhere
            if (mine[] >= highest[])
            {
                best = def.triggerSpell;
                highest = mine;
            }
        }
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
            if (rules.effect(effect.def).insteadOf == best && !rules.effect(effect.def).whenEmpty)
                return rules.effect(effect.def).triggerSpell;
    return best;
}

/// A form that is there for one use, because something has happened.
bool isLit(const World world, const ref Unit unit, SpellId form)
{
    return isLit(world.rules, unit, form);
}

bool isLit(const Rules rules, const ref Unit unit, SpellId form)
{
    foreach (ref aura; unit.auras)
        if (rules.spell(aura.spell).charges)
            foreach (ref effect; rules.effectsOf(aura.spell))
                if (effect.aura == AuraKind.overrides && effect.triggerSpell == form)
                    return true;
    return false;
}

/// What a button can be, and the least power for it.
struct Form
{
    SpellId spell;
    uint from;
    bool whenEmpty;         /// only while the button cannot be paid for
}

/// The other spells that this button can be for the unit, with more or less power than it has now.
Form[] othersOf(const World world, const ref Unit unit, SpellId id)
{
    const rules = world.rules;
    if (!rules.exists(id))
        return null;
    const base = baseOf(rules.spell(id));
    Form[] all;
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            const def = rules.effect(effect.def);
            if (def.aura == AuraKind.overrides && rules.spell(def.triggerSpell).formOf == base && def.triggerSpell != id)
                all ~= Form(def.triggerSpell, def.needsPower, def.whenEmpty);
        }
    if (base != id)
        all ~= Form(base);
    return all;
}

/// A button that a passive changes, and what it becomes.
struct Change
{
    SpellId button;
    Form to;
}

/// The buttons that this passive changes, in the order of its rows, whoever has it. It can also lead back to a button's first spell.
Change[] changesOf(const Rules rules, SpellId passive) pure
{
    Change[] all;
    foreach (ref def; rules.effectsOf(passive))
        if (def.aura == AuraKind.overrides)
            all ~= Change(baseOf(rules.spell(def.triggerSpell)), Form(def.triggerSpell, def.needsPower, def.whenEmpty));
    return all;
}

/// Does the unit have this button, from its class, from a talent or from what it is using?
bool hasButton(const World world, const ref Unit unit, SpellId base)
{
    const rules = world.rules;
    if (!rules.exists(base) || rules.isPassive(base))
        return false;
    if (unit.lent == base)
        return true;
    foreach (ref row; rules.tables.classSpells)
        if (row.class_ == unit.class_ && row.spell == base && row.level <= unit.level)
            return true;
    foreach (id; unit.talents)
        if (rules.talent(id).spell == base)
            return !spiritOf(rules, id) || !unit.asleep;
    return false;
}

/// What has a cooldown of its own: those buttons, and each form of them that does not share the button's.
SpellId[] timedOf(const Rules rules, ClassId class_, ubyte level) pure
{
    import std.algorithm : canFind;
    auto all = buttonsOf(rules, class_, level);
    const buttons = all.length;
    foreach (ref spell; rules.tables.spells)
        if (spell.formOf && spell.flags.has(SpellFlag.ownCooldown) && all[0 .. buttons].canFind(spell.formOf))
            all ~= spell.id;
    return all;
}

/// Every button that a unit of this class can ever have. Those of talents come last.
SpellId[] buttonsOf(const Rules rules, ClassId class_, ubyte level) pure
{
    import std.algorithm : canFind;
    SpellId[] all;
    foreach (ref row; rules.tables.classSpells)
        if (row.class_ == class_ && row.level <= level && !rules.isPassive(row.spell))
            all ~= row.spell;
    foreach (ref row; rules.tables.talents)
        if ((!row.class_ || row.class_ == class_) && !rules.isPassive(row.spell) && !all.canFind(row.spell))
            all ~= row.spell;
    return all;
}

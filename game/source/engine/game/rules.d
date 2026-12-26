/// The tables, checked and indexed. Shared by every match and never changed.
module engine.game.rules;

import engine.game.defs;
import std.algorithm : canFind, filter;
import std.array : array;
import std.conv : text;

/// Does the player's own direction count for a path that goes this way?
bool isSteered(DisplaceDirection way) pure nothrow @nogc @safe
{
    return way == DisplaceDirection.fromInput || way == DisplaceDirection.asRunning || way == DisplaceDirection.toWall;
}

bool isSteered(const SpellEffectDef* path) pure nothrow @nogc @safe
{
    return path && isSteered(path.direction);
}

/// The tables contradict themselves.
final class RulesException : Exception
{
    this(string message) pure @safe
    {
        super(message);
    }
}

final class Rules
{
    Tables tables;
    CombatRulesDef combat;
    TuningDef tuning;
    MovementDef movement;
    PowerDef[Power.max + 1] powers;
    // By the number of the spell, since every step asks for them thousands of times. A spell beyond the end has none.
    private uint[] spellAt;         /// its place in tables.spells and one more, 0 for none
    private SpellEffectDef[][] effectsBySpell;
    private SpellProcDef[][] procsBySpell;
    private SpellZoneDef[][] zonesBySpell;
    private PowerStepDef[][ClassId] stepsByClass;
    private TagId[][SpellId][ClassId] kindsByButton;
    private SpellId[SpellId] buttonByPart;
    private bool[SpellId] forEmpty;

    this(Tables tables) @safe
    {
        this.tables = tables;
        foreach (i, ref spell; tables.spells)
            placeFor(spellAt, spell.id) = cast(uint) i + 1;
        foreach (ref effect; tables.effects)
            placeFor(effectsBySpell, effect.spell) ~= effect;
        foreach (ref proc; tables.procs)
            placeFor(procsBySpell, proc.spell) ~= proc;
        foreach (ref zone; tables.zones)
            placeFor(zonesBySpell, zone.spell) ~= zone;
        if (tables.combatRules.length != 1)
            throw new RulesException("combat_rules must have exactly one row");
        combat = tables.combatRules[0];
        if (tables.tuning.length != 1)
            throw new RulesException("tuning must have exactly one row");
        tuning = tables.tuning[0];
        if (tables.movement.length != 1)
            throw new RulesException("movement must have exactly one row");
        movement = tables.movement[0];
        foreach (power; tables.powers)
            powers[power.power] = power;
        foreach (ref row; tables.classes)
        {
            const own = row.id, power = row.power;
            auto steps = tables.powerSteps.filter!(step => step.class_ == own).array;
            stepsByClass[own] = steps.length ? steps : tables.powerSteps.filter!(step => !step.class_ && step.power == power).array;
        }
        foreach (ref row; tables.classButtons)
            kindsByButton.require(row.class_).require(row.spell) ~= row.tag;
        foreach (ref row; tables.effects)
            if (row.whenEmpty)
                forEmpty[row.triggerSpell] = true;
        foreach (ref row; tables.buttonParts)
            buttonByPart[row.spell] = row.button;
        import engine.game.rulecheck : check;
        check(this);
        import engine.game.buttons : checkButtons;
        checkButtons(this);
        import engine.game.spiritcheck : checkSpirits;
        checkSpirits(this);
        import engine.game.luck : checkLuck;
        import engine.game.nearness : checkNearness;
        import engine.game.leaning : checkLeaning;
        checkLeaning(this);
        checkLuck(this);
        checkNearness(this);
    }

@safe:

    ref const(SpellDef) spell(SpellId id) const pure
    {
        if (exists(id))
            return tables.spells[spellAt[id.value] - 1];
        throw new RulesException(text("no spell ", id.value));
    }

    const(SpellEffectDef)[] effectsOf(SpellId id) const pure
    {
        return id.value < effectsBySpell.length ? effectsBySpell[id.value] : null;
    }

    /// Rows are numbered from 1 in order.
    ref const(SpellEffectDef) effect(EffectId id) const pure
    {
        return tables.effects[id.value - 1];
    }

    const(SpellProcDef)[] procsOf(SpellId id) const pure
    {
        return id.value < procsBySpell.length ? procsBySpell[id.value] : null;
    }

    /// Rows are numbered from 1 in order.
    ref const(SpellZoneDef) zone(ZoneDefId id) const pure
    {
        return tables.zones[id.value - 1];
    }

    const(SpellZoneDef)[] zonesOf(SpellId id) const pure
    {
        return id.value < zonesBySpell.length ? zonesBySpell[id.value] : null;
    }

    /// What the button of this spell is for that class. A form is what its button is.
    const(TagId)[] kindsOf(ClassId class_, const ref SpellDef spell) const pure
    {
        if (auto own = class_ in kindsByButton)
            if (auto found = (spell.formOf ? spell.formOf : spell.id) in *own)
                return *found;
        return null;
    }

    /// What it does on its way, or null.
    const(SpellPathDef)* pathOf(SpellId id) const pure
    {
        foreach (i, ref row; tables.paths)
            if (row.spell == id)
                return &tables.paths[i];
        return null;
    }

    /// What the power of this class does to its unit.
    const(PowerStepDef)[] stepsOf(ClassId id) const pure
    {
        if (auto found = id in stepsByClass)
            return *found;
        return null;
    }

    /// Null for a number that is nobody's: it can come from a player.
    const(TalentDef)* findTalent(TalentId id) const pure
    {
        foreach (i, ref row; tables.talents)
            if (row.id == id)
                return &tables.talents[i];
        return null;
    }

    ref const(TalentDef) talent(TalentId id) const pure
    {
        if (const found = findTalent(id))
            return *found;
        throw new RulesException(text("no talent ", id.value));
    }

    ref const(TalentRowDef) talentRow(TalentRowId id) const pure
    {
        foreach (ref row; tables.talentRows)
            if (row.id == id)
                return row;
        throw new RulesException(text("no talent row ", id.value));
    }

    bool exists(SpellId id) const pure
    {
        return id.value < spellAt.length && spellAt[id.value] != 0;
    }

    ref const(ClassDef) class_(ClassId id) const pure
    {
        foreach (ref row; tables.classes)
            if (row.id == id)
                return row;
        throw new RulesException(text("no class ", id.value));
    }

    ref const(DiminishingGroupDef) diminishing(DiminishingId id) const pure
    {
        foreach (ref row; tables.diminishingGroups)
            if (row.id == id)
                return row;
        throw new RulesException(text("no diminishing group ", id.value));
    }

    /// The class's own value, without gear, talents or conversions.
    double classStat(ClassId class_, ubyte level, Stat stat) const pure
    {
        foreach (ref row; tables.classStats)
            if (row.class_ == class_ && row.level == level && row.stat == stat)
                return row.value;
        return 0;
    }

    /// How much wider than a person this class is.
    float moreReach(ClassId class_) const pure
    {
        foreach (ref row; tables.creatures)
            if (row.class_ == class_)
                return row.reach;
        return 0;
    }

    /// Null when the hand is empty.
    const(WeaponDef)[] weapon(ClassId class_, Hand hand) const pure
    {
        foreach (i, ref row; tables.weapons)
            if (row.class_ == class_ && row.hand == hand)
                return tables.weapons[i .. i + 1];
        return null;
    }

    bool isPassive(SpellId id) const pure
    {
        return spell(id).flags.has(SpellFlag.passive);
    }

    /// Does it lay a place under its target?
    private bool liesUnderTarget(SpellId id) const pure
    {
        return zonesOf(id).canFind!(zone => zone.start == ZoneStart.launched && zone.place == ZonePlace.target);
    }

    /// Does it do anything to an enemy?
    bool isHarmful(SpellId id) const pure
    {
        if (liesUnderTarget(id))
            return true;
        foreach (ref effect; effectsOf(id))
            if (effect.targets.shape == Shape.target || effect.targets.shape == Shape.circle || effect.targets.shape == Shape.zone || effect.targets.shape == Shape.ahead || effect.targets.shape == Shape.line)
                return true;
        return false;
    }

    /// Is it the quick form of a button that cannot be paid for?
    bool isForEmpty(SpellId id) const pure
    {
        return (id in forEmpty) !is null;
    }

    /// The button that this spell belongs to, or itself. A form is a button of its own here.
    SpellId partOf(SpellId id) const pure
    {
        return buttonByPart.get(id, id);
    }

    /// The spells through which it can hurt somebody: itself, what its auras set off, and what its places do.
    bool strikesWith(SpellId id, SpellId blow) const pure
    {
        import std.algorithm : any, among;
        return id == blow || effectsOf(id).any!(row => row.triggerSpell == blow && row.aura != AuraKind.overrides)
            || zonesOf(id).any!(zone => blow.among(zone.enemySpell, zone.litSpell, zone.endSpell, zone.touchSpell, zone.crossSpell, zone.useSpell) > 0);
    }

    /// Does it find its enemies behind walls and in smoke?
    bool isEverywhere(SpellId id) const pure
    {
        return effectsOf(id).canFind!((ref const effect) => effect.targets.everywhere);
    }

    /// Is it for a chosen friend?
    bool helps(SpellId id) const pure
    {
        foreach (ref effect; effectsOf(id))
            if (effect.targets.shape == Shape.ally || effect.direction == DisplaceDirection.towardAlly)
                return true;
        return false;
    }

    /// Is it for a friend who has fallen?
    bool raises(SpellId id) const pure
    {
        return effectsOf(id).canFind!((ref const effect) => effect.kind == EffectKind.raise);
    }

    const(SpellEffectDef)* displacement(SpellId id) const pure @safe
    {
        const rows = effectsOf(id);
        return rows.length && rows[0].kind == EffectKind.displace ? &rows[0] : null;
    }

    bool forcesTarget(SpellId id) const pure @safe
    {
        const rows = effectsOf(id);
        return rows.length && rows[0].direction == DisplaceDirection.awayFromCaster;
    }

    bool needsTarget(SpellId id) const pure
    {
        if (liesUnderTarget(id))
            return true;
        foreach (ref effect; effectsOf(id))
            if (effect.targets.shape == Shape.target || effect.targets.shape == Shape.line || effect.targets.shape == Shape.ally || effect.targets.shape == Shape.zone || effect.direction == DisplaceDirection.towardTarget ||
                effect.direction == DisplaceDirection.throughTarget || effect.direction == DisplaceDirection.towardAlly ||
                effect.direction == DisplaceDirection.awayFromTarget)
                return true;
        foreach (ref zone; zonesOf(id))
            if (zone.place == ZonePlace.target)
                return true;
        return false;
    }

    const(PowerGainDef)* secondary(ClassId owner) const pure
    {
        foreach (i, ref row; tables.powerGains)
            if (row.class_ == owner)
                return &tables.powerGains[i];
        return null;
    }

    /// The movement key is separate from the bar.
    SpellId directionalSpell(ClassId owner, ubyte level) const pure
    {
        foreach (ref row; tables.classSpells)
            if (row.class_ == owner && row.level <= level)
                if (auto effect = displacement(row.spell))
                    if (effect.direction == DisplaceDirection.fromInput)
                        return row.spell;
        return SpellId.init;
    }
}

/// Where this spell's own part of the list is. The list grows as far as that, so a number that is far too large is refused.
private ref T placeFor(T)(ref T[] list, SpellId id) pure @safe
{
    enum most = ushort.max;     // ours, many times what there is
    if (id.value > most)
        throw new RulesException(text("the number of spell ", id.value, " is out of range, the largest is ", most));
    if (list.length <= id.value)
        list.length = id.value + 1;
    return list[id.value];
}

@safe unittest // 65535 is the last. The one after it, and the largest that there can be, are named and nothing grows
{
    import std.exception : collectExceptionMsg;

    int[] list;
    placeFor(list, SpellId(65_535)) = 7;
    assert(list.length == 65_536 && list[$ - 1] == 7);
    assert(collectExceptionMsg(placeFor(list, SpellId(65_536))) == "the number of spell 65536 is out of range, the largest is 65535");
    assert(collectExceptionMsg(placeFor(list, SpellId(uint.max))) == "the number of spell 4294967295 is out of range, the largest is 65535");
    assert(list.length == 65_536);
}

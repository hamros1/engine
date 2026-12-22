/// The stats, and the records that give a class its own and turn one into another.
module engine.game.statdefs;

import engine.core.table : Key, Numbered, Optional, Ref, Table;
import engine.game.defs : ClassDef, ClassId;

/// In the order in which they are computed: a conversion may only lead from one layer to a later one.
enum Stat : ubyte
{
    strength, agility, stamina, intellect, spirit,
    body, force, speed, control,        /// ours, with spirit: 1 to 10, and 5 is ordinary
    hitRating, critRating, hasteRating, resilienceRating,
    attackPower, spellPower,
    maxHealth, maxMana, armour, meleeHit, spellHit, meleeCrit, spellCrit,
    meleeSpeed, castSpeed, dodge, parry, resilience,
    /// Ours, in percent more or less than ordinary. A class without them has 0, and nothing changes.
    runBonus, blowHaste, castHaste, holdResist, powerBonus, forceBonus,
}

ubyte layerOf(Stat stat) pure nothrow @nogc @safe
{
    if (stat <= Stat.control)
        return 0;
    if (stat <= Stat.resilienceRating)
        return 1;
    return stat <= Stat.spellPower ? 2 : 3;
}

/// A class's own value of one stat at one level, without gear.
@Table("class_stats") struct ClassStatDef
{
    @Key @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    ubyte level;
    Stat stat;
    float value = 0;
}

enum StatPart : ubyte { all, own, bonus }

@Table("stat_conversions") struct StatConversionDef
{
    @Key @Numbered uint id;
    @Optional @Ref!ClassDef ClassId class_;     /// 0: every class
    Stat from, to;
    StatPart part;              /// own: the class's value only. bonus: the rest
    float above = 0;            /// counts only what exceeds this
    float around = 0;           /// ours, instead of above: counts from this in both directions. A unit without the stat gets nothing
    float perPoint = 0;
    bool diminished;            /// goes through the class's row in stat_limits
}

/// Diminished gains x become limit * x / (x + limit * k).
@Table("stat_limits") struct StatLimitDef
{
    @Key @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    Stat stat;
    float limit = 0, k = 1;
}

/// Stands in for equipment until there are items.
@Table("loadout_stats") struct LoadoutStatDef
{
    @Key @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    Stat stat;
    float value = 0;
}

/// The records of the data tables. What a class, a spell or a number is, is written in data/, not here.
module engine.game.defs;

import engine.core.flags : Flags;
import engine.core.ids : Id;
import engine.core.table : Key, MaxLength, Numbered, Optional, Ref, Table;

alias ClassId = Id!"class";
alias SpellId = Id!"spell";
alias TagId = Id!"spell tag";
alias DiminishingId = Id!"diminishing group";
alias EffectId = Id!"spell effect";
alias ModeId = Id!"match mode";

enum School : ubyte { physical, holy, fire, nature, frost, shadow, arcane }
alias Schools = Flags!School;

enum Power : ubyte { mana, energy }

/// What can avoid a spell.
enum Defense : ubyte { none, magic, melee }

enum Mechanic : ubyte { none, stun, root, snare, bleed }

/// In the order in which they are computed: a conversion may only lead from one layer to a later one.
enum Stat : ubyte
{
    strength, agility, stamina, intellect, spirit,
    hitRating, critRating, hasteRating, resilienceRating,
    attackPower, spellPower,
    maxHealth, maxMana, armour, meleeHit, spellHit, meleeCrit, spellCrit,
    meleeSpeed, castSpeed, dodge, parry, resilience,
}

ubyte layerOf(Stat stat) pure nothrow @nogc @safe
{
    if (stat <= Stat.spirit)
        return 0;
    if (stat <= Stat.resilienceRating)
        return 1;
    return stat <= Stat.spellPower ? 2 : 3;
}

@Table("classes") struct ClassDef
{
    @Key ClassId id;
    Power power;
}

@Table("powers") struct PowerDef
{
    @Key uint id;
    Power power;
    uint maximum;               /// 0: the stat maxMana
    float perSecond = 0;
    float spiritFactor = 0;     /// per second: this times spirit times the root of intellect
    uint pauseAfterSpendMs;     /// the part from spirit stops for this long after spending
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

enum Hand : ubyte { main, off }

@Table("loadout_weapons") struct WeaponDef
{
    @Key @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    Hand hand;
    uint speedMs;
    uint normalizedSpeedMs;     /// used by abilities instead of the real speed
    float damageMin = 0, damageMax = 0;
}

/// A label that modifiers and procs look for, such as "finishers".
@Table("spell_tags") struct SpellTagDef
{
    @Key TagId id;
}

@Table("diminishing_groups") struct DiminishingGroupDef
{
    @Key DiminishingId id;
    uint resetMs;               /// counted from the end of the last one
    uint limitMs;               /// no single use lasts longer
    @MaxLength(8) float[] shares;   /// of the duration: first use, second use, ... then immune
}

enum SpellFlag : ubyte
{
    passive,            /// always on, from the moment the unit exists
    meleeRange,
    facesTarget,
    needsStealth,
    outOfCombat,
    keepsStealth,       /// casting it does not break auras that end with a cast
    silenceable,        /// an interrupt stops it and locks its schools
    finisher,           /// spends all combo points, and needs one
    refundOnMiss,
    stopsAttack,        /// ends the caster's own auto attack
    clearsImmune,       /// removes harmful auras of the schools it makes immune to
}

enum CastBreak : ubyte { move, damageDelays }

enum AuraBreak : ubyte { casting, attack, damage }

@Table("spells") struct SpellDef
{
    @Key SpellId id;
    Schools schools;
    Defense defense;
    Mechanic mechanic;
    @Optional @Ref!DiminishingGroupDef DiminishingId diminishing;
    ubyte baseLevel, maxLevel;  /// the levels between which perLevel adds up

    Power power;
    uint cost;
    float costPercent = 0;      /// of the class's own maximum mana
    uint castMs, cooldownMs, globalCooldownMs;
    float range = 0;
    float projectileSpeed = 0;  /// 0: arrives at once

    uint durationMs;            /// 0 on an aura: until removed
    uint durationMaxMs;         /// with 5 combo points
    float breakDamageShare = 0; /// the aura ends after this share of maximum health in damage
    Flags!SpellFlag flags;
    Flags!CastBreak castBreaks;
    Flags!AuraBreak auraBreaks;
    @Ref!SpellTagDef @Optional @MaxLength(16) TagId[] tags;
}

/// A kind without a handler in effects.d does not compile.
enum EffectKind : ubyte
{
    none, schoolDamage, weaponDamage, applyAura, energize, addComboPoints, interruptCast,
    sanctuary, removeMechanics,
}

enum AuraKind : ubyte
{
    none, periodicDamage, stun, root, speedUp, speedDown, stealth, absorb, schoolImmunity,
    modStat, modStatPercent, modDamageDonePercent, modifierFlat, modifierPercent,
}

enum SpellProperty : ubyte { damage, periodicDamage, cost, castTime, cooldown, critChance, pushback }

enum Shape : ubyte { caster, target, circle }

struct TargetRule
{
    Shape shape;
    float radius = 0;           /// of a circle around the caster, which takes every enemy
}

@Table("spell_effects") struct SpellEffectDef
{
    @Key @Numbered EffectId id;
    @Ref!SpellDef SpellId spell;
    EffectKind kind;
    AuraKind aura;
    TargetRule targets;
    float min = 0, max = 0;
    float perLevel = 0, perComboPoint = 0;
    float spellPowerShare = 0;
    float attackPowerPerComboMin = 0, attackPowerPerComboMax = 0;
    bool spreadsAttackPower;    /// that share is for the whole duration, not for each period
    uint periodMs;

    Schools schools;            /// absorb, schoolImmunity, modDamageDonePercent
    Stat stat;                  /// modStat, modStatPercent
    Power power;                /// energize
    SpellProperty property;     /// modifierFlat, modifierPercent
    @Ref!SpellTagDef @Optional @MaxLength(16) TagId[] affects;  /// modifiers: spells with any of these
    Flags!Mechanic mechanics;   /// removeMechanics
}

/// While its spell is on a unit, that unit's spells may trigger another.
@Table("spell_procs") struct SpellProcDef
{
    @Key @Numbered uint id;
    @Ref!SpellDef SpellId spell;        /// the aura
    @Ref!SpellDef SpellId trigger;
    @Ref!SpellTagDef @MaxLength(16) TagId[] tags;   /// when a spell with any of these lands
    bool harmfulOnly;
    float chance = 0;                   /// in percent
    float chancePerComboPoint = 0;
}

@Table("class_spells") struct ClassSpellDef
{
    @Key @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    @Ref!SpellDef SpellId spell;
    ubyte level = 1;
}

/// One row: the numbers that are constants in WoW's code.
@Table("combat_rules") struct CombatRulesDef
{
    @Key uint id;
    float combatReach = 0;              /// of one unit
    float meleeReachExtra = 0, meleeReachMin = 0;
    float swingArc = 0, castArc = 0;    /// in degrees, the attacker facing the victim
    uint swingGapMs;                    /// between the two hands

    float meleeMiss = 0, dualWieldMiss = 0, spellMiss = 0;  /// percent, at equal level
    float meleeCritFactor = 0, spellCritFactor = 0;
    float resilienceDamage = 0;         /// percent less damage for each percent of resilience
    float resilienceCritDamage = 0, resilienceCritDamageMax = 0;
    float armourConstant = 0, armourMax = 0;    /// armour / (armour + constant), at level 80
    float attackPowerPerDps = 0;
    float offHandShare = 0;
    float parryHaste = 0, parryHasteFloor = 0;  /// shares of a swing

    uint pvpCombatMs;
    uint pushbackMs, pushbackTimes;
    uint globalCooldownMinMs;
    uint queueMs;                       /// how early a button may be pressed
    float projectileDistanceMin = 0;
    float refundShare = 0;
    ubyte comboPointsMax;
    float stealthDetection = 0, stealthYardsPerPoint = 0, stealthRangeMax = 0;
}

/// One row. Yards and seconds.
@Table("movement") struct MovementDef
{
    @Key uint id;
    float runSpeed = 0, backSpeed = 0, swimSpeed = 0, swimBackSpeed = 0;
    float gravity = 0, fallSpeedMax = 0;
    float jumpSpeed = 0, waterJumpSpeed = 0;
    float bodyRadius = 0, bodyHeight = 0;
    float stepHeight = 0;       /// the highest edge to walk up or down without a jump
    float slopeCosine = 0;      /// ground is steep when its normal points up by less than this
    float swimDepth = 0;        /// water this far above the feet carries
}

@Table("match_modes") struct MatchModeDef
{
    @Key ModeId id;
    uint limitMs;       /// then it is a draw
}

struct Tables
{
    ClassDef[] classes;
    PowerDef[] powers;
    ClassStatDef[] classStats;
    StatConversionDef[] statConversions;
    StatLimitDef[] statLimits;
    LoadoutStatDef[] loadoutStats;
    WeaponDef[] weapons;
    SpellTagDef[] tags;
    DiminishingGroupDef[] diminishingGroups;
    SpellDef[] spells;
    SpellEffectDef[] effects;
    SpellProcDef[] procs;
    ClassSpellDef[] classSpells;
    CombatRulesDef[] combatRules;
    MovementDef[] movement;
    MatchModeDef[] matchModes;
}

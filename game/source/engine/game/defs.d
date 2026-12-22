/// The records of the data tables. What a class, a spell or a number is, is written in data/, not here.
module engine.game.defs;

import engine.core.flags : Flags;
import engine.core.ids : Id;
import engine.core.table : Key, MaxLength, Numbered, Optional, Ref, Table;
public import engine.game.statdefs;

alias ClassId = Id!"class";
alias SpellId = Id!"spell";
alias ZoneDefId = Id!"spell zone";
alias TagId = Id!"spell tag";
alias DiminishingId = Id!"diminishing group";
alias EffectId = Id!"spell effect";
alias ModeId = Id!"match mode";
alias TalentId = Id!"talent";
alias TalentRowId = Id!"talent row";

enum School : ubyte { physical, holy, fire, nature, frost, shadow, arcane }
alias Schools = Flags!School;

enum Power : ubyte { mana, energy, strain, growths, heat, spite, pressure }

/// What can avoid a spell.
enum Defense : ubyte { none, magic, melee }

enum Mechanic : ubyte { none, stun, root, snare, bleed, silence }

@Table("classes") struct ClassDef
{
    @Key ClassId id;
    Power power;
}

@Table("power_gains") struct PowerGainDef
{
    @Key @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    Power power;
    ubyte dealt, taken;         /// points per full bar of health
    ubyte healed;               /// the same for health given back to anybody of one's own side
    ubyte absorbed;             /// the same for what the unit's own shields take
    ubyte atStart;              /// points in the pool when the round begins
}

@Table("powers") struct PowerDef
{
    @Key uint id;
    Power power;
    uint maximum;               /// 0: the stat maxMana
    float perSecond = 0;
    uint pointMs;               /// ours, instead of perSecond: one whole point comes back this often
    float spiritFactor = 0;     /// per second: this times spirit times the root of intellect
    uint pauseAfterSpendMs;     /// the part from spirit stops for this long after spending
    bool startsEmpty;           /// ours
    Flows flows;                /// ours: what the stat powerBonus makes faster
}

enum Flows : ubyte { never, gained, cooling }

/// Ours. From so much of a class's power on, its unit has the aura of a spell. Only the highest step that is reached counts.
@Table("power_steps") struct PowerStepDef
{
    @Key @Numbered uint id;
    @Optional @Ref!ClassDef ClassId class_;     /// only for this class, which then has none of the others
    Power power;
    uint from;
    @Ref!SpellDef SpellId spell;
    bool empties;               /// it goes off once instead, and the power is gone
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
    startsAttack,       /// the caster also begins to auto attack the target
    stopsAttack,        /// ends the caster's own auto attack
    clearsImmune,       /// removes harmful auras of the schools it makes immune to
    cannotCancel,       /// the caster cannot remove its own aura by command
    usableWhileStunned, /// WoW's attributesExE 0x8
    centreRange,       /// ours, compare both ends without adding combat reach
    othersOnly,         /// not on the caster. WoW's attributesEx 0x80000, CANT_TARGET_SELF
    onePatient,         /// the aura is on one unit at a time. WoW's attributesExE 0x20, SINGLE_TARGET_SPELL
    channelled,         /// its aura on the target lasts only while the caster holds it. WoW's attributesEx 0x44
    endsWhenTouched,    /// ours: its aura is broken by an enemy in melee reach
    ownStacks,          /// each caster stacks an aura of its own, instead of all together
    keepsMarks,         /// ours: counts the marks and leaves them
    usesAllPower,       /// pays all there is, and at least its cost. WoW's Execute does so with rage
    oncePerMatch,       /// ours: used up for good by its first use
    needsSomebody,      /// ours: refused when nobody stands where it would reach
    ownCooldown,        /// ours, with formOf: its cooldown is not that of the button
    leavesCost,         /// ours: needs its cost and does not take it. Its aura burns it, see burning.d
    needsBleeding,      /// ours: refused on a target that does not bleed from the caster
    spentWhenEvaded,    /// ours: on cooldown also when its target has got away before the cast ends
}

enum CastBreak : ubyte { move, damageDelays }

/// helpless is ours: a stun, or whatever else keeps its unit from acting.
enum AuraBreak : ubyte { casting, attack, damage, helpless }
/// What kind of effect it is for whoever wants to take it away. Of WoW's SpellDispelType only the kinds that we use, in the order of `dispel_types`.
enum DispelType : ubyte { none, magic, poison }

@Table("spells") struct SpellDef
{
    @Key SpellId id;
    /// Ours: another form of that spell's button, see forms.d. Both share the cooldown and the stored uses, which have the id of that spell.
    @Optional @Ref!SpellDef SpellId formOf;
    Schools schools;
    Defense defense;
    Mechanic mechanic;
    DispelType dispel;
    @Optional @Ref!DiminishingGroupDef DiminishingId diminishing;
    ubyte baseLevel, maxLevel;  /// the levels between which perLevel adds up

    Power power;
    uint cost;
    float costPercent = 0;      /// of the class's own maximum mana
    ubyte marks;                /// ours: counts up to so many of the caster's marks on its target like combo points, needs one and uses them up
    uint gainsPerMark;          /// ours: so much of its power for each that it uses up
    uint gains;                 /// ours, so much of its power comes at the launch, instead of a cost
    uint castMs, cooldownMs, globalCooldownMs;
    uint holdMs;                /// ours: the cast can go on for so much longer, and is stronger for it. A second press lets go
    ubyte maxUses;
    uint rechargeMs;
    ubyte takesUses = 1;        /// ours, with maxUses: so many at once
    ubyte missiles;             /// ours: so many are shared evenly among all whom it reaches, and a wall stops each
    uint missileGapMs;          /// between one and the next
    float spreadRadius = 0;
    float range = 0;
    float minRange = 0;
    float projectileSpeed = 0;  /// 0: arrives at once
    float openFactor = 0;       /// ours, where a critical hit is earned: times so much on whoever is open. 1: no more than usual. 0: as combat_rules says
    float leapsFrom = 0;        /// ours, meleeRange: it reaches so far, and carries its caster to the target
    float movingShare = 0;      /// ours, in percent: for so much of its cast a step does not break it
    ubyte belowHealth;          /// ours, in percent: the caster must have no more health than this. 0: does not matter

    uint durationMs;            /// 0 on an aura: until removed
    uint durationMaxMs;         /// with 5 combo points
    TargetState state;          /// what a unit with its aura counts as. WoW's aura states
    ubyte maxStacks = 1;        /// of its aura. More than 1: all casters add to the same aura
    ubyte charges;              /// of its aura, which ends with the last one. 0: not counted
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
    sanctuary, removeMechanics, resetCooldown, restoreUse, displace,
    hastenPower,        /// ours: the caster's next point comes this many milliseconds sooner
    pull,               /// effect 124, PULL_TOWARDS: to the caster, as far as the caster's reach
    healPercent,        /// effect 136, HEAL_PCT: this much of the target's maximum health
    heal,               /// effect 10
    moveShield,         /// ours: what is left of the caster's shield with a tag in affects goes to the target as triggerSpell
    dispel,             /// effect 38: takes so many magic auras of enemies away, the newest first
    jamLast,            /// ours: the ability that the target used last is not ready for this many milliseconds
    spendAura,          /// ours: the caster's own aura with a tag in affects goes from the target and sets off triggerSpell
    knockBack,          /// effect 98, KNOCK_BACK: away from the caster, without damage
    breakShields,       /// ours: uses up every absorb on the target, as if by damage
    bleedOut,           /// ours: all ticks that the caster's bleeding on the target still has, at once, times this many percent
    stepBehind,         /// ours, after Shadowstep 36554: the caster stands behind the target, if that is in a place with `steps` of the same button
    stepBack,           /// ours: the caster stands travelDistance behind where they stood, or before the first wall
}

enum AuraKind : ubyte
{
    none, periodicDamage, stun, root, speedUp, speedDown, stealth, absorb, schoolImmunity,
    modStat, modStatPercent, modDamageDonePercent, modifierFlat, modifierPercent,
    modDamageTakenPercent, modCritTaken, modOffHandDamagePercent, modPowerRegenPercent,
    treatsFrozen,       /// the next spells in affects find every target frozen. Each uses a charge
    modAutoAttackDamagePercent,     /// ours, both hands
    modHealingDonePercent,          /// aura 136
    hold,                           /// ours: no step of its own, but what moves it already goes on. Not a root
    modCritDamagePercent,           /// aura 163, the whole critical hit in the named schools
    periodicTrigger,                /// aura 23: its unit sets off triggerSpell in every period
    uninterrupted,                  /// ours: no interrupt stops its unit while that has an aura with a tag in affects
    tether,                         /// ours: ties its unit to its caster, up to snapsAt
    periodicHeal,                   /// aura 8
    pacifySilence,                  /// aura 60: no ability and no auto attack
    blind,                          /// ours: its unit reaches nobody further away than this, with anything
    healWhenHit,                    /// ours: a direct hit on its unit heals it, and uses a charge
    leech,                          /// ours: whoever strikes its unit is healed by this share, if on the caster's side
    savesFromDeath,                 /// as Guardian Spirit 47788: instead of dying, this share of all health
    mark,                           /// ours: stacks that a spell with marks counts
    silence,                        /// aura 27: no spell that can be silenced
    keepsPower,                     /// ours: the named power does not fall for so many ms after something added to it
    stillPower,                     /// ours: the named power neither rises nor falls
    counts,                         /// ours: does nothing. Its stacks are the count
    forbids,                        /// ours: its unit can use no spell with a tag in affects
    revealed,                       /// ours: enemies are told the cooldowns of its unit
    paysHealth,                     /// ours: each ability with a cooldown costs its unit this much of all its health, but never the last point
    stores,                         /// ours: what its unit's shield with a tag in affects takes becomes stacks of triggerSpell, this share of it
    eats,                           /// ours: the next spell of its unit that a silence would stop does nothing but cost, and its caster gets triggerSpell. Up to snapsAt
    counter,                        /// ours: the next ability that an enemy lands does nothing, ends it and sets off triggerSpell on its unit
    overrides,                      /// aura 332, OVERRIDE_ACTIONBAR_SPELLS: the button of the spell that triggerSpell is a form of becomes triggerSpell. Ours: from needsPower on
    unslowed,                       /// ours: nothing slows its unit, and a slow that is on it waits
    shape,                          /// aura 36, MOD_SHAPESHIFT: a unit has only the last one
    sure,                           /// ours: the next spells in affects cannot be avoided, countered or eaten. WoW has it on spells, attribute 0x200000
    burns,                          /// ours: takes this much of the named power each second and ends with it. See burning.d
    strikesBack,                    /// ours: while its unit has an aura with a tag in affects, each blow from within the range of triggerSpell sets that off on the attacker
    opensWounds,                    /// ours: an enemy that bleeds from its unit and leaps or dashes suffers triggerSpell
}

enum SpellProperty : ubyte
{
    damage, periodicDamage, cost, castTime, cooldown, critChance, pushback,
    critBonus,          /// in percent of what a critical hit adds
    spellPowerShare,
    slow,               /// how much the spell's aura slows
    movingShare,        /// ours, in percent: for so much of its cast the caster may move
    maxUses,            /// aura 411 in later versions of WoW: more stored uses
    range,              /// SPELLMOD_RANGE, in yards
    globalCooldown,     /// SPELLMOD_GLOBAL_COOLDOWN
}

/// What a modifier may ask of the target. A unit can be several at once.
enum TargetState : ubyte { any, frozen, bleeding, infested }

/// ally: whoever of one's own side is chosen, also oneself (WoW's target 21). allies: all of them in the circle, with the caster (30).
/// ahead: every enemy in the circle whom the caster has before it (24, a cone of combat_rules.castArc).
/// line: every enemy on the way from the caster to the target, and on to radius.
enum Shape : ubyte { caster, target, circle, zone, ally, allies, ahead, line }
/// fromInput needs a direction from the player. asRunning and toWall take that one, or else the way the caster looks. toWall ends at the first wall,
/// and there must be one within travelDistance.
enum DisplaceDirection : ubyte { none, towardTarget, awayFromTarget, fromInput, awayFromCaster, towardCaster, throughTarget, towardAlly, asRunning, toWall }

struct TargetRule
{
    Shape shape;                /// zone: every enemy inside the one that the spell has laid down
    float radius = 0;           /// of a circle around the caster, which takes every enemy
    float innerRadius = 0;      /// ours: but nobody this near
    bool looking;               /// ours, circle: only who has the caster before their eyes
    float width = 0;            /// of a line
}

@Table("spell_effects") struct SpellEffectDef
{
    @Key @Numbered EffectId id;
    @Ref!SpellDef SpellId spell;
    EffectKind kind;
    AuraKind aura;
    TargetRule targets;
    DisplaceDirection direction;
    float travelSpeed = 0, travelDistance = 0;
    float snapsAt = 0;          /// ours, tether and eats: further than this from its caster it breaks. A tether then sets off triggerSpell
    float travelStart = 1;      /// ours, the speed at the start as a share of the average. It changes evenly to 2 minus this
    bool fromAir;               /// ours, displace: also during a jump or a fall
    ushort travelWaitMs;        /// ours, stands this long first. Then the spell's other effects reach the target
    float min = 0, max = 0;
    bool divided;               /// ours, allies: the amount is divided evenly among the wounded, and nobody else gets any
    float perLevel = 0, perComboPoint = 0;
    float perPowerPoint = 0;    /// for each point of its power that the caster has at the launch
    float heldMost = 0;         /// ours, with holdMs: so much more for all of that time, and less for a part
    /// Ours: this effect only happens if the caster has so much of the spell's power at the launch. overrides: only while its unit has so much of its class's power.
    uint needsPower;
    float spellPowerShare = 0, attackPowerShare = 0;
    float attackPowerPerComboMin = 0, attackPowerPerComboMax = 0;
    bool atMaxStacks;
    bool spreadsAttackPower;    /// that share is for the whole duration, not for each period
    float healsBack = 0;        /// ours, schoolDamage: this many percent of the health that it takes heal the caster
    float grows = 0;            /// ours, periodicDamage: each tick is so much stronger than the one before
    bool frontOnly;             /// ours, absorb: only what comes from in front of its unit
    bool sendsBack;             /// ours, counter: and the ability strikes whoever used it. After Spell Reflection 23920
    uint locksMs;               /// ours, counter: what it took is not ready for its owner for this long
    bool aimedOnly;             /// ours, counter: only what was aimed at its unit. It gives nothing then, and triggerSpell is free
    uint feeds;                 /// ours, burns: each ability that draws blood gives so much back
    uint periodMs;
    /// What it sets off: periodicTrigger in every period. Ours: awayFromCaster when a wall stops the thrown one, tether when it snaps, counter when it is used up.
    @Optional @Ref!SpellDef SpellId triggerSpell;
    bool onceEach;              /// ours, periodicTrigger: nobody twice while the aura lasts

    Schools schools;            /// absorb, schoolImmunity, modDamageDonePercent, modDamageTakenPercent, modCritTaken, modCritDamagePercent
    Stat stat;                  /// modStat, modStatPercent
    Power power;                /// energize, hastenPower, modPowerRegenPercent
    SpellProperty property;     /// modifierFlat, modifierPercent
    TargetState against;        /// modifiers of damage and critChance: only when the target is this
    @Ref!SpellTagDef @Optional @MaxLength(16) TagId[] affects;  /// modifiers, treatsFrozen, forbids: spells with any of these. A modifier of cooldown without any: every spell
    Flags!Mechanic mechanics;   /// removeMechanics
}

/// Ours. What a spell that carries its caster does on the way. Whoever steers against it stops at once.
@Table("spell_paths") struct SpellPathDef
{
    @Key @Numbered uint id;
    @Ref!SpellDef SpellId spell;
    float width = 0;                    /// yards to each side of the line, from middle to middle
    @Ref!SpellDef SpellId hits;         /// for each enemy passed, once
    @Ref!SpellDef SpellId braked;       /// on the caster who stops early
    @Ref!SpellDef SpellId wall;         /// on the caster whom a wall stops
}

enum ZoneStart : ubyte { beforeLaunch, broken, launched }
/// path: along the way that its spell has carried its owner, a line that is laid down when that ends.
enum ZonePlace : ubyte { caster, target, path }
enum ZoneShape : ubyte { circle, line }

/// Ours. A place on the ground that belongs to a spell. Whose feet are inside, is inside.
@Table("spell_zones") struct SpellZoneDef
{
    @Key @Numbered ZoneDefId id;
    @Ref!SpellDef SpellId spell;
    ZoneStart start;            /// beforeLaunch: during its cast, and gone with it. broken: when its aura is used up
    uint leadMs;                /// beforeLaunch: lies still this long before the cast ends, whatever the target does then
    ZoneShape shape;
    float radius = 0;           /// of a circle
    float length = 0, width = 0;    /// of a line. beforeLaunch: it begins at the caster's feet. launched: its middle is under the target
    ZonePlace place;            /// launched: under whose feet
    ubyte count = 1;            /// broken, touchSpell: so many, evenly around the owner. launched: so many lines, evenly turned
    float away = 0;             /// broken, touchSpell: yards from the owner
    bool hides;                 /// launched: nobody sees or reaches from the inside to the outside, or the other way
    @Optional @Ref!SpellDef SpellId enemySpell;     /// launched: goes off on every enemy inside, at once and then every periodMs
    uint periodMs;
    @Ref!SpellTagDef @Optional @MaxLength(16) TagId[] litBy;    /// launched: its owner's spell with one of these, on somebody inside, uses it up
    @Optional @Ref!SpellDef SpellId litSpell;       /// and sets this off on every enemy inside
    @Optional @Ref!SpellDef SpellId endSpell;       /// launched: goes off on every enemy inside when its time is over
    float pullSpeed = 0;        /// launched: and those are pulled to its middle, yards a second
    float pushSpeed = 0, pushYards = 0; /// launched: or they are thrown away from its middle, and its owner with them
    @Optional @Ref!SpellDef SpellId crossSpell;     /// launched: goes off on an enemy each time they step over its edge
    @Optional @Ref!SpellDef SpellId useSpell;       /// launched: goes off on an enemy inside each time they use an ability
    float softens = 0;          /// launched: who is inside takes so much less from outside, in percent. Only its own side
    @Optional @Ref!SpellDef SpellId touchSpell;     /// launched: goes off on the first enemy to step in, and the place is gone. Several lie `away` around the owner
    float luck = 0;             /// launched: in percent, how often an ability that its owner uses inside is ready again at once, and free. See zones.d
    @Optional @Ref!SpellDef SpellId luckSpell;      /// on its owner each time that happens
    bool steps;                 /// launched: a form of its spell's button steps behind an enemy inside, once restMs are over
    bool onlyStands;            /// ours: it does nothing, and is there to be seen
    float returns = 0;          /// launched: from so many yards the same spell brings its owner back once. Its cooldown waits for that
    bool bound;                 /// launched: gone when its owner is outside, with the aura that its spell gave them
    uint durationMs, restMs;    /// not beforeLaunch: how long it stays, and lies there before anybody can take it
    @Optional @Ref!SpellDef SpellId ownerSpell;     /// broken: the first to step in takes it. Its owner sets this off, an enemy nothing
}

/// broken: a shield of the unit itself is used up, as with WoW's Shield of Runes.
/// expired: the aura itself has run out. full: it was given its last stack, which uses it up, and strikes the same target.
enum ProcOn : ubyte { spell, mainHand, offHand, periodic, broken, expired, full }

/// While its spell is on a unit, what that unit does may trigger another. An ability of the main hand counts as spell and as mainHand.
@Table("spell_procs") struct SpellProcDef
{
    @Key @Numbered uint id;
    @Ref!SpellDef SpellId spell;        /// the aura
    @Ref!SpellDef SpellId trigger;
    @Optional @Ref!SpellDef SpellId requiresAura;
    Flags!ProcOn on;                    /// when one of these lands
    @Ref!SpellTagDef @Optional @MaxLength(16) TagId[] tags;     /// spell, broken: only one with any of these
    bool fromTriggered;                 /// also when that spell was itself triggered
    bool harmfulOnly;
    float chance = 0;                   /// in percent
    float chancePerComboPoint = 0;
    float perMinute = 0;                /// instead of a chance: the same number of times a minute with any weapon
}

@Table("class_spells") struct ClassSpellDef
{
    @Key @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    @Ref!SpellDef SpellId spell;
    ubyte level = 1;
}

/// Ours. The rows open one after the other, for everybody at the same time.
@Table("talent_rows") struct TalentRowDef
{
    @Key TalentRowId id;
    uint opensMs;               /// after the match began
    bool beforeFighting;        /// may stay empty, and closes for a unit once that has fought or used an ability
}

/// A spell that a unit has only when its player chose it. One in each row. A passive works at once, and any other gets a button.
@Table("talents") struct TalentDef
{
    @Key TalentId id;
    @Optional @Ref!ClassDef ClassId class_;     /// none: every class can choose it
    @Ref!TalentRowDef TalentRowId row;
    @Ref!SpellDef SpellId spell;
    uint laterMs;               /// this long after the match began laterSpell takes the place of spell. Both are passive
    @Optional @Ref!SpellDef SpellId laterSpell;
}

/// One row: the numbers that are constants in WoW's code.
@Table("combat_rules") struct CombatRulesDef
{
    @Key uint id;
    float combatReach = 0;              /// of one unit
    float meleeReachExtra = 0, meleeReachMin = 0;
    float runningReach = 0;             /// more for melee spells while caster and target both run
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
    float projectileDistanceMin = 0;
    float refundShare = 0;
    float earnedCritFactor = 0; /// ours: instead of dice, a direct hit is critical by this factor on whoever is stunned or thrown. 0: as in WoW
    float hitSpread = 0;        /// ours: each direct hit and heal differs by up to so many percent
    ubyte comboPointsMax;
    float stealthDetection = 0, stealthYardsPerPoint = 0, stealthRangeMax = 0;
}

/// One row: where we differ from WoW on purpose. In data/tuning, so that data/baseline stays WoW.
@Table("tuning") struct TuningDef
{
    @Key uint id;
    uint queueMs;                       /// how early a button may be pressed. The newest press counts
    ubyte lockPercent;                  /// after so much of a cast a wall no longer saves whoever is in sight then. 100: as in WoW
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
    PowerGainDef[] powerGains;
    PowerStepDef[] powerSteps;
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
    SpellZoneDef[] zones;
    SpellPathDef[] paths;
    ClassSpellDef[] classSpells;
    TalentRowDef[] talentRows;
    TalentDef[] talents;
    CombatRulesDef[] combatRules;
    TuningDef[] tuning;
    MovementDef[] movement;
    MatchModeDef[] matchModes;
}

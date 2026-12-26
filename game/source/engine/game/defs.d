/// The records of the data tables. What a class, a spell or a number is, is written in data/, not here.
module engine.game.defs;

import engine.core.flags : Flags;
import engine.core.ids : Id;
import engine.core.table : Key, MaxLength, Numbered, Optional, Ref, Table;
public import engine.game.borderdefs;
public import engine.game.creaturedefs;
public import engine.game.matchdefs;
public import engine.game.spiritdefs;
public import engine.game.powerdefs;
public import engine.game.statdefs;
public import engine.game.partdefs;
public import engine.game.talentdefs;
public import engine.game.zonedefs;

alias ClassId = Id!"class";
alias SpellId = Id!"spell";
alias ZoneDefId = Id!"spell zone";
alias TagId = Id!"spell tag";
alias DiminishingId = Id!"diminishing group";
alias EffectId = Id!"spell effect";
alias ModeId = Id!"match mode";
alias MapId = Id!"map";
alias TalentId = Id!"talent";
alias TalentRowId = Id!"talent row";

enum School : ubyte { physical, holy, fire, nature, frost, shadow, arcane }
alias Schools = Flags!School;

enum Power : ubyte { mana, energy, strain, growths, heat, spite, pressure, rubble }

/// What can avoid a spell.
enum Defense : ubyte { none, magic, melee }

enum Mechanic : ubyte { none, stun, root, snare, bleed, silence, lost }

@Table("classes") struct ClassDef
{
    @Key ClassId id;
    Power power;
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
    bool great;                 /// the ultimates of our classes. Ours: their button says when they are ready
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
    needsSomebody,      /// ours: refused when nobody stands where it would reach
    ownCooldown,        /// ours, with formOf: its cooldown is not that of the button
    leavesCost,         /// ours: needs its cost and does not take it. Its aura burns it, see burning.d
    needsBleeding,      /// ours: refused on a target that does not bleed from the caster
    spentWhenEvaded,    /// ours: on cooldown also when its target has got away before the cast ends
    throughWalls,       /// ours: asks for no clear view of its target. Stealth still hides
    needsWhatItSpends,  /// ours: refused on a target without the caster's aura that its spendAura takes
    onlyWeakPoint,      /// ours: a stunned enemy is not open to it, only one with a weak point
    tooEarly,           /// ours, with formOf: a press that only loses what was about to come. Computer players wait instead
    keepsCast,          /// ours: can be used during its caster's own cast, which goes on, also through the path of this spell. See midcast.d
}

enum CastBreak : ubyte { move, damageDelays, damage }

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
    ubyte countsAtLeast;        /// ours, with usesAllPower: as strong as with so many points, also with fewer or none. Then it needs no cost
    float costPercent = 0;      /// of the class's own maximum mana
    ubyte marks;                /// ours: counts up to so many of the caster's marks on its target like combo points, needs one and uses them up
    uint gainsPerMark;          /// ours: so much of its power for each that it uses up
    uint gains;                 /// ours, so much of its power comes at the launch, instead of a cost
    uint castMs, cooldownMs, globalCooldownMs;
    uint holdMs;                /// ours: the cast can go on for so much longer, and is stronger for it. A second press lets go
    uint feintMs;               /// ours: pressed again during its cast it does nothing in the end, and is ready again after so long
    ubyte maxUses;
    uint rechargeMs;
    ubyte takesUses = 1;        /// ours, with maxUses: so many at once. None: a form that comes on top of its button's store
    ubyte missiles;             /// ours: so many are shared evenly among all whom it reaches, or all fly at its target. A wall stops each
    uint missileGapMs;          /// between one and the next
    float spreadRadius = 0;
    float range = 0;
    float minRange = 0;
    float projectileSpeed = 0;  /// 0: arrives at once
    float openFactor = 0;       /// ours, where a critical hit is earned: times so much on whoever is open. 1: no more than usual. 0: as combat_rules says
    float leapsFrom = 0;        /// ours, meleeRange: it reaches so far, and carries its caster to the target
    float movingShare = 0;      /// ours, in percent: for so much of its cast a step does not break it
    uint huntsMs;               /// ours: its missile runs after the target for so long, and a wall or a dash of the target shakes it off. See hunting.d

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
    hastenCooldown,     /// ours: the caster's own spells with a tag in affects are ready this many milliseconds sooner
    pull,               /// effect 124, PULL_TOWARDS: to the caster, as far as the caster's reach
    healPercent,        /// effect 136, HEAL_PCT: this much of the target's maximum health
    heal,               /// effect 10
    moveShield,         /// ours: what is left of the caster's shield with a tag in affects goes to the target as triggerSpell
    dispel,             /// effect 38: takes so many magic auras of enemies away, the newest first
    jamLast,            /// ours: the ability that the target used last is not ready for this many milliseconds
    spendAura,          /// ours: the caster's own aura with a tag in affects goes from the target and sets off triggerSpell, if there is one
    knockBack,          /// effect 98, KNOCK_BACK: away from the caster, without damage
    breakShields,       /// ours: uses up every absorb on the target, as if by damage
    bleedOut,           /// ours: all ticks that the caster's bleeding on the target still has, at once, times this many percent
    stepBehind,         /// ours, after Shadowstep 36554: the caster stands behind the target, if that is in a place with `steps` of the same button
    stepBack,           /// ours: the caster stands travelDistance behind where they stood, or before the first wall
    swapPlaces,         /// ours: caster and target each stand where the other stood
    triggerSpell,       /// effect 64, TRIGGER_SPELL: the caster sets it off on each whom this reaches
    turnBack,           /// ours: the target has the health of backMs ago again, but no more than this on top of what is left
    raise,              /// effect 113, RESURRECT_NEW: a friend who has fallen stands up where they lie, with this much of all health
    openObject,         /// effect 33, OPEN_LOCK: nothing in the fight. Whoever runs the place knows what was opened, see objects.d
    keepsOnly,          /// ours: of its health the target keeps no more than this share of all of it. No damage: nothing takes it off, and nobody gains by it
}

enum AuraKind : ubyte
{
    none, periodicDamage, stun, root, speedUp, speedDown, stealth, absorb, schoolImmunity,
    modStat, modStatPercent, modDamageDonePercent, modifierFlat, modifierPercent,
    modDamageTakenPercent, modCritTaken, modOffHandDamagePercent, modPowerRegenPercent,
    treatsFrozen,       /// the next spells in affects find every target frozen. Each uses a charge
    modAutoAttackDamagePercent,     /// ours, both hands
    modHealingDonePercent,          /// aura 136
    modHealingTakenPercent,         /// aura 118, MOD_HEALING_PCT. Ours: also of what new shields take off, as Dampening does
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
    paysHealth,                     /// ours: each button that was lit up costs its unit this much of all its health, but never the last point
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
    aloft,                          /// ours: no place on the ground touches its unit
    castsMoving,                    /// ours: no step breaks a cast of its unit
    grounded,                       /// ours: its unit walks and jumps, but no spell carries it
    fends,                          /// ours: a blow of less than this percent of its unit's health does nothing, and a greater one ends it and gets through
    woundsFeed,                     /// ours: a whole bar of lost health gives its unit so much of its class's power
    weakPoint,                      /// ours: for its unit's spells in affects an enemy with at most this percent of its health is open, as if stunned
    mechanicImmunity,               /// aura 77, MECHANIC_IMMUNITY: nothing with one of these mechanics takes hold
    sharesFate,                     /// ours: while its unit has an aura with a tag in affects, this share of what somebody with its unit's marks does to it also happens to them
    sharesPain,                     /// ours: this share of its unit's damage goes to its caster instead, but never the caster's last health
    gathers,                        /// ours: each spell of its caster in affects that lands on its unit adds a stack, and does not make it last longer
    noSteps,                        /// ours: whoever goes further than so many yards by itself meanwhile gets triggerSpell from its caster
    noUse,                          /// ours: the same for whoever uses an ability
    sharesHealing,                  /// ours: this share of what its caster heals its unit for also heals the caster
    brands,                         /// ours: a direct hit on its unit puts triggerSpell of its caster on whoever struck. atMaxStacks: only when the row before has just filled its stacks
    keepsSpare,                     /// ours: what its unit heals beyond full health becomes the shield of triggerSpell, no more than that row's max
    unmoved,                        /// ours: nobody throws or pulls its unit. WoW has aura 37 for each kind of effect
    firm,                           /// ours: no enemy throws, pulls or changes places with its unit
    modLitPercent,                  /// ours: damage and healing of the buttons that were lit up
    anchors,                        /// ours: without a target the spells in affects carry its unit as this row says
    puppet,                         /// ours: its unit takes no step of its own and walks as its caster walks, see puppets.d
    lost,                           /// ours: as helpless as in a stun, but not open to great blows. WoW has it as aura 5 or 12 with another mechanic. See helpless.d
    shutOut,                        /// ours, auras 39 and 118 of Cyclone 33786 in one: nothing that others do reaches its unit, but what takes auras away
    splits, robs, wakes, returnsTogether, rests,    /// ours: a part comes later; it takes power; it ends a stun; stored uses come back all at once; what stores none rests. See habits.d
    modHelpTakenPercent,            /// ours: healing by anybody but its unit
    hungers,                        /// ours: a spell in affects whose aura `eats` and has eaten nothing is away for so many ms more
    modDoneAtPercent,               /// ours: damage and healing of its unit to whoever is `within` so many yards, or `beyond` them, see nearness.d
    countsLuck,                     /// ours: what is lucky comes at the latest after so many times its average number. 1: at just that number, without dice. See luck.d
    modLitLastingPercent,           /// ours: how long a button stays lit up
    spreads, answers, binds, chains, sharesShield, outlives, burnsDown, seen, stepsBehind, hooks, readsFurther, twice, bares,  /// ours, for spirits: habits.d, answers.d, candle.d, dashes.d
}

enum SpellProperty : ubyte
{
    damage, periodicDamage,     /// SPELLMOD_DAMAGE and DOT, which are healing too. Ours: also shields
    cost, castTime, cooldown, critChance, pushback,
    critBonus,          /// in percent of what a critical hit adds
    spellPowerShare,
    slow,               /// how much the spell's aura slows
    movingShare,        /// ours, in percent: for so much of its cast the caster may move
    maxUses,            /// aura 411 in later versions of WoW: more stored uses
    range,              /// SPELLMOD_RANGE, in yards
    globalCooldown,     /// SPELLMOD_GLOBAL_COOLDOWN
    procChance,         /// SPELLMOD_CHANCE_OF_SUCCESS, of what its unit sets off
    healing, feint, travel,     /// ours: what it heals, its cooldown after a feint, and how many yards its own path has
    duration,           /// SPELLMOD_DURATION, of its aura and its places
    effect1, effect2, effect3, effect4, effect5,    /// SPELLMOD_EFFECT1 and so on: the amount of one of its rows. At -100% that row does nothing at all
}

/// What a modifier may ask of the target. A unit can be several at once.
enum TargetState : ubyte { any, frozen, bleeding, infested }

/// ally: whoever of one's own side is chosen, also oneself (WoW's target 21). allies: all of them in the circle, with the caster (30).
/// ahead: every enemy in the circle whom the caster has before it (24, a cone of combat_rules.castArc).
/// line: every enemy on the way from the caster to the target, and on to radius.
enum Shape : ubyte { caster, target, circle, zone, ally, allies, ahead, line }
/// fromInput needs a direction from the player. asRunning and toWall take that one, or else the way the caster looks. toWall ends at the first wall,
/// and there must be one within travelDistance.
enum DisplaceDirection : ubyte { none, towardTarget, awayFromTarget, fromInput, awayFromCaster, towardCaster, throughTarget, towardAlly, asRunning, toWall, behindTarget }
enum Moment : ubyte { none, launch, feint, late, wakes, stuns, escapes }     /// ours
struct TargetRule
{
    Shape shape;                /// zone: every enemy inside the one that the spell has laid down
    float radius = 0;           /// of a circle around the caster, which takes every enemy
    float innerRadius = 0;      /// ours: but nobody this near
    bool looking;               /// ours, circle: only who has the caster before their eyes
    bool everywhere;            /// ours, circle: whatever stands between them, and whatever its caster sees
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
    bool oncePerFlight;         /// ours, displace: from the air only once until the feet or water touch the ground again
    ubyte leapSpeed;            /// ours, displace: a jump ends the path and goes on along it at so many yards a second. 0: a jump does nothing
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
    bool atMaxStacks, spreadsAttackPower;       /// the second: that share is for the whole duration, not for each period
    float healsBack = 0;        /// ours, schoolDamage: this many percent of the health that it takes heal the caster
    float ifCountered = 0;      /// ours, stores: an ability that a counter in affects took counts as so much
    float grows = 0;            /// ours, periodicDamage: each tick is so much stronger than the one before
    bool frontOnly;             /// ours, absorb: only what comes from in front of its unit
    bool sendsBack;             /// ours, counter: and the ability strikes whoever used it. After Spell Reflection 23920
    uint locksMs;               /// ours, counter: what it took is not ready for its owner for this long
    bool aimedOnly;             /// ours, counter: only what was aimed at its unit. It gives nothing then, and triggerSpell is free
    float beyond = 0;           /// ours, counter: only what comes from further than so many yards. modDoneAtPercent: only to whoever is further away
    float within = 0;           /// ours, modDoneAtPercent: only to whoever is no further away than so many yards
    float fromRange = 0, belowRange = 0;    /// ours, modifiers of range: only spells that reach so far by themselves, and only those that do not
    bool spendsPower;           /// ours, counter: does not end, but takes min of the named power each time, and nothing without it
    uint feeds;                 /// ours, burns: each ability that draws blood gives so much back
    float prepared = 0;         /// ours, heal: times so much on whoever has an aura of the caster with a tag in affects
    bool usesUp;                /// ours, prepared: which is gone then
    float healsFriends = 0;     /// ours, damage: this share of it is divided among the wounded of the caster's side, or among those with the caster's aura in affects
    uint backMs;                /// ours, turnBack
    float mostOnSelf = 0;       /// ours, turnBack: no more than this on the caster
    float perAura = 0;          /// ours, heal: so much more for each stack of the caster's aura with a tag in affects
    uint catchMs;               /// ours, absorb: put up so shortly before a direct hit, its spell is ready again
    bool whenEmpty;             /// ours, overrides: only while the unit cannot pay for what the button would be, with stored uses or with power
    bool onlyShared;            /// ours, modifiers: only while a friend gets a part of the spell, see sharesShield
    bool notWhenEmpty;          /// ours, modifiers: leaves the form that a button has when it is empty as it is
    @Optional @Ref!SpellDef SpellId insteadOf;  /// ours, overrides: only while that spell is on the button, and then before all others
    uint graceMs;               /// ours, gathers, noSteps and noUse: so long after it begins nothing breaks it and nobody can take it
    uint periodMs; Moment moment;               /// the second: answers, see answers.d
    /// What it sets off: periodicTrigger in every period. Ours: awayFromCaster when a wall stops the thrown one, tether when it snaps, counter when it is used up.
    @Optional @Ref!SpellDef SpellId triggerSpell;
    bool paysOnce;              /// ours, leech: of several of its spell on one unit only the oldest pays, whoever cast them
    bool onceEach;              /// ours, periodicTrigger: nobody twice while the aura lasts

    Schools schools;            /// absorb, schoolImmunity, modDamageDonePercent, modDamageTakenPercent, modCritTaken, modCritDamagePercent
    Stat stat; Power power;     /// modStat, modStatPercent; energize, hastenPower, modPowerRegenPercent
    SpellProperty property;     /// modifierFlat, modifierPercent
    TargetState against;        /// modifiers of damage and critChance: only when the target is this
    @Ref!SpellTagDef @Optional @MaxLength(16) TagId[] affects;  /// modifiers, treatsFrozen, forbids: spells with any of these. A modifier of cooldown without any: every spell
    Flags!Mechanic mechanics;   /// removeMechanics, mechanicImmunity
}

/// broken: a shield of the unit itself is used up, as with WoW's Shield of Runes.
/// expired: the aura itself has run out. full: it was given its last stack, which uses it up, and strikes the same target.
/// struck: WoW's taken hits, procTypeMask. A direct hit of an enemy has cost its unit health or a part of its shield.
enum ProcOn : ubyte { spell, mainHand, offHand, periodic, broken, expired, full, struck, used }

enum Doing : ubyte { anything, moving, standing, winding }

/// While its spell is on a unit, what that unit does may trigger another. An ability of the main hand counts as spell and as mainHand.
@Table("spell_procs") struct SpellProcDef
{
    @Key @Numbered uint id;
    @Ref!SpellDef SpellId spell;        /// the aura
    @Ref!SpellDef SpellId trigger;
    @Optional @Ref!SpellDef SpellId requiresAura;   /// spell: only on a target with this aura of the unit. periodic: when this aura of the unit hurts or heals somebody
    Flags!ProcOn on;                    /// when one of these lands
    @Ref!SpellTagDef @Optional @MaxLength(16) TagId[] tags;     /// spell, broken, full: only one with any of these. full: of an aura of the unit, not of this one
    bool fromTriggered;                 /// also when that spell was itself triggered
    bool harmfulOnly;
    Doing asks;                         /// ours, spell: only while the target does this
    float chance = 0;                   /// in percent
    float chancePerComboPoint = 0;
    float perMinute = 0;                /// instead of a chance: the same number of times a minute with any weapon
    uint everyMs;                       /// struck: not again for so long, as Backlash 34939
}

/// One row: the numbers that are constants in WoW's code.
@Table("combat_rules") struct CombatRulesDef
{
    @Key uint id;
    float combatReach = 0;              /// of one unit
    float talkReach = 0;                /// more than that, to speak to somebody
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
    @Optional @Ref!SpellDef SpellId movedSpell;     /// ours: goes off on whoever an enemy has thrown, pulled or changed places with. None: as in WoW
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
    float walkSpeed = 0, runSpeed = 0, backSpeed = 0, swimSpeed = 0, swimBackSpeed = 0;
    float gravity = 0, fallSpeedMax = 0;
    float jumpSpeed = 0, waterJumpSpeed = 0;
    float bodyRadius = 0, bodyHeight = 0;
    float stepHeight = 0;       /// the highest edge to walk up or down without a jump
    float slopeCosine = 0;      /// ground is steep when its normal points up by less than this
    float swimDepth = 0;        /// water this far above the feet carries
    float airJumpSpeed = 0;     /// ours: of a second jump in the air. 0: none, as in WoW
    ushort jumpMemoryMs;        /// ours: a jump pressed in the air with none left still runs if the feet touch the ground within so long. 0: never
    ushort ledgeJumpMs;         /// ours: so long after walking off an edge a jump is still the one from the ground. 0: at once in the air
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
    ClassButtonDef[] classButtons;
    ButtonPartDef[] buttonParts;
    TalentRowDef[] talentRows;
    TalentDef[] talents;
    ChoiceRowDef[] choiceRows;
    SpiritRulesDef[] spiritRules;
    SpiritDef[] spirits;
    VowTermsDef[] vowTerms; ResonanceDef[] resonances;
    OpenChoicesDef[] openChoices;
    CombatRulesDef[] combatRules;
    TuningDef[] tuning;
    MovementDef[] movement;
    MatchModeDef[] matchModes;
    MatchObjectiveDef[] matchObjectives;
    MatchBorderDef[] matchBorders;
    DampeningDef[] dampening;
    CreatureDef[] creatures;
    LessonKindDef[] lessonKinds;
    SpellKindDef[] spellKinds;
    LessonDef[] lessons;
    SpellStopDef[] spellStops;
}

# Gameplay model

The `game` module follows WoW 3.3.5a's model: units, powers, spells, effects, auras, procs, talents.
This file says what we take, how it looks in D, and how we prove that it is data-driven. The survey behind it, covering every
system, is [docs/GAMEPLAY-AUDIT.md](docs/GAMEPLAY-AUDIT.md). **(open)** marks a choice listed there for the user; the text uses the suggestion.

We take the **model and the rules**, and at first the numbers too (see "Numbers" in section 6). Code is written from scratch, and shipped spells, names and art are our
own, as "Using the reference" in [ARCHITECTURE.md](ARCHITECTURE.md) requires. Nothing comes from earlier engine attempts.

Sources: `DB/Rec/SpellRec.h` and `Magic/MagicClient/SpellEnums.h` in the decompilation, and the rows of a
3.3.5a `Spell.dbc`. The client does not contain the server's rules, so points marked † rest on emulators or observed behaviour.

## 1. How WoW defines an ability

There is no ability type. **Every action is a spell**: a sword strike, a fireball, a potion's effect, a talent, a
boss's attack, opening a chest. One record, 234 columns, 49,839 rows. It has two parts.

Threat, inventory, loot contents, quests and boss encounters are **not** spells. They are systems of their own, listed in
[docs/GAMEPLAY-AUDIT.md](docs/GAMEPLAY-AUDIT.md) with where each one goes and when.

**The header** says when and how it may be cast:

| Group | Fields in `SpellRec` |
|---|---|
| Cost | `powerType`, `manaCost`, `manaCostPct`, `reagent[8]`, `runeCostID` |
| Time | `castingTimeIndex`, `durationIndex`, `recoveryTime`, `category` + `categoryRecoveryTime`, `startRecoveryTime` (global cooldown) |
| Reach | `rangeIndex`, `speed` (projectile), `targets`, `maxTargets`, `facingCasterFlags` |
| Conditions | `shapeshiftMask`, `casterAuraState`, `targetAuraState`, `casterAuraSpell`, `equippedItemClass` |
| Breaking | `interruptFlags`, `auraInterruptFlags`, `channelInterruptFlags` |
| Nature | `schoolMask`, `mechanic`, `dispelType`, `defenseType`, `preventionType` (silence or pacify) |
| Procs | `procTypeMask`, `procChance`, `procCharges` |
| Family | `spellClassSet`, `spellClassMask[3]`: which talents and buffs affect it |
| Stacking | `cumulativeAura` |
| Behaviour flags | `attributes` and seven more 32-bit words |
| Looks | `spellVisualID`, `spellIconID`, `name`, `description` |

**Up to three effects** say what it does. Each has a kind (165 ids), an amount (`basePoints` plus a roll of
`1..dieSides`, `pointsPerCombo`, `bonusCoefficient`), targets (`implicitTargetA/B`, radius, chain) and parameters
(`miscValue`, `triggerSpell`). The kind `APPLY_AURA` puts one of 317 aura kinds on the target for the spell's duration.

### Real rows

| Spell | Header | Effects |
|---|---|---|
| Fireball, rank 16 | 19% mana, 3.5 s cast, 35 yd, fire | `SCHOOL_DAMAGE` 888 to 1132; `APPLY_AURA` `PERIODIC_DAMAGE` 29 every 2 s for 8 s |
| Sinister Strike, rank 12 | 45 energy, 1 s global cooldown, 5 yd | `NORMALIZED_WEAPON_DMG` +180; `ADD_COMBO_POINTS` 1 |
| Rupture, rank 9 | 25 energy, 6 to 16 s by combo points | `APPLY_AURA` `PERIODIC_DAMAGE` 127 + 18 per point, every 2 s |
| Sprint, rank 3 | 3 min category cooldown, 15 s | `APPLY_AURA` `MOD_INCREASE_SPEED` 70 |
| Stealth | until cancelled | `MOD_SHAPESHIFT`, `MOD_STEALTH`, `MOD_DECREASE_SPEED` -30 |
| Vanish, rank 3 | 3 min category cooldown | `TRIGGER_SPELL` twice, `SANCTUARY` |
| Arcane Power | 2 min cooldown, 15 s | three `ADD_PCT_MODIFIER` auras, each with a family mask |

Nothing in the engine knows what a Fireball is. Depth comes from combining general pieces.

### Where the model breaks down

`DUMMY`, `SCRIPT_EFFECT` and `OVERRIDE_CLASS_SCRIPTS` mean "special code handles this spell":

| Spells | Total | With such a part |
|---|---:|---:|
| All | 49,839 | 10,507 (21%) |
| Listed as a class's skill | 3,266 | 437 (13%) |
| Talent ranks | 2,310 | 460 (20%) |

The other four fifths are pure data. So scripts are needed, but as a small, declared exception (section 5).
The count is of markers, so it is approximate: some markers do nothing, and some unmarked spells have server code.†

## 2. Our record

Same meaning, different storage. Effects are rows of their own, so there is no limit of three and no 60 parallel
columns. Blizzard made the same split in Cataclysm. Flag words become named flags, added when first used.

```d
@Table("spells") struct SpellDef
{
    @Key SpellId id;
    @Ref!TextDef TextId name, description, auraText;    // numbers in a text come from the rules: {effect1.amount}
    AssetId icon;
    ubyte spellLevel, baseLevel, maxLevel;
    SchoolMask schools;
    DefenseClass defense;                   // melee, ranged, magic, none: what can avoid it
    Prevention prevention;                  // silence, pacify or none: what forbids it
    Mechanic mechanic;                      // stun, root, bleed: for immunity
    DispelType dispel;
    @Optional @Ref!DiminishingGroupDef uint diminishing;

    Power power;                            // mana, rage, energy, ...
    uint cost;
    float costPercent;                      // of base mana
    uint castMs, cooldownMs, globalCooldownMs;
    @Optional @Ref!CooldownCategoryDef uint category, globalCategory;
    uint categoryCooldownMs;
    float rangeMin, rangeMax, projectileSpeed;

    int durationMs, durationMaxMs;          // the second with full combo points; -1 lasts until cancelled
    ubyte maxStacks;
    SpellFlags flags;                       // passive, channelled, onNextSwing, autoRepeat, fromBehind, ...
    InterruptFlags castBreaks, channelBreaks, auraBreaks;
    FormMask forms, formsExcluded;
    AuraState casterState, targetState;     // "target below 20%", "after a dodge"
    @Optional @Ref!SpellDef SpellId casterAura, targetAura;
    CreatureTypeMask targetTypes;
    ItemClassMask requiredWeapon;

    FamilyId family;
    FamilyMask familyMask;                  // at least 96 bits; what modifiers match against
    @Optional @Ref!SpellVisualDef uint visual;  // game stores the id; only client reads the row
}

@Table("spell_effects") struct SpellEffectDef
{
    @Key uint id;
    @Ref!SpellDef SpellId spell;
    ubyte order;
    EffectKind kind;
    AuraKind aura;                          // when kind is applyAura
    Mechanic mechanic;                      // one effect may be a snare while the spell is not
    int base, dieSides;                     // base + roll of 1..dieSides
    float perLevel, perComboPoint;
    float spellPowerShare, attackPowerShare, multiplier;
    uint periodMs;
    TargetRule targets;
    int misc, miscB;                        // meaning set by kind; cook validates it
    @Optional @Ref!SpellDef SpellId trigger;
    FamilyMask affects;                     // for modifier auras
}

struct TargetRule                           // replaces WoW's pairs of about 100 numbered target types
{
    Origin origin;                          // caster, target, chosen point, destination of an earlier effect
    Shape shape;                            // one, circle, cone, line, chain, party, raid
    Filter filter;                          // enemy, friend, any, dead, own pet
    float radius, angle, jump;
    ubyte max;                              // 0: no limit
    Pick pick;                              // nearest, random, lowest health
}
```

Data uses milliseconds. Loading converts them to ticks once. Reagents are child rows in `spell_reagents`.

**Rules the client data does not contain.** Emulators fill these gaps partly with code that tests spell and icon ids.
Ours are tables from the start:

| Table | Says |
|---|---|
| `stack_groups`, `spell_stack_groups` | Which auras replace each other, add up, or where only the strongest counts |
| `spell_procs` | Event, result needed (critical, dodge), family mask, chance or rate per minute, internal cooldown, charges |
| `diminishing_groups` | Which control effects share diminishing returns, the steps, the reset time, players only or all |
| `immunities` | What an aura or creature is immune to: school, mechanic, dispel type, effect or aura kind |

## 3. Runtime state

| Type | Holds |
|---|---|
| `Unit` | Id, level, health, powers, stats, `Body`, `Combat`, `AuraSet`, `Casting`, cooldowns, swing timers, diminishing counters, **owner** and **controller**. Players, creatures and pets are all units |
| `Body` | Position, velocity, facing, size, medium (ground, air, water), platform it stands on |
| `Combat` | One entry per opponent, held by both sides, and threat for creatures |
| `Aura` | Spell id, **caster id**, stacks, charges, end tick, each effect's computed amount and next period. Owned once, with an **application** on each unit it affects, so one aura can cover a group |
| `Casting` | Four slots: cast, channel, next swing, auto repeat. Also one queued request **(open)** |
| `PendingHit` | A launched hit under way: caster, target, arrival tick and what was already rolled |

- A unit has a **list** of auras. Two casters' bleeds are two entries, and nothing is a field such as `stunTicks`.
- State is derived: a unit is stunned while any aura of kind `modStun` is on it. Nobody sets or clears a flag. "In combat" is
  derived too: it means that at least one combat entry exists. Between players an entry ends 5 seconds after the last hostile act.†
- Any number of units can fight. No rule may assume two sides or one enemy.
- Each replicated field names its **audience**: owner, group, everyone near, or nobody. Hidden information is never sent.

**Stats** are never edited in place. Each is `((base + baseFlat) × basePct + flat) × totalPct`†, recomputed when an aura or
item changes. Removing a buff therefore cannot leave a trace. Two points complete the rule:

- Each stat declares how it combines. Movement speed is not a sum: the strongest increase and the strongest slow count.†
- Stats are computed in a fixed order of layers: primary, ratings, power (such as attack power), derived, caps. A conversion may only
  feed a later layer, and `cook` rejects any other.

**Modifiers** are auras that change other spells. `addFlatModifier` and `addPctModifier` name a property (damage,
duration, cost, cast time, critical chance) and a family mask. One applies when the families are equal and the
masks share a bit, the test in `SpellRec::IsAffectedBy`. The flat ones are added first, then the sum of the percentages applies, as in the
client's `Spell_C_ModifySpellValue`. This is how talents work: a talent rank is a passive spell, and needs no system of its own.

**Procs.** Each combat result is an event: hit dealt, hit taken, critical, periodic tick, kill. An aura with a matching
`spell_procs` row checks its internal cooldown, rolls its chance, spends a charge and triggers a spell. A triggered spell does not
set off further procs unless flagged.†

**Damage is two steps, never one.** `resolve` is a pure function: it takes both units and returns the whole result, with mitigation,
each shield's share, each split, overkill and threat. `apply` is the only function that changes health, shields and threat, and it emits
the events. Emulators mix the two, so their calculation already uses up shields and hurts third parties.

**Periodic effects** compute their amount when applied **(open)**, and tick only at whole periods.

**`GameEvent`** is a union of typed records: cast started, launched, stopped; hit (source, target, spell, amount, overkill, absorbed,
result); healed; aura applied, changed, removed (with the reason); power changed; unit died; unit spoke; object used; objective changed.
Procs, the combat log, sounds, visuals, quests and achievements all read it. None of them may change a result.

## 4. A cast, step by step

1. **Check** in a fixed order. The first failure is the answer sent to the player. One function, used by client and server.
2. **Prepare.** Start the cast and the global cooldown. Damage pushes it back; movement or an interrupt ends it.
3. **Check again**, then **select targets** for each effect. If the main target is gone, stop here: nothing has been paid.
4. **Pay** power, reagents and item charges, and start cooldowns.
5. **Launch.** For each target, roll hit, critical and the amount now, with the caster's current stats.†
6. **Travel.** With a projectile speed, a `PendingHit` waits until it arrives. Death of the caster does not cancel it.
7. **Impact.** Test what belongs to the target at this moment: alive, immune, diminishing returns, shields. Then run each effect in order
   through one handler per `EffectKind`.
8. **Emit** events.

The client runs step 1 to grey out buttons, and shows the cast bar and global cooldown at once. It undoes them when the server refuses that
request id. It never predicts damage or auras. The server runs all of it and decides.

```d
@Effect(EffectKind.schoolDamage) void schoolDamage(ref CastContext cast, ref Unit target, int amount) { ... }
@AuraEffect(AuraKind.modIncreaseSpeed) struct IncreaseSpeed { static void changed(ref Unit target); }
```

The dispatch table is generated. **`cook` refuses a row whose kind has no handler**, so data cannot silently do nothing.

**Auto attacks** are not casts. Each hand has a swing timer; time left over from a late swing carries into the next. One roll on one table
gives the result: miss, dodge, parry, block, critical or hit.† Damage goes through the same `resolve` and `apply`.

**Hostility.** `mayAttack(a, b)` and `mayHelp(a, b)` are the only functions that decide it, for client, server, targeting and creatures. A match
assigns **sides**, which override factions, so two players of one faction can be opponents. Creatures in a match get a side too: in a battleground like
Alterac Valley, guards, captains and a general defend their own team and attack the other.

## 5. Scripts

Ordinary content needs no code. What no combination of kinds and rows can express gets a small D script in the module `content`, which may
import only `core` and `game.scripting`. `game` never imports it: `apps` passes in the list of scripts.

**Spells.** Bound by id, with hooks at the steps above: `onCheck`, `onTargets`, `onAmount`, `onHit`, `onApply`, `onAuraPeriodic`,
`onAbsorb`, `onRemove(reason)`, `onProc`. Two spells needing the same script means a missing kind: add that instead.
A report lists the scripted share. WoW's own 13 to 20% for player spells is the ceiling, not the goal.

**Creatures, in three layers:**

1. Fields and a list of abilities (`creature_abilities`): which spell, at whom, how often, in which phase, by priority. Enough for most.
2. Typed rules: *when* (engaged, health below, timer, ally died), *if* (a condition), *do* (say, cast, set phase, call help, flee). Each kind is
   a struct with named fields. No variables, loops or nesting; a creature that wants those gets a script.
3. An encounter script for a boss **(open)**. Rows hold the boundary, doors, adds, phases, timers and numbers. The script is plain data plus
   `on(event)` handlers that act through a context. It holds no spell ids, coordinates, numbers, unit pointers or timers of its own.

Every encounter has a headless test that engages, wipes and wins. After a wipe, the area must equal its starting state.

## 6. The tables around spells

| Ours | WoW | Note |
|---|---|---|
| `classes`, `races`, `class_races` | `ChrClasses`, `ChrRaces`, `CharBaseInfo` | A class names its power and spell family. What a race gives is passive spells |
| `powers`, `power_gains` | Code | How each resource fills and drains |
| `class_levels` | Server side† | Base health, mana and stats for each level |
| `stat_conversions`, `stat_curves` | `gtChanceToMeleeCrit` and similar; formulas in server code† | What a point of a stat gives |
| `attack_rules`, `level_rules`, `mitigation_rules` | Server code† | The attack table, the effect of level difference, armour and resistance |
| `starting_items` | `CharStartOutfit` | By class and, optionally, race |
| `talent_trees`, `talents`, `talent_ranks` | `TalentTab`, `Talent` | Tier, points needed, prerequisites, one spell per rank |
| `class_spells` | `SkillLineAbility` | Who learns what, and which rank replaces which |
| `forms` | `SpellShapeshiftForm` | Stealth and stances; action bar, preset spells |
| `creatures`, `creature_levels`, `creature_ranks`, `creature_abilities` | Server side† | A harder difficulty lists only what changes |
| `spawn_points`, `spawn_groups` | Server side† | One system for single spawns, packs, pools and patrols |
| `maps`, `zones` | `Map`, `AreaTable` | "Zone" is a named part of a map. An **area** is always the server's unit of simulation |
| `movement` | Constants in the client | Speeds, gravity, jump, step height |
| `factions`, `faction_relations` | `FactionTemplate` | Who may attack whom outside a match |
| `match_modes`, `match_objectives`, `match_score_rules` | C++ for each battleground | Modes are built from objective kinds, as spells are from effects |
| `conditions` | Two systems in emulators | And, or, not over typed tests. Used by loot, quests, vendors, spawns and creature rules |
| `items`, `loot_tables`, `quests`, `objects` and the rest | | After the slice; see the audit |
| `spell_visuals`, `visual_kits`, `missiles` | `SpellVisual`, `SpellVisualKit` | Read by `client` only. The flight time is a rule, its path a visual |

**Maps carry names.** Coordinates live only in the map, as named markers, volumes and paths. Rows and scripts use the names.

### Numbers

**Start with WoW 3.3.5a's exact numbers at level 80. Change them later, on purpose.** A fight with known-good numbers shows whether our *rules* are right.

- **Source, in this order:** the 3.3.5a client tables; then TrinityCore for what only the server knows (†). A number on which the emulators disagree
  gets a comment saying so.
- **Every number is in a table,** also the ones that are constants in WoW: miss chance, critical multipliers, armour formula, global cooldown, gravity.
- **Two layers of files.** `data/baseline` holds WoW's numbers under our own ids and names, and is never tuned. `data/tuning` holds only the rows we changed and
  wins over it. The difference between them is the full list of our balance changes, and deleting a row undoes one.
- Only rows we use are written into the baseline, by hand. No bulk import of `Spell.dbc`, and no Blizzard names or texts.
- **So at equal level, as in WoW:** melee abilities miss 5%, spells miss 4%, dual wielding adds 19% to auto attacks.† Ratings convert by level, and resilience exists.
- Spells use their highest rank at 80. Lower ranks and levelling wait.
- **Loadouts.** The numbers assume gear, and items come later. `loadouts` gives each class fixed stats, ratings and a weapon, equal for everyone.

### Classes

A class is an id that other tables point to. It has no code and no type of its own:

```d
@Table("classes") struct ClassDef
{
    @Key ClassId id;
    @Ref!TextDef TextId name;
    Power power;                            // the main resource
    FamilyId family;                        // the family of its spells
}

@Table("powers") struct PowerDef
{
    @Key Power id;
    uint maximum;                           // 0: from class_levels and stats, as mana is
    float regenInCombat, regenOutOfCombat;  // per second; negative drains, as rage does out of combat
    uint pauseAfterSpendMs;                 // mana regenerates slowly for 5 s after a cast
    float shareDuringPause;
    bool startsFull;
}

@Table("power_gains") struct PowerGainDef   // rage from hits given and taken
{
    @Key uint id;
    Power power;
    GameEventKind on;
    float amount, perDamage;
}

@Table("class_levels") struct ClassLevelDef
{
    @Key uint id;
    @Ref!ClassDef ClassId class_;
    ubyte level;
    uint health, mana;
    int strength, agility, stamina, intellect, spirit;
    int attackPower;                        // the part that does not come from stats
}

@Table("stat_conversions") struct StatConversionDef
{
    @Key uint id;
    @Ref!ClassDef ClassId class_;
    ubyte fromLevel;                        // holds until the next row for the same class and stats
    Stat from, to;                          // agility to critical chance, strength to attack power
    float above, perPoint;                  // counts only points over the threshold
    @Optional @Ref!StatCurveDef uint curve; // instead of perPoint, where the gain is not a straight line
}

@Table("class_spells") struct ClassSpellDef
{
    @Key uint id;
    @Ref!ClassDef ClassId class_;
    @Ref!SpellDef SpellId spell;
    ubyte level;
    bool automatic;                         // known on reaching the level, without a trainer
    @Optional @Ref!SpellDef SpellId replaces;   // the previous rank
}

@Table("starting_items") struct StartingItemDef
{
    @Key uint id;
    @Ref!ClassDef ClassId class_;
    @Optional @Ref!RaceDef RaceId race;     // 0: every race
    @Ref!ItemDef ItemId item;
    ushort count;
}
```

- **Proficiencies** are passive spells with the effect `proficiency`, as in WoW: `misc` is the item class and
  `miscB` the subclass mask. A class gets them through `class_spells`, so wearing plate is something a character knows.
- **Conversions follow the layers** of section 3, so a derived stat may feed another, but never in a circle.
- **`cook` checks completeness:** every class has a row for every level, at least one automatic spell at level 1,
  and starting items that its level 1 proficiencies allow.
- **What still needs code** is a resource that `PowerDef` cannot describe, such as Death Knight runes. It becomes a
  new `Power` with its own rules, which any class may then use.

WoW's client tests class ids in a few places, such as `Glue/CharacterSelection.cpp:91` for hunters and
`Ui/ScriptEvents_Scripts.cpp:2891` for rogues and druids. Rule C8 forbids that.

## 7. Proof

These run with the tests:

1. **No code for ordinary content.** A test adds a class, a creature, a spell and a map from data files alone and plays them.
2. **No content in code.** `tools/checkdeps` also takes every name in the content tables and fails if one appears in an
   engine or `game` identifier or string. In `content`, it rejects literal ids, coordinates and tuning numbers.
3. **At least two of everything.** Two classes with different powers, two maps, fights of 1v1, 3v3 and 3v5, three sides at once, and two copies of one
   area at once. With the first creatures: a wipe with a clean reset.
4. **Reference coverage.** On a developer's machine, `cook` imports their own `Spell.dbc` and reports which kinds we lack,
   ordered by use. Imported rows never enter the repository or a build.
5. **The numbers match.** For each slice spell, a test compares the result at level 80 with one worked out by hand from the client tables.
6. **Order does not matter where it should not.** Applying and removing auras in random order always returns the same stats.

### First slice

A headless server, then the grey human and plain surroundings described in [LOOK.md](LOOK.md). Enough kinds to express the mechanics of every row in "Real rows":

- **Effects:** `schoolDamage`, `weaponDamage`, `heal`, `applyAura`, `triggerSpell`, `energize`, `addComboPoints`, `interruptCast`, `sanctuary`
- **Auras:** `periodicDamage`, `periodicHeal`, `modStun`, `modRoot`, `modSilence`, `modIncreaseSpeed`, `modDecreaseSpeed`,
  `modStat`, `modShapeshift`, `modStealth`, `schoolAbsorb`, `schoolImmunity`, `addFlatModifier`, `addPctModifier`, `procTriggerSpell`
- **Combat:** swing timers, `resolve` and `apply`, combat entries, `mayAttack`, stacking, diminishing returns for stuns and roots, death and respawn
- **Mode:** `elimination`, with any number of sides
- **PvP only.** No creatures, pets or loot yet. Creatures arrive with battlegrounds, so from the start no rule may assume that a unit is a player
- **Map:** a ramp, a wall, a ledge, a pillar and a pool, so that height, sight and water are right from the start

The slice also needs `classes`, `powers`, `class_levels`, `stat_conversions`, `class_spells`, `loadouts`, `match_modes` and `movement`.

With these, one mana class and one energy class get about ten spells and five talents each, with no scripts. No other
art until that fight is worth playing.

## 8. Prohibited

| # | Prohibited | Instead |
|---|---|---|
| C1 | A field on `Unit` for one spell or effect | An aura |
| C2 | `if (spell.id == ...)` outside a script | A kind, flag or family mask |
| C3 | Assuming two units, two teams or one enemy | Target selection and factions |
| C4 | Changing a stat in place | An aura or item modifier, then recompute |
| C5 | Coordinates, obstacles or spawn points in D | Named markers, volumes and paths in the map |
| C6 | A separate system for talents, items or potions | They cast or apply spells |
| C7 | A new kind for one spell | Combine kinds, or a script until a second spell needs it. The same holds for creature rules, objectives and conditions |
| C8 | Testing a unit's class id in rules, UI or client code | Ask what it has: a power, a spell, a form, a proficiency. Rows may test class through a condition, for trainers, quests and loot |
| C9 | A function that both calculates and changes state | `resolve`, then `apply` |
| C10 | Using faction as a match side | The side the match assigned |
| C11 | A second copy of a rule in the client: costs, hostility, tooltips, quest experience | The same function in `game` |
| C12 | Numbered parameters whose meaning depends on a type, in rules, objects, conditions or objectives | A union of structs with named fields |

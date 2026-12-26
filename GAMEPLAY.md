# Gameplay model

The `game` module follows WoW 3.3.5a's model: units, powers, spells, effects, auras, procs, talents.
This file says what we take, how it looks in D, and how we prove that it is data-driven. The survey behind it, covering every
system, is [docs/GAMEPLAY-AUDIT.md](docs/GAMEPLAY-AUDIT.md). **(open)** marks a choice listed there for the user; the text uses the suggestion.

We take the **model and the rules**, and at first the numbers and the **names** too, so that every row can be compared with WoW at a glance
(see "Numbers" in section 6). Code is written from scratch, as "Using the reference" in [ARCHITECTURE.md](ARCHITECTURE.md) requires, and art is our own.
Before the game is released, WoW's names get replaced: they are only in the data files. Nothing comes from earlier engine attempts.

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

The records are in [defs.d](game/source/engine/game/defs.d). Section 6 says where the rows belong. A field is added when the
first row needs it, so the records are still much smaller than WoW's. Where they differ in kind:

| WoW | Ours |
|---|---|
| `basePoints` plus a roll of `1..dieSides` | `min` and `max` |
| A spell family and a 96-bit mask | **Tags**: a spell lists names such as `finishers`, and a modifier or proc lists the tags it affects |
| `miscValue`, whose meaning depends on the kind | A named field for each meaning: `stat`, `schools`, `property` |
| Pairs of about 100 numbered target types | `TargetRule`: a shape with its measures. Origin, filter and pick come when a spell needs them |
| Columns of numbers | Text files where rows name each other: `trigger = relentless_strikes_effect` |

**Units.** Data is in milliseconds; the rules convert to steps, rounding up. Rules and maps are in **yards**, so that WoW's ranges and speeds stay exact.
Models are made in metres and converted on import.

**Rules the client data does not contain.** Emulators fill these gaps partly with code that tests spell and icon ids.
Ours are tables from the start:

| Table | Says |
|---|---|
| `stack_groups`, `spell_stack_groups` | Which auras replace each other, add up, or where only the strongest counts |
| `spell_procs` | Event, result needed (critical, dodge), tags, chance or rate per minute, internal cooldown, charges |
| `diminishing_groups` | Which control effects share diminishing returns, the steps, the reset time, players only or all |
| `immunities` | What an aura or creature is immune to: school, mechanic, dispel type, effect or aura kind |

## 3. Runtime state

| Type | Holds |
|---|---|
| `Unit` | Id, level, health, powers, stats, `Body`, `Combat`, `AuraSet`, `Casting`, cooldowns, swing timers, diminishing counters, **owner** and **controller**. Players, creatures and pets are all units |
| `Body` | Position, velocity, facing, size, medium (ground, air, water), platform it stands on |
| `Combat` | One entry per opponent, held by both sides, and threat for creatures |
| `Aura` | Spell id, **caster id**, stacks, charges, end tick, each effect's computed amount and next period. Owned once, with an **application** on each unit it affects, so one aura can cover a group |
| `Casting` | One current cast and one queued request per unit. Planned slots include channel, next swing and auto repeat |
| `PendingHit` | A launched hit under way: caster, target, arrival tick and what was already rolled |

- A unit has a **list** of auras. Two casters' bleeds are two entries, and nothing is a field such as `stunTicks`.
- State is derived: a unit is stunned while any aura of kind `modStun` is on it. Nobody sets or clears a flag. "In combat" is
  derived too: it means that at least one combat entry exists. Between players an entry ends 5 seconds after the last hostile act.†
  Whoever sees a unit is told that it fights (`MoverFlag.inCombat`), as in WoW, but not with whom.
- Any number of units can fight. No rule may assume two sides or one enemy.
- Each replicated field names its **audience**: owner, group, everyone near, or nobody. Hidden information is never sent.

**Stats** are never edited in place. Each is `((base + baseFlat) × basePct + flat) × totalPct`†, recomputed when an aura or
item changes. Removing a buff therefore cannot leave a trace. Two points complete the rule:

- Each stat declares how it combines. Movement speed is not a sum: the strongest increase and the strongest slow count.†
- Stats are computed in a fixed order of layers: primary, ratings, power (such as attack power), derived, caps. A conversion may only
  feed a later layer, and `cook` rejects any other.

**Modifiers** are auras that change other spells. `modifierFlat` and `modifierPercent` name a property (damage,
duration, cost, cast time, critical chance) and a list of tags. One applies when the spell has any of the tags; WoW compares
family masks in `SpellRec::IsAffectedBy`. The flat ones are added first, then the sum of the percentages applies, as in the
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

### Stored uses and conditional effects (ours)

A spell may have `maxUses` and `rechargeMs`. Each unit starts full. One timer runs while below the limit.
Launch spends a use, including a miss. Only an empty store blocks the spell until the next use. The normal
queue applies. A gain at full is lost. A gain below full preserves the timer unless it fills the store.
When the limit falls (another talent or class), so does what is stored, and a full store has no timer. When it rises, what was used before counts as used: the
new place fills after a whole recharge. A store from which nothing was ever taken is full.

A spell proc can require the attacker's own aura on the victim at contact, before damage. An absorbed hit
lands. A periodic proc belongs to the ticking aura. Its `restoreUse` effect gives the caster a use of the
spell named by the proc's trigger. A `resetCooldown` effect clears matching tagged cooldowns on reaching
the stack limit. These two general operations are approved under C7. Neither changes a school lock.

An `atMaxStacks` modifier has its listed amount once at the limit and zero below it. A cast records which
such modifiers changed its cast time at the start. Only launch consumes those bonuses. A refresh keeps
the same bonus, expiry followed by a new application does not.

**Property `duration`** (WoW's SPELLMOD_DURATION) changes how long the caster's aura lasts, before diminishing returns. **`effect1` to `effect5`** (after SPELLMOD_EFFECT1 and
its fellows) change the amount of one row of the spell, counted from its first. Ours: at -100% that row is gone. It reaches nobody, and a `leavesCost` whose `burns`
is gone takes its cost at the start like any other spell. A row with the amount 0 does nothing by itself, and waits for such a modifier.

An aura with `spreadRadius` moves on death to the nearest living ally in clear sight within that radius.
Break ties by unit id. Each caster's copy keeps its caster and amounts, starts a new duration and tick
schedule and replaces that caster's previous copy there. There is no hit roll.

### What lights a button up (ours, PLANS §35)

- **`on = struck`:** an enemy's direct hit has cost the unit health or a part of its shield. After Backlash 34939. That it answers to every kind of direct hit is ours. What ticks does not count. The trigger is only for the unit itself.
- **`everyMs`:** a `struck` proc does not happen again for so long. Backlash's text says 8 seconds. Only the server knows it, and a new round forgets it.
- **`on = periodic` with `requiresAura`:** the unit's own aura of that kind has just hurt or healed somebody; a blow on somebody immune does not count, a heal always does. After Nightfall 18094. Without `requiresAura` it belongs to the ticking aura, as above.
- **An aura with `charges` and `overrides`** turns a button into another form for one use: launching that form uses the charge up. The button glows meanwhile. With `ownCooldown` the form neither waits for the button's cooldown nor starts it.
- **`countsAtLeast`,** with `usesAllPower`: as strong as with so many points when there are fewer, and usable with none.
- **Which form wins:** the one that needs the most power. Of those that need as much, what the button itself has left behind (Sheathe after Execute) wins over what is lit up, that over a state that ends (Awakening), and that over what lasts. What is lit waits behind Sheathe. The order of the auras decides nothing, because a client does not know it.
- **`on = used`:** a button that was lit up has been used. Its trigger counts on the unit itself, and counts nothing while what the full count sets off still lasts. **`on = full` with `tags`:** the count is that of an aura of the unit with one of these, not its own. Together they are Awakening (PLANS §37).
- **`procChance`:** a modifier of what the unit's own chances are, without tags for all of them. What always happens stays so.
- **The effect `triggerSpell`:** the caster sets that spell off on each whom it reaches. After WoW's effect 64.
- **A proc is an event of its own** (`SpellTriggered`), told to whoever sees its caster. It ends no cast, and no counter answers what it sends, also not a missile in flight.
- **`insteadOf`:** an `overrides` effect that counts only while the button is that spell, and then before all others. One aura can so light up each shape of a button.
- **`missiles` at one target:** all fly at the target of the spell, `missileGapMs` apart.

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

**Our queue.** When a cast, applicable global cooldown or spell cooldown blocks a request, the server can keep it if the
latest of those deadlines is at most `queueMs` away (ours, 400 ms or 24 ticks). A newer request that qualifies for the queue
replaces the waiting one. On each tick new commands run first. After updating the current cast, the server checks readiness
again and retries the waiting request through step 1. A target can have disappeared by then.
[Wrath also allowed early casts](docs/audit/spell-queue-335a.md). Its exact cutoff and replacement policy remain unknown.

**Movement and cast starts in one step (ours).** Inspect valid movement commands for jump
intent without turning or moving anyone. At the request, use the actual restrictions and
modified cast time. Instants, ordinary grounded casts and requests already blocked by
casting or cooldowns keep their command order. A grounded root or deep water makes
a jump impossible, so the same cast remains interruptible in the same order with or
without that jump. If a later action frees the caster, takeoff can stop the cast.

A new movement-sensitive wind-up in air or with a possible takeoff waits only for this
step's movement. It reserves nothing. Command-time instants can win a conflict. An
interrupt sees only a cast already running. A matching cancellation removes the waiting
request. After all bodies move and before updating casts, check each remaining request
again in command order against the original target and current state. A newer qualifying
queue choice displaces an older deferred choice even if the newer one was then cancelled.
Movement alone never buys a queue slot. The decision about a possible takeoff or landing ends in this step.

At this boundary, takeoff or continued movement blocks a movement-sensitive start and
stops an active wind-up before completion. A stationary landing permits a start. Apply
the same check to a ready queue retry. A previous step's takeoff has no say. A press on an earlier step can still fail in the air.

**Stopping on the ground (ours).** Only a wind-up otherwise refused for movement
can wait for the single verified stop named by its request. The client sends at once,
before sampling the release or on the first stopped sample. A wait holds no resources,
timer or cast bar on the server. An ordinary queue prevents a wait. A new accepted
queue reservation, a legal start or another eligible wait permanently replaces it,
even if cancelled or later refused. Rejected presses leave it alone. Escape matches
the request number. On the stop step process the actor's fresh commands first,
including instants, then check the surviving request once against its original
target and all current rules before the next actor. Interrupts see only started
casts. A failed check ends the request. There is no retry or wait for landing.

The client runs step 1 to grey out buttons. **On a ready key press it shows the cast bar, the global cooldown and the swing of an own instant attack at
once**, and undoes them when the server refuses that request id. WoW waits for the server with all but the global cooldown; we differ on purpose.
A press during a predicted or confirmed cast leaves its bar, pose and global timer alone. A queued spell shows its own bar,
global timer or instant swing only when the server starts it. Time spent waiting in the queue fills none of the next bar.
If movement is unresolved, a press that depends on it goes to the server immediately with button feedback
and press sound only. The first failure in step 1 still decides. For visibility, range, facing, sight or movement
the server determines that failure and any lower-priority error. Definite local refusals and queue limits stand.
An unsampled possible jump or a possible landing also sends a movement-sensitive
wind-up immediately with only its press cue. If upward speed will still be positive
at the floor check and the body cannot enter water, a settled flight still refuses
locally. A disputed trajectory still goes to the server. An ordinary instant keeps
its prediction. This changes neither input sampling nor the server's receipt order.
Escape cancels the visible bar first. Without a bar it cancels outstanding uncertain requests in submission order,
once per request, keeping the target until they resolve. An accepted launch always plays.
When the server confirms a predicted cast, the bar keeps its filled part and stretches the rest, so it is full when the launch arrives. The client never
predicts a result: damage, auras, a hit or a miss. White swings start with the server's result. Health changes at once; the number, sound and flinch
of a swing wait for the contact in the animation, at most 0.7 s. The server runs all of it and decides.

```d
@Effect(EffectKind.schoolDamage) void schoolDamage(ref CastContext cast, ref Unit target, int amount) { ... }
@AuraEffect(AuraKind.modIncreaseSpeed) struct IncreaseSpeed { static void changed(ref Unit target); }
```

The dispatch table is generated. **`cook` refuses a row whose kind has no handler**, so data cannot silently do nothing.

**Auto attacks** are not casts. Each hand has a swing timer; time left over from a late swing carries into the next. One roll on one table
gives the result: miss, dodge, parry, block, critical or hit.† Damage goes through the same `resolve` and `apply`.

An aura can change the damage of auto attacks on both hands by a percentage (ours). Weapon damage in an ability
keeps its full value. WoW's aura 163 changes the total damage of a critical hit in the named schools, including
auto attacks and abilities. It is separate from a spell modifier that changes only the extra damage of a critical hit.
Both the opening hit and the ticks of a bleed ignore armour. A spell flagged usable while stunned passes the stun
check for both the button and the cast. The other checks still apply.
**Openings (ours).** With `earnedCritFactor` a direct hit is critical exactly when its target is stunned or thrown by force. `openFactor` of a spell replaces that factor: 2 for a great blow, 1 for a small one, which is then never critical, and nothing for the general one. Whatever a spell sets off has its own.
**Trading (ours).** Every spec has exactly one ability that ends a stun, with the same cooldown. One that brings its caster back to a place works in a stun only when the place is already there. `spentWhenEvaded` puts a spell on cooldown also when its target is out of reach, out of sight or no longer in front before the cast ended, whoever of the two moved; a cast that its caster stops costs nothing.
**Points that float around a body (ours).** A power with `pointMs` comes back one by one by itself, and everybody sees the exact number (`rubble`). A spell that pays with all of it counts what it had at the launch, also in what its place does later.
**Feints (ours).** A spell with `feintMs` can be pressed again during its cast. Nobody else learns of it before the end: then nothing happens and only `feintMs` of cooldown begins. Its caster can also stop it with another key, which costs the same, but then everybody sees it at once. It costs the same as well when its target gets away. A press is a feint only if it says so (`again`): 0.25 s or more after the last one, with the cast on the screen. The client judges that, since presses bunch up on the way to the server. So hammering the key is no feint. One that arrives when no such cast is under way is dropped. On a line that loses packets a feint in the last tenth of a second can come too late.
Stopping a cast ends the global cooldown that runs. So every spell with a cast needs one of its own, or it would wipe out that of another ability.
**Places that break (ours).** `breaksAt` ends a place when one blow takes so many percent of its owner's health, with what it had laid on others. `aloft` keeps its unit out of places on the ground, also out of a line that locks at the end of a cast. Floating over an edge costs nothing, and neither does landing inside.
**Grounded (ours).** Nobody with `grounded` leaps, dashes or steps behind anybody. What ends a stun (Ghost, Decoy) still works: it is a way out.
**Weak points (ours).** With `weakPoint` its unit's spells in `affects` count somebody as open who has at most that percent of their health.
**Through walls (ours).** A spell with `throughWalls` asks for no clear view, so it also reaches into smoke and through a Domain. It has no missile. Stealth still hides.
**A moment (ours).** After a Cut its button becomes a form with `tooEarly` for as long as the second blow is under way, and then for 0.4 s the great one. Any cast ends the waiting (`auraBreaks = casting`), so a press too early loses the moment. A press too early is no ability: nothing is paid for it, and it is not "the last one used". A lock on the last one used also locks the button of a form that has a cooldown of its own.
**Caught changes of place (ours).** A spell with `swapPlaces` that is caught is only stopped. Thrown back it would be the same change.
An aura that somebody brought on themselves (the machine's shutdown) also has `forbids`, so that the ability that ends stuns cannot take it off.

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

**What exists.** One choice of a mind for every unit that the computer plays, `game.minds`: `game.practice` with the tables `practice` and `practice_moves`
(when, which spell, in which order; `inCombo` for those that belong together), or `game.encounter` for a creature. `game.partner` says whom it fights: the nearest, and another only at less than half of the way, or nearer and in the open once the first one stays behind something for its reaction time (ours), or with the aim `ward` one person past all others.
For an empty seat in a match, a computer that heals (`heals` in `practice`) comes only to a side where somebody fights already, and only one: two of them make a match that nobody can end. Ours, WoW's arena has no computers.
A mind reads the world, gives the same commands as a player and changes nothing itself. Its random
numbers are its own, never the fight's. The three layers above are not built.

Every encounter has a headless test that engages, wipes and wins. After a wipe, the area must equal its starting state.

## 6. The tables around spells

| Ours | WoW | Note |
|---|---|---|
| `classes`, `races`, `class_races` | `ChrClasses`, `ChrRaces`, `CharBaseInfo` | A class names its power. What a race gives is passive spells |
| `powers`, `power_gains` | Code | How each resource fills and drains |
| `class_stats` | Server side† | A class's own value of each stat, by level |
| `stat_conversions`, `stat_limits` | `gtChanceToMeleeCrit` and similar; formulas in server code† | What a point of a stat gives, and the diminishing returns on avoidance |
| `combat_rules` | Server code† | One row: the attack table, armour, resilience, pushback, reach. Level difference comes with levels other than 80 |
| `starting_items` | `CharStartOutfit` | By class and, optionally, race |
| `talent_trees`, `talents`, `talent_ranks` | `TalentTab`, `Talent` | Tier, points needed, prerequisites, one spell per rank |
| `class_spells` | `SkillLineAbility` | Who learns what, and which rank replaces which |
| `forms` | `SpellShapeshiftForm` | Stealth and stances; action bar, preset spells |
| `creatures`, `creature_levels`, `creature_ranks`, `creature_abilities` | Server side† | A harder difficulty lists only what changes. Built so far: `creatures`, a class that only the computer plays and how much wider than a person it is |
| `encounter_phases`, `encounter_moves`, `encounter_rages`, `encounter_helpers` | `creature_spell_list` of CMaNGOS† | Ours: what a creature does, and when, and who comes to help it. See "Whoever learns" |
| `mission_forms` | `MapDifficulty`† | Ours: how hard the enemy of a mission is |
| `lesson_kinds`, `spell_kinds`, `lessons`, `spell_stops` | None | Ours: what somebody can learn from the blows they take, and which cast different kinds of attack stop |
| `spawn_points`, `spawn_groups` | Server side† | One system for single spawns, packs, pools and patrols |
| `maps`, `zones` | `Map`, `AreaTable` | "Zone" is a named part of a map. An **area** is always the server's unit of simulation |
| `movement` | Constants in the client | Speeds, gravity, jump, step height |
| `factions`, `faction_relations` | `FactionTemplate` | Who may attack whom outside a match |
| `match_modes`, `match_objectives`, `match_score_rules` | C++ for each battleground | Modes are built from objective kinds, as spells are from effects. Built so far: `match_modes` and `match_objectives`. `ends` says how one is won. With `hold` a place is held, see "Holding a point". With `lastSide` the last side with a living unit wins. With `goals` nobody counts the living: each side that has goals gets a verdict once (won, home or lost), and the match is over in the step after the last one. At `limitMs` whoever has none has lost. `roundsToWin` and `breakMs`: see "Rounds" |
| `conditions` | Two systems in emulators | And, or, not over typed tests. Used by loot, quests, vendors, spawns and creature rules |
| `items`, `loot_tables`, `quests`, `objects` and the rest | | After the slice; see the audit |
| `spell_visuals`, `visual_kits`, `missiles` | `SpellVisual`, `SpellVisualKit` | Read by `client` only. The flight time is a rule, its path a visual |

**Maps carry names.** Coordinates live only in the map, as named markers, volumes and paths. Rows and scripts use the names.

### Numbers

**Start with WoW 3.3.5a's exact numbers at level 80. Change them later, on purpose.** A fight with known-good numbers shows whether our *rules* are right.

- **Source, in this order:** the 3.3.5a client tables; then TrinityCore for what only the server knows (†). A number on which the emulators disagree
  gets a comment saying so.
- **Every number is in a table,** also the ones that are constants in WoW: miss chance, critical multipliers, armour formula, global cooldown, gravity.
- **Where the rows go.** `data/baseline` holds WoW's numbers under WoW's names and our own ids, and is never tuned.
  `data/classes` adds our own classes and abilities, only in the set `free`. `data/tuning` changes fields of existing rows.
  Deleting a tuning row undoes that change.
- **How tables combine.** Read the folders in `data/content_sets.txt` in order. The first file supplies a table.
  In a folder listed in `adds`, each row must have a new name. In an ordinary patch, each row must already exist.
  A duplicate addition and a misspelled patch are both errors. The last folder still replaces the tables named in `whole`.
- Only rows we use are written into the baseline, by hand. No bulk import of `Spell.dbc`, and no Blizzard descriptions.
- **So at equal level, as in WoW:** melee abilities miss 5%, spells miss 4%, dual wielding adds 19% to auto attacks.† Ratings convert by level, and resilience exists.
- Spells use their highest rank at 80. Lower ranks and levelling wait.
- **Loadouts.** The numbers assume gear, and items come later. `loadout_stats` and `loadout_weapons` give each class fixed stats, ratings and weapons, equal for everyone. **These numbers are ours, not WoW's.**

### Classes

A class is an id that other tables point to. It has no code and no type of its own: `classes` names its power, and
`class_stats`, `stat_conversions`, `stat_limits`, `class_spells` and the loadout tables refer to it.

- **Proficiencies** are passive spells with the effect `proficiency`, as in WoW, and name the kinds of item they allow. A class gets them through `class_spells`, so wearing plate is something a character knows.
- **Conversions follow the layers** of section 3, so a derived stat may feed another, but never in a circle.
- **`cook` checks completeness:** every class has a row for every level, at least one automatic spell at level 1,
  and starting items that its level 1 proficiencies allow.
- **What still needs code** is a resource that `PowerDef` cannot describe, such as Death Knight runes. It becomes a
  new `Power` with its own rules, which any class may then use.

WoW's client tests class ids in a few places, such as `Glue/CharacterSelection.cpp:91` for hunters and
`Ui/ScriptEvents_Scripts.cpp:2891` for rogues and druids. Rule C8 forbids that.

### Button and aura descriptions

`spell_texts` names effects by their position in the spell. A calculation in `game.amounts` takes
either the combat roll or the low and high ends of the same roll. The client never advances a
generator. Damage is before critical hits and defences. Round each tick to whole damage before
adding up the ticks. The readiness line uses `freeFrom` including school lockouts, before the GCD.

A part in square brackets holds only sometimes (`tiptext.d`): `[4:text]` while the unit's spell has its fourth row, `[!4:text]` once something has
taken that row away, `[1.triggers.2:text]` for a row of what it sets off, and `[anchor:text]` and `[hungry:text]` with such an aura on that spell. `{weight}` and `{weight.most}` say how much one mark of the unit slows, and all of them. `{3.now}` in an aura is how many percent its third row does at the moment, with all stacks. At load both sides
are read. `{1.changes.cost}` is the cost of the spell that the first row changes, with this passive alone.

Check numeric aura descriptions against a unique fixed base build. Reject
ambiguous sources, rolls, stats and stack variation. A temporary school modifier
can change periodic damage at launch. In this case only the original tick snapshot
can describe a running effect. Use the actual amount even after the caster's
buff expires, transfer or sight loss. A numeric periodic description requires
one periodic damage effect in its aura. See [tooltips](docs/audit/tooltips.md).

## 7. Proof

These run with the tests:

1. **No code for ordinary content.** A test adds a class, a creature, a spell and a map from data files alone and plays them.
2. **No content in code.** `tools/checkdeps` also takes every name in the content tables and fails if one appears in an
   engine or `game` identifier or string. It does this for spells and classes now; other tables join as they come. In `content`, it rejects literal ids, coordinates and tuning numbers.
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

**State on 18 December 2026.** The rules of the slice run headless, and the tests play 1v1, 3v3, 3v5 and three sides with bots. Still missing from the lists above:
healing, silence, shapeshift forms, stack groups beyond "the same spell of the same caster replaces itself", falling damage, and the checks in `cook`.
Movement, collision and line of sight work on the map in [data/maps/small_arena](data/maps/small_arena). The loadout numbers are guesses of our own, because no source we read gives a full set of gear.

With these, one mana class and one energy class get about ten spells and five talents each, with no scripts. No other
art until that fight is worth playing.

## 8. Prohibited

| # | Prohibited | Instead |
|---|---|---|
| C1 | A field on `Unit` for one spell or effect | An aura |
| C2 | `if (spell.id == ...)` outside a script | A kind, flag or tag |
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

## Grounded travel (ours, step 4d1)

A displacement of the caster can require an enemy as a direction reference. Validate that
enemy exactly as for a targeted spell. A centre range uses the inclusive three-dimensional
minimum and maximum without the ordinary reach allowance. At launch lock the horizontal
direction and budget. A direction needs a nonzero horizontal separation. A self displacement
is a launch action only. It never rolls, lands, attacks, procs or changes combat links.

Allow only a grounded, living caster free of roots, stuns and active travel. Check the first
swept movement before paying. No progress refuses the cast. Otherwise the ordinary launch
pays once even when the path ends early. The first accepted move wins. The ordinary queue,
casting priority and interruption rules apply. Even off the global cooldown it cannot cancel
a wind-up. An immediate launch wins over this step's attempted jump in either command order.
A queued start after movement checks the resulting medium. Travel counts as movement through
its last step. Allow turning, consume jumps without takeoff (unless the path has a `leapSpeed`, below), ignore steering and speed changes.
Root, stun and death end it. Use the same stepBody for prediction, replay, offline and server.
A path can wait before it moves and start slower or faster than it ends. It can hold its enemy from
the end of the wait until it is over. The hold is no root: no diminishing returns, and it does not
stop a path already under way. Otherwise it holds like one: no jump, no travel of one's own, no throw, and
whoever is in the air falls straight down. See [wait and easing](docs/audit/movement-foundation.md#wait-and-easing).
Stop at first obstruction, loss of connected walkable support or swimming depth. No extra
damage, climbing assistance, sliding, chasing or movement after reaching the budget.

### Direction from the press (ours)

A displacement with direction fromInput needs no unit. Resolve its horizontal direction
from the press's movement keys and body facing. Opposing keys cancel on each axis. No
net direction means no cast or reservation. All directions, including backward and
diagonal, use the row's speed and distance. A normal queue reservation keeps that input
even through a turn or release. At admission use the current body, restrictions and
terrain. Then use exactly the same path check, payment, collision and interruption rules
as for movement relative to an enemy. Travel never changes the selected target.

## The second jump (ours)

With `airJumpSpeed` in `movement` above 0, a jump requested in the air takes off again, once until the body has touched ground or water
(`airJumped` on the body). The keys of that step give the horizontal way at the speed that is allowed now, none give none, and the vertical speed is the
row's, whatever it was. It is refused while a path carries the body, forced or its own (but see `leapSpeed` below), and to whoever is held. It is a takeoff like the first:
the same step decides it for prediction, replay, offline and server, and the same `JumpResult` answers the press. The set `wow` has 0.

A place on the ground counts 2.75 yards up and down (`reach` in `game.zones`): more than the 2.69 yards that two jumps reach, less than a ledge of 3.

### Forgiving presses (ours)

Two columns of `movement`, in milliseconds, 0 for none and 0 in the set `wow`. A free second jump always runs at once, so neither delays it.

- **`jumpMemoryMs`:** a press in the air with no jump left is remembered so long (`Body.remembers`, in steps) and runs in the step after the landing. The keys of that step give the way. A root, a stun, a throw and water forget it. A cast that needs standing is refused while one is remembered, as while a jump is pressed.
- **`ledgeJumpMs`:** so long after walking off an edge (`Body.ledge`) a jump is the full first one, and the second is kept. A jump, a root, a stun, a path and water end that time.
- **A late press keeps its way.** When the server hears a jump late, it runs on a later input, but with the keys and the facing of the press (`Body.takeoff`). Of several late presses the newest counts. A place or a speed is never taken from the owner.

### A path in the air, and a jump out of it (ours)

Three columns of `spell_effects`, only for a path that goes as its caster runs:

- **`fromAir`:** it may begin in a jump or a fall, which goes on underneath. What the jump had of its own way comes back at the end.
- **`oncePerFlight`:** from the air only once until the body has touched ground or water (`Body.airTravelled`). A second jump does not give it back.
- **`leapSpeed`:** a jump ends the path and goes on along it at so many yards a second, or at the speed of a run if that is more. On the ground it is the first jump, in the air the second. From the path's second step on: a press together with the spell runs one step later, so the spell is not lost. With no jump left the press is remembered as above. A slow at the takeoff counts, a later one does not. Whoever is held or `grounded` cannot, and neither can whoever is thrown.

## Forced movement on direct damage (ours)

A single targeted direct damage effect can also displace its victim away from the caster.
Freeze the horizontal axis when applying the hit. Pay, roll, consume bonuses and process
damage and procs exactly once. A fully absorbed hit qualifies. Miss, dodge, parry, immunity,
death, zero axis, root, stun or no first-step progress give no path. No new interrupt.
Movement breaks stationary casts when the body actually moves, under the usual cast rules.

Reserve the first eligible hit per victim in event order. Keep the impact step's movement,
including any takeoff. Recheck after the match update. Install only on a surviving, free
body with a valid first step. Start moving next step, whether the hit was an immediate
instant, queue retry or completed wind-up. Already launched travel keeps its cost.
A reservation blocks later voluntary starts. Hold only an otherwise legal queued self
displacement competing with a direct hit due on its unit in the rotating cast pass.
Recheck it once after the pass, before projectiles. Refuse before payment if reserved.
Never refund or retry a refusal. Ignore further pushes through the last forced step.

The effect can name a spell for the wall (`triggerSpell`). The thrower sets it off right after
the step in which the throw ends against something solid and higher than a step, also when the
victim stood against it already. A ledge, water, a stun or a dead thrower sets off nothing.
A `pull` (effect 124) is the same path towards the caster, as far as the caster's reach.
`periodicTrigger` (aura 23) sets off a spell in every period, with `onceEach` once for each unit
it could move. What such a spell sets off can set off nothing more.

Walk supported ground as for self travel. In existing flight override horizontal motion
only. Consume one tick of gravity and at most one tick of travel across landing. A wall
stops horizontal force. Root, stun or death ends it without suspending a
fall. Keep the ordinary rules for turning, jump attempts and resuming movement.
See [first contact and examples](docs/audit/movement-foundation.md#forced-movement-in-existing-flight).

A queued attack contributes a possible impact to this pass only when its
effective cast time is zero. Use the same modifiers as at cast start. Starting
a wind-up cannot hold back another unit's voluntary movement. A wind-up
already due to finish still competes. Eligibility never rolls the attack.

The last forced step includes a full-length step ending exactly against
a blocking wall. Retain the attained position and release horizontal control
at contact. Allow an otherwise legal cast or jump on the next step. A surface
parallel to travel, ordinary ground support and movement away do not block it.

## Power in whole points (ours)

A power with `pointMs` comes back one whole point at a time. Only whole points can be spent, and the time already
gone towards the next one is kept. A `hastenPower` effect of a hit that lands brings the next point closer. A spell
with `usesAllPower` spends every whole point, needs at least its cost, and an effect with `perPowerPoint` is multiplied
by the points spent. Growths are such a power. Rows only: `powers`, `spells`, `spell_effects`.

**Who goes first in a step** turns round with every step: first to last, then last to first. So of any two units,
however many there are, each goes before the other every second time.

## Talents chosen during a match (ours)

A `talents` row gives one class one passive spell in one row of `talent_rows`. There may be any number of rows, and of choices in each.
What a talent does is effects and procs like any other passive; there is no code for a single one.

- `ChooseTalent` may come at any time. A row opens for everybody `opensMs` after the start. Until then the choice is a plan
  that can change. When the row is open the choice is final for the match. A dead unit gets it when it lives again.
  With rounds the match began when the first of them did, and in a break nothing comes into force.
- Rows open at the start of a step, before anybody moves. The server checks class and row and ignores anything else.
- `Unit.talents` are in force, `Unit.planned` wait. Everybody who knows the unit is told the first, and only the owner the second.
- What somebody chose last for each row and class is saved with the character, as in WoW, and the next match begins with it as a plan.
- New for them: `movingShare` (for so many percent of its cast the caster may move; the client marks the place on the bar),
  `uninterrupted`, `healPercent`, `maxUses` and `slow` as properties that can be modified, `state` on a modifier (only against a
  frozen, bleeding or infested target) and the proc `broken` (a shield is used up).

## Rounds (ours)

`game.rounds`. A mode with `roundsToWin` is won by the first side with so many rounds, and `breakMs` come before each one, also the first. After one in which somebody fell `pauseMs` come before that. Without the columns a match is one fight. So is
one with a creature in it. The set `free` has 2 rounds, 8 s and a pause of 2 s on WoW's `elimination`; the set `wow` has none.

- **The pause** (the user, 23 December 2026). The step of the blow decides the round, and casts stop in it. After that nobody acts and nothing hurts. Bodies only come to rest: whoever was
  in the air lands. The blow that decides the match has no pause, and neither has a round that somebody wins because all others have left (ours): there is no death to see.
- **The break** is steps like all others, but only `ChooseTalent` counts in them. The first of them puts everybody back where they first stood. As
  `World.restore`, but also cooldowns, stored uses and locks begin anew, and nothing is left on the ground or in the air. Talents and what was `given` stay.
- **Counted from the beginning of each round:** dampening and `laterMs`. **Counted from the first and running on in the breaks:** when the rows of talents open.
- **If all fall in one step** nobody has the round, and it is played again.
- **`limitMs`** runs from the first step, also in the pauses and breaks. When it is over the match is, at once, and whoever has won most rounds wins it. If two sides have as many, nobody does (the user, 23 December 2026).

## Holding a point

`game.holding`, `game.respawning`, `game.changing`. A mode with `ends = hold` has exactly one row in `match_objectives`: a named place of the map and its `radius`. The seconds and yards are ours, the shape of the bar is WoW's.

- **Who counts:** everybody alive within `radius` whom no aura of stealth hides. The dead of this step count for nobody.
- **The bar** moves for the side with more there than any other, by its difference to the second largest (WoW's outdoor PvP, TrinityCore `OutdoorPvP.cpp:315-350`). With one more it is full after `takeMs`, with `mostMore` or more
  after `fastMs`, and evenly between them. In the bar of another side it empties first. With equal numbers, or nobody there, it stands still.
- **The holder** is whoever filled it last, until it is empty. Each step of holding counts, also with nobody there. After `holdMs` the round is won. Its last step waits while a living enemy stands on the point.
- **All sides are counted before anybody wins.** At `limitMs` whoever has most rounds wins, then whoever has held longest in this one, else nobody.
- **A new round** begins with an empty point and no score, and always after the pause.

**Coming back** (ours; WoW brings everybody back each 30 s). `waveMs` 0 means that nobody does. The first death of a side begins a group that comes back after `waveMs`. Whoever falls within `joinMs` of it, that step too, comes with them. The next begins
another. A fallen side does not end the round. They stand where they first stood, with full health and starting power, and without auras. Cooldowns, stored uses and talents go on, and so does what they have in the air. A shot at them is gone.
Whoever a friend raised first does not come back a second time.

**Another class or talent** (`mayChange`), only in a mode with `waveMs`: while dead, in the break but not in the pause, or within 10 yards of one's own start, 3 up or down (ours), and out of combat.
`ChooseClass` counts at once at the start and in the break, and on coming back for the dead. Then a chosen talent of an open row can be replaced too. Whoever changes class loses their shots in the air and their auras on others.
Cooldowns stay with the spell, so changing and changing back gives none back. Techniques of other classes wait on the unit (`Unit.shelved`), and the vow stays.

## Vows (ours)

A vow is a talent in a row with `moment = inCalm` (the user, 23 December 2026). It belongs to the character, not to the match: `spawn` is told which one somebody brings, and it is in force from the first step.
There is one, never two. A vow is a passive for every class, and its row does not open later (`rulecheck`).

- **Swearing another** is `ChooseTalent` too. In a place without a mode, out of combat and alive, the new one takes the place of the old in the next step. In a fight it waits until the fight is over. In a match it stays a plan
  to the end, so the enemy never meets another vow than the one whose mark they saw, and the next match begins with it.
- **`laterMs` and `laterSpell`:** the passive becomes another one that long after the round began. Without rounds it counts from the first moment of the fight (`Unit.fightBegan`), and goes back when that is over.
- Percentages of several sources multiply, but those on a cooldown are added up first.

- **Aura `forbids`:** spells with its tags fail with `forbidden`. **`paysHealth`:** each use of a lit button costs so many percent of all health. **`modLitPercent`:** what a lit button does counts so many percent more. Lit is a spell that stands in for another because of an aura with charges.
  It is no damage: nothing absorbs it, it gives no Strain, and the last point of health stays. **`revealed`:** enemies are told this unit's cooldowns (`OpenCooldowns`), as long as they can see it. Locked schools are not told.
- A cooldown modifier without `affects` counts for every spell and also shortens the time to the next stored use. Only cooldowns may be modified so.
- **`dampening`** (after WoW's Dampening): from `afterMs` of a match or a round on, everybody alive gets its spell every `everyMs`. It stacks, and its `modHealingTakenPercent` makes less of all health that comes back and of new shields. Not in a match with a creature in it (the user, 23 December 2026).

## Spirits (ours, PLANS §54)

A spirit is a talent in a row of its own, chosen in calm. Spirits and vow are **one whole choice**: `ChooseWhole` is checked by `whyNotWear`, the only place that says why not, and counts whole or not at all.
`choice_rows` says which rows belong to it and how many of each. Somebody who wears one cannot swear a vow by itself. `vow_terms` says what a vow gives instead of strength.
`open_choices` says for a mode which of the two choices counts there, and whether it must be earned. In a fight or a match it waits, as a vow does.

A row of a spirit names **kinds of buttons**, never a spell of a spec: `class_buttons` gives a spell a tag for one class, and `isAny` asks for a tag of either sort. Every form of a button is of its kind. The kinds below are in `habits.d`, sit in passives, and do not add up.

- **Aura `splits`:** `min` percent of each direct blow of these spells comes `periodMs` later (`World.lates`). It has struck already: no roll, no wall, no counter. Immunity and shields count as they are then. It does not throw, and sets nothing off.
- **`robs`:** a spell of these that is for enemies takes `min` points of the power that the target's ultimate needs, once when it lands, and gives none of that power to its caster. Another power, such as Growths, still comes. A heal gives what it always gave.
- **`wakes`:** these spells can be used in a stun and end it. What they put up then lasts `min` percent shorter.
- **`returnsTogether`:** their stored uses come back all at once, `periodMs` after the last was spent. Each use makes them wait anew.
- **`modHelpTakenPercent`:** healing by anybody but the unit itself.
- **`revealed` with `affects`:** only the cooldowns of those spells are told.
- **`spreads` and `chains`** go on from the target only to whoever stands in a free line from it and would not wake by a blow (`goesOn`). A stun that strikes several by itself (`Strikes`) is shorter for none of them, and `chains` then holds one more, who is not among them.
- **`stepsBehind`, `hooks` and the property `travel`** take the whole row of the button's own path and change only where it leads and how fast (`dashes.d`).
- **`onlyShared`** on a modifier: it counts only if the unit's last defence found a friend to share with (`sharesShield`). Asked at the launch, before the amounts.
- **What waits for the next use of a button** (a modifier of `damage` with charges) waits on for the first blow, if that use strikes only later (`carryOver`).
- **`burnsDown`:** whose time is over falls at the end of the step, all at once (`candle.d`). So no turn decides who is saved by whose fall.
- **Properties:** `feint` gives a wound-up spell a feint, or a longer one. `healing` is what a spell heals. `duration` also counts for places that a spell lays down. `range` also for a leap and for a line. `maxUses` can be less than nothing, but one use is always left.

## Natures (ours, PLANS §55)

A nature is a talent in the row `nature`, and a half of a neighbour one in the row `leaning`. Both are passives, and no code knows one of them by name. What they need is general:

- **Distance when it lands** (`nearness.d`): aura `modDoneAtPercent` changes what its wearer does to whoever is `within` so many yards, that many counted, or `beyond` so many, that many not. It is measured from middle to middle each time something lands, also each tick, each white blow and each heal; oneself is at 0. What is worked out from another blow (leech, a share for friends, half of a blow that is sent back: `Hit.measured`) is not changed again, and a shield never is. Emulators have a like thing for a single talent only, so the rule is ours. With `affects`, `fromRange` or `belowRange` a row counts only for whoever has such a button. So a melee is known by the reach of its main attack.
- **Luck that counts** (`luck.d`): with aura `countsLuck` and the amount 1 a proc does not roll, but comes every so many tries: 100 by its chance, to the nearest whole number. 15% is every 7th, 35% every 3rd, 5% every 20th. With an amount above 1 the dice stay, and it comes at the latest after that many times the number. The wearer counts for each trigger, only what would have rolled. A new round begins anew, and so does whoever changes what they have chosen. What always comes is no luck. The luck of a place (`luckSpell`) and of a tick (`periodicProc`) is luck too, for whoever owns it. A place keeps its own bounds, but for whoever counts: they have the count alone.
- **`procChance` with `affects`** changes only the chance of what a spell with these tags sets off.
- **Beats of a held spell** (`paces.d`): a modifier of `castTime` changes how far apart its beats are, and the whole takes as many beats as before. TrinityCore does so with SPELLMOD_CASTING_TIME for the duration and each period.
- **Stored uses** come back by `cooldown`, as a cooldown does. That holds for the time in which all come back together (`returnsTogether`) and for a button that takes two uses.
- **Time that cannot be saved** (`paces.lossShare`): an aura that shortens the global cooldown of a spell and weakens it too takes only as much of its strength as it saves of the time it means to save. Whoever is at the floor of the global cooldown loses nothing. This is general and ours.
- **`fromRange` and `belowRange`** on a modifier: only spells that reach at least so far, or less far. What counts is the reach in the spell's own row, or the leap in `leapsFrom` if that is farther. `range` also changes a leap and a line.
- **`modPowerRegenPercent` with `affects`** counts for a power that a button of one's class with one of these tags costs.
- **`modLitLastingPercent`:** what lights a button up lasts so many percent longer.
- **`notWhenEmpty`** on a modifier: the quick form that a button has while it cannot be paid for stays as it is. The stored uses are those of the button and come back in its time.
- **`button_parts`:** a spell that a button sets off belongs to it. What changes the `damage` or `periodicDamage` of the button changes that too, and its luck is the button's. A form is not in the table, because it is its button already. Damage, healing and shields all follow `damage`, after TrinityCore, where SPELLMOD_DAMAGE counts for healing too.
- **`beside`** on a talent (`leaning.d`): only for whoever has chosen one of these. So nobody leans towards the opposite. Whoever chooses sends the vow, the spirits, the nature and the leaning as one (`choice_rows`), and it is taken or refused as one: two natures, two leanings, or one that is no neighbour. In a fight it waits until there is calm. A vow sworn alone counts on both grounds and takes its place in the whole choice of each (`spirits.sworn`). A vow that pays for spirits gives way only to a whole choice.

## Techniques (ours)

A technique is a talent in a row with `moment = inCalm` too, but of one class: the first of its row is `technique_plain`, the button as it always was. The character keeps one for each class, and `spawn` takes what is for the class that comes.
Changing it follows the rules of the vow. A technique that puts another spell in the place of a button is a form like any other (`formOf`), so cooldown, cost and tags are those of its rows.

- **Aura `puppet`** (`puppets.d`): its unit walks as the aura's caster really moves: whoever pushes against a wall leads nobody. The server carries it in short paths of 8 steps, as with a throw, so no client has to guess. Walls and ledges stop it as they stop a throw. Not a stun: what needs no legs can be used, and great blows find it open.
- **Effect `raise`** (WoW's 113): a friend who has fallen stands up where they lie with `min` percent of all health. Only such a spell can be aimed at somebody who has fallen, and it does nothing else to them (`rulecheck`). A round is decided in the step in which the last of a side falls, so it only helps while the healer still stands. They bear as much dampening as whoever raised them.
- **`sendsBack`** on a `counter`: the ability is used up and strikes whoever used it, as it was rolled. It is never sent back twice. A held spell is only stopped, and so are a change of places and the hold of a leap.
- **`enemySpell` with `periodMs`** on a zone without walls hits each enemy inside at every period. One can aim in and out.

## Places on the ground (ours)

A `spell_zones` row lays down a circle or a line. WoW has areas that stay but no warnings, so both ways to begin are ours.

- `beforeLaunch`: `leadMs` before a cast ends, every condition of the launch is checked for the last time and the line is
  laid from the caster towards the target. If a condition fails, the cast stops and costs nothing. From then on the target
  may go anywhere. Its effects have `shape = zone`: they hit every enemy inside whom the caster can see. A cast that is
  pushed back moves the end of its zone too, and one that stops takes the zone away.
- `broken`: when an aura's shield is used up, but not when it runs out, `count` pieces fall `away` yards from the unit, on the
  ground and on this side of a wall. After `restMs` the owner gets `ownerSpell` by stepping on one, and an enemy destroys it.
  A friend cannot take it. If two arrive in the same step, the turn order of the step decides.

A unit is inside when the middle of its feet is. All zones of a unit go when it dies. Everybody in the area is told about
every zone, but not who laid it if they cannot see that unit. The client counts the time left for the player's *next step*, so
a line that is full can no longer be left, whatever the delay.

## Tethers and breaking free (ours)

- **Aura `tether`:** ties its unit to its caster. Right after everybody has moved the server measures from middle to middle. Further than
  `snapsAt` the aura ends as broken and the caster sets off `triggerSpell` on the unit, whoever of the two moved and however. If the caster dies it ends without that.
  `snapsAt` must be more than the spell's range, or it would tear at once.
- **Effect `knockBack`** (WoW's 98): a throw without damage. It may stand beside other effects, so one spell can end a stun and throw. Like
  every throw it does nothing to whoever is rooted, stunned or already in the air, also if the damage of the same spell breaks that hold, and it sets off nothing at a wall.
- **Whoever an enemy has moved is left standing for a while** (`movedSpell` in `combat_rules`, aura `firm`; ours, PLANS §72). It begins with the throw, the pull or the change of places, and is shared: no enemy may move
  that unit again until it is over, whatever the spell. Its own paths and leaps, its friends' pulls and a puppet that is led are never held back. Blocked is only the movement: damage, stuns and marks of the same spell stay, also of an ultimate and of a place that pulls.
  Without a throw there is no wall and no opening by being thrown. A pull that goes off again and again (`onceEach`) does not count somebody as pulled who stood firm.
  Everybody sees the ground hold: `SpellTriggered` with `movedSpell`, at whoever stood firm. A spell that would do nothing but move its target is refused before it costs anything (`standsFirm`).
  *WoW:* 3.3.5a has nothing like it. Knock back is effect 98 and 144, Death Grip's pull 124; no group of diminishing returns holds them, there are only creatures and auras that are immune to the effect, and the client simply takes direction and speed (`CGUnit_C::OnKnockBackLocal`).
  Since 5.4.0 (10 September 2013) area knock backs share a category: immune at once after the first, for 10 s (audit-13). Ours also holds for throws and pulls of one target.
- **Property `range`:** yards that a talent adds. Together with `castTime` it makes a slow, long path out of an instant one. The path still
  begins at the launch, from the server, and its owner does not predict it. An interrupt that stops it locks the school, and the use is not spent. A bite (`eats`) spends the use and locks nothing.

## Heat, and a path that hits (ours)

- **A power that starts empty** (`startsEmpty` in `powers`): abilities add to it at their launch with `gains` instead of costing it, and it may fall by itself.
  Aura `stillPower` holds it where it is.
- **`power_steps`:** from so much power on, its unit has the aura of a spell. Only the highest step that is reached counts. A row with `empties` (the machine's caster)
  sets its spell off once and takes all of the power. This is checked before the power falls by itself, or it would never be seen full.
- **Aura `pacifySilence`** (WoW's 60): no ability at all and no auto attack. Moving is still possible.
- **Proc `expired`:** an aura that runs out leaves another on its own unit. Not when it is removed or its unit dies.
- **Property `globalCooldown`** (SPELLMOD_GLOBAL_COOLDOWN): never under the one second that WoW's haste stops at too.
- **`spell_paths`, direction `throughTarget`:** a straight path that ends `travelDistance` behind the target. Whoever stands within `width` of what
  was run in a step is hit, each once, if in sight. From the sixth step on, steering against the path stops it. The client foresees that by the same rule,
  and `Travel.brakes` in the owner's part of a snapshot tells it. The server alone sets off `braked`, or `wall` when a wall ended the path. A throw, a hold or the path's own end sets off neither.

## Buttons that change, alarms and the machine's new tools (ours)

- **`formOf`:** a spell that is another button under some condition. The aura `overrides` (WoW's 332 of later versions) puts its `triggerSpell` on the button of that spell's `formOf`,
  from `needsPower` on. The highest that is reached counts. `game.forms` answers what a button is now; it is asked when a press is tried, and again when it has waited.
  A client may name either. **`whenEmpty`:** the form that the button is while the one found so cannot be paid for, because too few stored uses are left or too little of its power. It costs nothing itself. Together with `insteadOf` it is only for that one form of the button, before the one for all.
  A cooldown, a lock or a stun is not "empty". A form that costs nothing never is, so what is lit up wins. A computer uses it only when none of its other moves can be used. **Cooldowns, stored uses and locks belong to the button**, so all forms share them. `takesUses` is how many stored uses a form needs.
- **The effect `hastenCooldown`:** a hit that lands brings the end of the caster's own running cooldowns closer by so many ms, never below ready: those of the spells with a tag in `affects`. A lock on such a button is a cooldown too. The server tells the owner the new end. This and `hastenPower` help only whoever pressed the button: not somebody who sends the attack back, and not somebody whose attack is sent back.
  Its row stands before that of the damage, because nothing after a blow counts on somebody whom it has killed.
- **`power_steps` with a `class`:** that class has steps of its own instead of those of its power. A step whose aura has a duration is an **alarm**: when it runs out, a proc `expired` may set off what happens to whoever did not spend the power. A negative `energize` takes power.
- **Talents may be active spells.** The button is there while the talent is. A passive one is an aura, as before.
- **`missiles`** from one launch, `missileGapMs` apart, go in turn to everybody whom the spell reaches. A wall at arrival makes one miss. `needsSomebody`: it cannot be used without anybody to reach.
- **`breakShields`** removes every absorbing aura, before the damage that is listed after it. **Shape `ahead`:** within `radius` and in front. **`unslowed`:** no slow counts; a root still holds.
- **Directions `asRunning` and `toWall`:** the way the player steers, or ahead. The second needs a wall within `travelDistance` and ends there; without one the spell cannot be used. `fromAir` also works in a jump.
- **Zones with `place = path`** lie between where their caster set out and where they arrived. `auraBreaks = helpless` ends an aura when its unit is stunned or silenced and disarmed. `locksMs` on a counter: the swallowed ability cannot be used for so long.

## Shapes, sure blows and things that are fed (ours)

- **`shape`** (WoW's aura 36): a unit has only the last one. TrinityCore and AzerothCore also take off every other shape when one goes on (`HandleAuraModShapeshift`). The buttons of a shape are `overrides`, as above. `ownCooldown`: this form does not share the button's.
- **`sure`:** the next spells in `affects` cannot be avoided or countered. (Nothing eats a melee blow anyway.) Shields still count. WoW has an attribute for it on the spell (0x200000). In the emulators such a spell can still miss; ours cannot.
- **`holdMs`:** a cast can go on for so much longer and is stronger for it, up to `heldMost`. A second press lets go.
- **`burns`** takes a power each second and ends when no whole point is left. `feeds`: each ability that draws blood gives some back once, also through its aura or its place, but only while there is a whole point. Meanwhile damage dealt or taken adds nothing to that power. `leavesCost`: the power is needed at the start and not taken, since the aura burns it.
- **`bleedOut`:** all ticks that the caster's bleeding still has, at once, and the bleeding is over. `needsBleeding`: refused without one. `needsWhatItSpends`: refused on a target without the caster's aura that its `spendAura` takes, also at the end of the cast. An aura with an end that makes a button such a spell ends as soon as nobody has anything left that it could take: the enemy has died, or it is spent. **`opensWounds`:** an enemy who bleeds from the unit and leaps or dashes sets off a spell on itself.
- **`stepBehind`** (after Shadowstep 36554): behind the target, if it is in a zone with `steps` of the same button. The player then looks where the target looks.
- **`strikesBack`:** a blow from within the range of its spell sets that off on the attacker. A blow that breaks shields first is not answered when the shield was the condition. An answer that hurts over time is not laid again on whoever has it: its next bite would only come later. **`aimedOnly`** on a counter: it takes only what was aimed at its unit, not what passes on its way to another, and gives nothing. **`healsBack`:** a share of the health that a blow takes heals the caster. **Shape `line`:** every enemy between the caster and the target, and on to `radius`.

## Healing and friends

As WoW does it, unless marked ours. `heal.d` is the only place that gives health back.

- **Whom:** a target shape `ally` or `allies` makes a spell helpful (`Rules.helps`). It takes oneself and friends, never an enemy and never the dead. One spell does not both
  help and harm its target. Without a friend selected a helpful spell goes to oneself (WoW's autoSelfCast). With `othersOnly` it goes to the only other friend, if there
  is just one (ours). The client decides that before it sends the press, so the server sees an ordinary target.
- **How much:** a direct heal can be critical, 1.5 times. It cannot miss, and resilience and armour do nothing. A periodic one is never critical, as in 3.3.5. Never beyond full
  health: `Healed` says what came back and what was too much. On the wire it is a `CombatHit` with the flag `heal`, where overkill holds what was too much.
- **`divided` (ours):** the amount is shared evenly among the wounded within the radius. Who is whole takes no share.
- **`onePatient`:** a new one ends the caster's old one on anybody else, as Beacon of Light 53563.
- **`moveShield` (ours):** what is left of the caster's own shield goes over to the friend as the aura of `triggerSpell`. With none the cast is refused.
- **Strain (ours):** `healed` in `power_gains`, points for a whole life given back. What was too much gives nothing.
- **A unit cannot take off what harms it:** a stun or more damage taken that a spell puts on its own caster needs `cannotCancel`, unless the spell also makes immune, as Ice Block.
  `Rules` refuses such a row.

## What stands, hunts, shares and turns back (ours, PLANS §26)

- **What stands and strikes along** (`echoes`, `echoSpell` in `spell_zones`): when its owner uses a spell with one of these tags, `echoSpell` goes off from its middle at the same target, if that is near enough and in sight from there. **`friendSpell`** goes off on each of the owner's side inside, every `periodMs`. An enemy within `crushRadius` ends either, once `restMs` are over.
- **What hunts** (`huntsMs` on a spell): its missile runs over the ground after the target and bites at 1.5 yards. A wall between them, a dash of the target or the end of its time shakes it off. The marks it cost stay spent.
- **`prepared`** on a heal: times so much on whoever has an aura of the caster with a tag in `affects`, which `usesUp` then takes away. **`perAura`** adds so much for each stack of it instead.
- **`sharesPain`:** a share of the unit's damage that its shields have let through goes to the caster of the aura instead, past their shields but not their immunity, and never kills them. **`sharesFate`:** while the unit has an aura with a tag in `affects`, a share of each direct hit by an enemy with its marks also happens to that enemy. Shared damage is not shared again.
- **`healsFriends`** on damage: a share of it is divided among the wounded of the caster's side, or goes to those with the caster's aura in `affects`, wherever they stand.
- **`turnBack`:** the health of `backMs` ago, at most the amount of the effect more than now. Each unit remembers four seconds, in quarters. Whoever has lived for less has the health they began with. On the caster itself `mostOnSelf` is the most.
- **`sharesHealing`:** a share of what the caster of the aura heals its unit for also heals the caster. Only what was needed counts.
- **`keepsSpare`:** what its unit heals beyond somebody's full health becomes the shield of `triggerSpell` on them, on top of what is left of the last one, up to that row's `max`. When nobody is wounded, `healsFriends` then goes to everybody in reach.

## Coming, leaving and coming back

`presence.d`. All three happen between two steps, and what they emit is told first in the next one.

- **`World.spawn`** works at any time. **`World.leave`** takes a unit out: nobody dies, and its record stays, marked `gone`. `exists` is false from then on.
- **At once:** its cast, press, attack, places and missiles are gone, and so are missiles, casts, presses, attacks and combo points aimed at it, and combat on both sides. A cast
  whose line lies there already goes on, since it no longer asks for its target. As WoW: `Unit::CleanupBeforeRemoveFromMap`, `Spell::update` in the emulators.
- **What it has left on others** runs to its end with the numbers that it had, and gives it nothing any more: no power, no proc, no combat. TrinityCore does so for damage and healing,
  CMaNGOS only for damage, VMaNGOS for neither. Gone at once are tethers, held spells, `onePatient` and auras without an end.
- **A place to go back to** (`returns`) is lost with its owner's death, leaving or coming back, and its cooldown begins then, as when its time runs out.
- **What a path does to its target** ends with the path, also when its unit leaves or is brought back in the middle.
- **Nobody who comes, leaves or is brought back steps over the edge** of a place (`crossSpell`), whichever side of it they are on afterwards.
- **Its place** is given again after 30 s (ours) and once no aura names it, with the next *life* in the id. So an old id never means the newcomer.
- **`World.restore`** is coming back to life: the same person with the same id, full health, the power that they started with and no auras. As in WoW, talents and cooldowns stay, and
  nothing that was aimed at them before hits them now. When it happens is not decided here.
- **A match still ends** when only one side has somebody living, also when the others have left.

## People whom nobody plays

`people.d`. They are units like all others and get the same commands as a player.

- **Walking:** 2.5 yards a second, WoW's (`walkSpeed`). `Stroll` goes from stop to stop in a straight line and rests at each. If the way takes twice as long as it should and 5 s more, the next stop is tried (ours).
- **Talking:** within the body's reach and 4 yards more, from middle to middle, and both alive. WoW's client, `CGPlayer_C::HandleOnRightClick`. TrinityCore adds both bodies to it, and the client wins.
  Whoever is spoken to stands and looks at the speaker for `listenMs` (ours). Somebody who has more than one stop goes on after 30 s all the same, and then cannot be held for 10 s (ours): no player keeps them for ever.
- **What is said** (`talks.d`): of the rows that fit, the one with the lowest `order`. Without an `order` it is said only where another row names it. A row that names `conditions` fits when all of them hold: a mission done so often, a mission taken, matches played, the size of the party, or the opposite of one of these. "Or" is a second row.
- **What one can answer** (`talk_options`): up to four rows, which close, go on with another talk, or take a mission. The words are the client's. The server finds the answers again when one is given, so an old or an invented one does nothing. WoW's client sends the numbers of page and answer in the same way (`GossipInfo.cpp`), and the emulators do not ask the conditions again; ours does.
- **A mark over the head** says that a way through the answers leads to a mission: strong for one that was never done, pale for one that was. It is worked out from the same rows and never written by hand.

- **Unasked** (`remarks.d`): a person says something to whoever comes within so many yards and can be seen, to that player alone and never in a fight. For one player 20 s lie between two remarks, and 5 minutes before the same one comes again (ours). With `stops` they stand still and turn round as if spoken to. A condition can ask for a title worn, plain or in gold.

## Objects (after WoW, PLANS §50)

- **Something one can use** (`objects.d`) is at rest or used. With talks it shows a page as people do, and can offer a mission. With a `spell` that is cast first, and the object is used when the cast ends. After `backMs` it is at rest again; without that it stays used.
- **Reach:** 5.56 yards, WoW's for signs and quest givers, and nothing solid in between. Whoever is dead cannot use anything. A use that is refused is answered like a cast, with WoW's reasons.
- **At the end of its cast** the reach is asked once more (ours; WoW's players cannot move that far while they open), for whoever leaped with `keepsCast`. Too far, and nothing opens.
- **Closed:** what a mission asks for can be used only in the stage that asks. Before that the client says why (`notYet`).
- **The cast** is lent for that one use: nobody has the button. Opening takes 1 s (WoW's 3365). Moving ends it, and so does a blow, where other casts are only delayed (WoW's interrupt flag 0x10).
- **Two at once** may cast. The first to finish has it, and the other is told that somebody was faster. In a mission one use counts for all. A use pressed in the last 0.4 s of another cast waits for its end. During the opening nobody can go over to another object.

## Missions (ours, PLANS §40 and §41)

- A mission is stages in order, each with goals or with one question (`mission_stages`, `mission_goals`). Kinds of goal: `talkTo`, `reach`, `defeat`, `use`, and `protect` for the whole mission. Another mission is rows; another kind of goal is code.
- **`after`:** a mission can need others that must be done first. Whoever comes along with a friend needs none. Every win is kept, and a look is given for the first.
- **Ours, the user, 25 December 2026:** goals that are met in a step count before the fall of the last player in that step. If they are all goals of the last stage the mission is won, also when nobody is alive. If it would go on, it is lost, since nobody is left. Whoever is protected must be alive, and when the time of the mode is up it is lost.
- **Lost** when whoever is protected falls, when all players lie there, or when the time is up. The players are told which. **Home** when one says no, or says nothing until the time is up. Whoever has no connection is not waited for.
- **Whoever is escorted** stands still while an enemy who goes for somebody is within 15 yards, or while no player is within 30. With nobody left who fights, they get back a third of their health every 5 s, as a creature outside a fight does (vmangos, `Creature::RegenerateHealth`), and whoever has fallen stands up beside them.
- **Whom an enemy goes for** (`aim`): the `nearest`; the `ward`, past everybody else; the `others`, who leaves the ward alone while anybody else can be seen; or one after the other in `turns`, 12 s each and to the end of a cast that has begun.
  `Attention` tells every client whom. With two or more on the side a red eye stands over that one's head.
- **A creature is an enemy only where rows bring it.** It never takes an empty seat in the arena.
- With as many players as a row of `mission_sizes` names, every enemy is born with its passive.

## Training posts (after WoW, PLANS §46)

- **A person with `foe`** (`people`) stands on the other side at its one stop. No player there can be hurt, since all of them are on one side. It takes no step of its own, strikes nobody, and uses the first spell of its class every `restMs`, or never.
- **It is whole again** and back in its place 5 s after the last blow (`pvpCombatMs`), which is WoW's time for its dummies. As there, damage over time does not count, and goes with the fight. With several players it waits for the last of them. Casts and shots on their way to it go on (`World.makeWhole`).
- **It never dies.** Its class has a passive with `savesFromDeath`. On a passive that aura is not used up and sets health directly, so nothing that weakens healing counts. As an ability it stays what it was: once, and healing.
- Different from WoW: it loses health, and it can be thrown and pulled.

## Duels (after WoW, PLANS §42 and §59)

- **No rule of fighting knows a duel.** It is an area of its own on the same map, with the mode `duel`: one fight, no rounds, and nobody has won after 5 minutes. Two who are friends in the village are on two sides there.
- **The ring is solid** up to 18 yards, higher than any jump or leap, also from the trees beside it, and lets sight through (`letsSightThrough`). It stands in the village too, so nobody walks in.
- **Whoever looks on is no part of it.** For them both are on their own side: they can be looked at, and no spell reaches them (`Unit.apart`, on the client only).
- **Around a flag** the mode `flag_duel` has `yields`: whoever would fall stays at 1 health, is not alive for the rules any more (`Unit.yielded`) and cannot be raised. It holds for any mode with that column. `savesFromDeath` comes first, as it does for a death. Both in the same step: nobody has won. `GiveUp` does the same as a fatal blow.
- **A border** (`match_borders`) belongs to a mode and lies around `World.middle`. Beyond `leaveYards`, height counted, a time runs in steps; within `returnYards` it stops; at its end one has fled. Whoever is thrown out has the same time as whoever walks (`yielding.d`).

## Held spells, smoke and what lights (ours, except the channel)

- **`channelled`:** the aura on the target is the whole channel (`channel.d`). It ends when the caster moves, casts, launches something on the global cooldown, is stunned or silenced,
  loses sight, or is more than 5 yards beyond the range (ours). What has no global cooldown does not end it. An interrupt ends it and locks its school, as in WoW. Clients derive the
  cast bar from the aura, and it empties. **One held spell for each caster.**
- **`endsWhenTouched`:** the aura ends as soon as an enemy stands within melee reach with nothing between them.
- **`jamLast`:** the spell that the target launched last gets a cooldown of `min` ms. A longer one that already runs stays. Triggered spells do not count.
- **`spendAura`:** takes the caster's own aura with the tag `affects` off the target and launches `triggerSpell`. Without one nothing happens.- **`looking`:** the effect takes only those who have the caster in front of them, by the arc that casts use.
- **`blind`:** the unit's own range is at most `min` yards. Everything that asks `inRange` obeys it, so the client refuses the press too. What goes all around a blind unit ends there as well.
- **Zones:** `start = launched` lays it down at once, at the caster or the target. `hides` stops sight between somebody inside and somebody outside. `enemySpell` goes off on each enemy
  inside every `periodMs`. A zone with `litBy` burns once with `litSpell` on everybody inside, and is gone, when its owner's spell with that tag hits somebody who stands in it.

## Marks, and what a place does to somebody (ours)

- **A mark** is an aura with the effect `mark` and the flag `ownStacks`: each caster stacks their own on the same victim. `marks.d` is the only place that counts and spends them.
- **A mark that slows:** an aura may carry a mark and a `speedDown` together. What ends slows (`removeMechanics` with `snare`) then takes only the slow out of it, and the marks stay with their
  damage. The next mark brings all of the slow back. Any other aura that slows still ends as a whole, as in TrinityCore and AzerothCore. Such a mark names no `mechanic`. It has a tag so that a passive can change its slow.
  What `brands` or a proc with `fromTriggered` sets off may have a tag as long as no proc, no `gathers`, and no place's `echoes` or `litBy` names it. The loader checks these four.
- **`marks = n`** on a spell: it needs one of the caster's marks on its target (`needsMarks`), counts up to n of them like combo points (`perComboPoint`), and uses them up if it hits.
  A miss leaves them. A mark that is added does not put off when the others hurt, unlike our other stacks. With `keepsMarks` it only counts. `gainsPerMark` pays the caster. Such a spell has no wind-up and no flight, so the count at the press is the count that hits.
- **A shield with `triggerSpell`** answers each direct hit that it takes on the attacker. Ticks are not answered, nor the answer of another shield, or two of them would go on for ever.
- **`usesAllPower`** with a cast asks for its least only when the cast begins, because Heat cools meanwhile.
- **`grows`:** each tick of damage is that much stronger than the one before. **`frontOnly`:** the shield takes only what comes from in front of its unit, and no ticks.
- **Help at the moment of a hit** (`wards.d`). `healWhenHit` heals its unit at each direct hit that costs health, and uses a charge. `leech` lies on an enemy and heals
  whoever of the caster's side strikes it by a share of the health lost, also for the blow that kills. Ticks set off neither.
  With `paysOnce` only the oldest of several of its spell on that enemy pays, whoever cast them. Without it each pays. `savesFromDeath` (as Guardian Spirit 47788) is used up by the blow that would kill.
  **`brands`:** whoever strikes gets `triggerSpell` from the caster of the aura, a mark. With `atMaxStacks` only for the blow that has just filled the marks.
- **A shield:** `stores` turns what it takes into stacks on whoever cast the aura that stores, also when a friend wears it. With two such shields on somebody, each caster gets only what their own has taken. **`catchMs`:** put up so shortly before a direct hit, its spell is ready again. A proc with `on = broken` and no tags on the shield's own spell goes off around its bearer when enemies have used it up.
- **`dispel`** (WoW's effect 38) takes auras of enemies away whose spell says `dispel = magic`, the newest first. WoW picks them at random. The label is also what the description shows. How a spell can miss (`defense`) says nothing about it. **`softens`** on a place: its side takes so much less inside, from everybody outside. The strongest counts.
- **`silence`** (WoW's aura 27) keeps back every spell that is `silenceable`, stops one under way and tears a held one. So does `pacifySilence`, for every ability.
- **The shield on a cast bar** (`isShielded`): grey, on every bar of the game, when no interrupt stops the cast: the spell is not `silenceable`, or something on its unit is `uninterrupted`. In that second case an enemy with a silence of their own sees no grey (`showsShield`), for a silence ends the cast all the same. See [the audit](docs/audit/audit-10-interface.md#8-textures-backdrops-sweeps-bars-scrolling-animation-models).
- **Places:** `endSpell` goes off on every enemy inside when time is up, and `pullSpeed` pulls those that it hits to the middle, unless something holds them. `pushSpeed` and `pushYards` throw them away from it instead, and the
  owner of the place with them. Who is held when the time is up stays, although the damage may end the hold. `crossSpell` goes off on an enemy each
  time they are on the other side of the edge than in the step before. `useSpell` goes off on an enemy inside after each ability that they use. `bound` ends the place, and the aura of
  its spell, as soon as its owner is outside. A wall between the middle and the unit protects from `enemySpell`, `litSpell` and `endSpell`.
- **`restSpell` in `spell_zones`** (ours): `endSpell` is then for one of those inside only: the target that its owner had when they laid it, or without one inside whoever is nearest to the middle. All others get `restSpell`. So a setup that breaks out all around still catches one.
- **How a place looks** stands in `zone_looks`. Its edge always has the colour of its side.

## Whoever is lost (PLANS §62)

`game.helpless`. After Polymorph 12826 and Cyclone 33786, with one diminishing group for both kinds, where WoW has two.

- **`lost`:** as helpless as in a stun (no step, no turning, no cast, no blow, no dodge), but no stun: no great blow finds an opening. It ends a way of one's own, a throw and a cast that is under way; in the air one falls straight down. A blow that wakes throws nobody, since they were held when it struck, as with a stun.
- **What ends it** is up to the spell: `auraBreaks = damage` is any damage, also a tick, also what a shield takes whole, also a friend's pain that is shared (TrinityCore and AzerothCore, `Unit::DealDamage`). A stun without damage lies beside it, and each ends by itself.
- **`usableWhileStunned`** is for stuns. While lost only what takes `lost` away works (`Spell::CheckCasterAuras` in both): Break Free, Reboot, Ghost and Decoy, not Cocoon.
- **`shutOut`** (WoW's auras 39 and 118 with -100% in one): nothing that others do reaches its unit, for good or ill: no damage, healing, shield, aura, pull or place on the ground. Only what takes auras away does. What lies on it already runs on and does nothing, and what would be spent on it is not spent.
- **What is shared among friends** passes by whoever is shut out, so nothing of it is lost.
- **Computers** strike nobody who is lost while somebody else is awake, begin nothing that would wake them before their time is over (also with what it sets off, and what their own auras add), take nobody out to whom a shot is flying, take the enemy out whom nobody attacks, stop such a cast, and take it off a friend if they can.

## What waits, and what is forbidden (ours, PLANS §32)

`game.verdicts`. After WoW's Execution Sentence, which gathers first and falls later; the rest is ours.

- **`gathers`:** an aura on an enemy with stacks. Each spell of its caster with a tag in `affects` that lands adds one, up to `maxStacks`, and does not make it last longer. It begins with as many as the spell that set it off had used up. What it sets off when it runs out, or when `spendAura` takes it, counts the stacks as a finisher counts combo points.
- **`noSteps`, `noUse`:** whoever goes further than `min` yards by itself, or uses an ability, loses the aura and gets `triggerSpell` from its caster, with the marks that are there. Being thrown or pulled is not a step.
- **`graceMs`:** so long after it began nothing breaks it, and `spendAura` with `needsWhatItSpends` does not find it.
- **`asks`** of a proc: it happens only while the target is `moving`, `standing` or `winding` something up.
- **`onlyWeakPoint`** with `openFactor`: a stun does not open anybody to it, a weak point does.
- **Computers** obey what they are told after their time to react. They let lines gather until there are ten, and set the marks off themselves shortly before their word runs out.

## Counters, leaps, counts and images (ours, the trial)

- **`counter`** (after Spell Reflection 23920): the next ability that an enemy lands on this unit, not a triggered one, has the outcome `countered` and does nothing. The aura is used up and sets off its `triggerSpell`.
  It also uses up no marks and lights nothing.
  With `sendsBack` the ability strikes its caster with the outcome that was rolled. It then counts as triggered, so it is never thrown twice. A held spell is only stopped.
- **`leapsFrom`**, with `meleeRange`: it may be used from so far, measured as reach is, and carries its caster to the target like Lunge.
  A quick form (`whenEmpty`) that leaps does so from as far as the spell it stands in for, if that is further (`leapOf`). Whoever is held or rooted has only the normal reach. What the blow sets off around its caster is measured from where the leap ends.
- **`counts`** is an aura that does nothing but stack. When it is given its last stack it is used up, and a proc with `on = full` sets off its spell on the unit that was struck.
- **`movingShare`** percent of a cast may be walked. A jump, a dash or a throw still breaks it. A spell whose `castBreaks` lack `move` can always be walked with; a held one then needs its caster to keep facing the target.
- **`keepsCast`** (ours, after WoW's attribute AttributesEx4 0x80, PLANS §73): this spell can be used during its caster's own cast, at once and never through the queue, and the cast goes on with its time unchanged.
  It must have no cast and no global cooldown. If it carries its caster, that path does not break the cast; steps after the landing, jumps, throws and every other path do as always. What the cast asks at its end (range, sight) it asks from the new place.
  - A cast whose line already lies on the ground is broken by it instead, and the spell still begins at once: whoever stands in a line must see where the beam comes from.
  - A line that would begin during the path is laid at the landing, and the cast waits for that. Nobody can know the landing for certain before: a root or something that players built can end the path. So the line always lies for its whole time. The wait is never longer than the path.
- **`lockPercent`** (tuning): after so much of a cast, whoever is in sight then can no longer be saved by a wall. 100 is WoW's rule, 50 is ours. A cast that lays a line before its launch asks at that moment instead.
- **Zones with `start = launched`** may be `count` lines, evenly turned, with their middle under the target; `endSpell` strikes whoever is on a line at the end, once for each line, unless a wall stands between them and its middle. With `returns` the zone is a place
  that the same spell brings its owner back to, from so many yards. The cooldown begins with the return, or when the zone runs out.

## Bites, stores, luck and images (ours)

- **`eats`** (`bite.d`): the next spell of its unit that a silence would stop is used up without going off: cost, use, cooldown and global cooldown are spent, the answer is `eaten`, and the aura's caster gets `triggerSpell`. A cast or a held spell that runs already is eaten in the step in which the aura lands; like every cast that is stopped it gives back its global cooldown, but not its price. A way to move without a wind-up is not eaten, nor anything while its unit is `uninterrupted`. Beyond `snapsAt` it breaks and feeds nobody. **`hungers`:** a spell in `affects` whose bite ends without a meal, however it ends, is away for so many ms more. One that never took hold has no bite to end.
- **`anchors`:** a spell in `affects` that carries its caster to a target goes to a wall instead when it is used without one, by the row's `toWall`, speed and distance. Everything else about the spell stays: its use, what forbids it, the ground under the feet. With a target it is what it always was, and a target out of reach does not turn it into the other path. `wayOf` in `travel.d` answers for admission, launch, server, client and picture.
- **`stores`:** so many percent of what a shield with a tag in `affects` takes from its unit become stacks of `triggerSpell`, each worth that spell's amount. What is too little for a stack waits for the next blow on the same shield. A flat bonus to damage with charges is used up by the spell that it strengthens.
- **`expired`** may set off a harmful spell if the aura itself lies on an enemy: that is how a blow lands twice.
- **Zones:** `touchSpell` goes off on the first enemy who comes inside, and the zone is gone. Such zones may be `count` circles, `away` from the caster, and leave the front free. `luck` percent of its owner's abilities inside come back at once with their cost, and set off `luckSpell`. After three misses the next always does, and never more than three in a row. What works once in a match never comes back, and health that a Vow took is not given back.
- **`keepsPower`:** the named power does not fall for so many ms after something was added to it. **`needsPower`** on an effect: it only happens if the caster has so much at the launch.

## Whoever learns, and creatures (ours, a trial)

- **A kind** (`lesson_kinds`) is a manner of striking, such as blades or fists. `spell_kinds` gives each spell that hurts one kind, or stands there without one. A spell in no row is a mistake that a test finds.
  A spell that does no damage can have a kind too, and then counts as a blow of it when it lands. Only Pin does (the user, 25 December 2026).
- **`lessons`** makes whoever has the aura `spell` learn (`lessons.d`). Nothing in it knows a boss: any unit could carry it. The unit has one ring of teeth, which are the stacks of the aura `learnt` of a kind.
  A blow adds a tooth of its kind after its damage, at most one in `sameMs`. Another kind begins the ring again with one tooth of its own. When the aura runs out, all is forgotten.
- **What gets through:** each tooth takes `eachPercent` off that kind. A great blow, which is a spell whose `openFactor` is above 1, does only `closedPercent` while the unit is not open, whatever its kind.
- **A full ring breaks** by a blow of another kind (aura `gap`) or by a stun (`broken`, the longer one). Both are stuns that the unit gives itself, so everything that holds for a stunned enemy holds here too: great blows count twice, casts stop, and the ring is empty.
  On a ring that is not full a stun does only its damage. Bleeding and poison teach nothing and are not held back; a held spell does teach.
- **`mechanicImmunity`** (WoW's aura 77) keeps off stuns, roots, slows and silences by their mechanic. **`unmoved`** (ours): nobody pulls, throws or changes places with the unit. It is then not thrown either: no wall answers, and no great blow finds an opening by it. The damage of the blow stays, and so does a stun. Its own leaps and paths go on.
- **`reach` in `creatures`** counts in both directions, for blows, ranges and where a leap ends. A circle, a cone or a line around an attacker finds it from so much further away too; places on the ground ask only where its feet are. `innerRadius` in `spell_zones` leaves the middle of a circle free. A `counter` may set off a spell that hurts everybody around its unit.
- **A creature's mind** (`encounter.d`) is rows. A phase begins at a share of its health, never goes back, and may begin with a spell of its own; that waits for the end of an opening. In a phase the first move by `order` that is due and possible is used, one at a time.
  The next waits until its cast is over and what it laid on the ground has struck. Without a clear sight of its enemy it walks until it has one. What begins a phase is pressed again until it has gone off.
  **`encounter_rages`:** after so long it uses an aura on itself that stays, whatever the phase.
  **`allWithin`, `waitsMs` in `encounter_moves`:** a move that is due waits until every enemy who lives is within so many yards. It goes to the farthest meanwhile and uses its other moves. After `waitsMs` it begins anyhow, so keeping away avoids nothing.
  A cast goes on without anybody in sight if it is the opening of a phase or reaches `everywhere`. An opening that kinds of attack can stop (`spell_stops`) waits until the unit holds no counter.
- **`leads` in `spell_zones`** (`beforeLaunch`): the line lies where its target will be at the launch if that goes on round the caster as it runs now. Whoever only runs round is hit, and whoever stops or turns when it appears is not.
- **`mission_forms`** (`missionforms.d`): the forms of a mission's enemy, 1, 2, 3 and so on, each harder than the one before. Whoever opens the area gives the form, as a plain number; without rows there is only the first.
  Every enemy of the mission is born with the passive `spell` of the form, on top of the one for the number of players. `rageMs` replaces the time of `encounter_rages`. `opens` says which form must have been won by somebody in the group; the server asks that.
  `fromForm` and `toForm` in the tables of encounters say in which forms a row counts. 0 is from the first and without an end. The rows of each form are checked by themselves.
- **`encounter_helpers`** (`helpers.d`): somebody comes in a phase, `afterMs` after its clock has begun, `beside` yards to the left. They have a class and rows of their own, what the number of players gives, and not what the form does. A helper who still stands after `limitMs` goes: whom they helped uses `late` on itself as soon as it can, and in the step in which that goes off the helper leaves and the other gets `healPercent` of its health. If the helper falls before that, neither happens. A helper waits with its moves while whoever it helps winds something up, or has places on the ground that are still to strike.
  One who was felled does nothing more. They go when whom they help has fallen. Whoever runs the rules brings them between two steps. A player that the computer plays goes for a helper first.
- **How many teeth:** `teeth` in `lessons`, or as many as the aura of a kind has stacks. Of several rows of `lessons` that a unit carries, the last counts, so a form can change how its unit learns.
- **A full ring that nobody breaks** (`brimMs`, `brim.d`): after so long the unit strikes back with the spell `taught` of the kind it knows, under whoever's blow added the last tooth, or under the nearest enemy if that one is dead. It is no cast, and the ring is empty after. The same kind of attack makes the time no longer.
- **`spell_stops`** (`kindstops.d`): so many different kinds of attack that strike the caster stop this cast. What teaches nothing stops nothing. If a phase begins with that cast, it is over when the cast is stopped, and does not come again.
- **`everywhere` in `spell_effects`:** a circle that finds everybody in it, whatever stands between and whatever its caster sees. Only a circle has it. With `innerRadius` the picture is made from it: the light in the sky goes out, and the ground shows the edge.
- **`turned` in `spell_zones`:** a line lies so many degrees away from the way to its target. Two rows of one spell that end at different times are a blow and its echo. **`innerRadius` of an effect** leaves whoever is nearer to the caster unhurt.
- A creature's mind gives the same commands as a player. No script and no name of a boss in code. CMaNGOS does the same with `UpdateSpellLists`.
- A match ends as every other. A server turns away a ticket that names a creature's class.

## Damage-earned power (ours, step 4d1)

A power_gains row grants a secondary pool with `atStart` points on spawn. Its dealt and taken
columns are points per full bar of hostile health lost. Use the victim's maximum
at impact. Credit each positive loss once, including regular swings and periodic
ticks. What the unit's own shield takes counts by the column `absorbed`. Overkill, misses, allies and displacement earn nothing. A dead
source cannot refill. Clear secondary stock on death. Keep fractional credit
between hits, exactly while its denominator fits in a long. When too many different
maximums meet, drop the fraction of a part (1/180,000 point). Never throw. At cap discard overflow including fractions. Passive regeneration
still touches only the primary. A spell spends its selected pool on launch.
A cannotCancel aura survives its owner's cancel command. Replacement, expiry and
death follow ordinary aura rules.

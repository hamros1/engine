# Audit 2: spells, auras and procs

How WoW 3.3.5a casts a spell and what follows: checks, timing, targets, auras, stacking, procs and modifiers, with the emulators' disagreements.
**Used today:** §2 to §4, §6, §10 (partly), §11, §13 to §15 and §19, for a small set of kinds. **Not built:** channels, chains, cones and ground areas (§3, §5), aura owners (§9), dispel (§12), forms (§16), scripts (§18).
"Ours" lines were checked against the code on 21 December 2026.

## 0. Sources and counts

Roots as in [audit 1](audit-1-combat.md). TC and AC files sit under `src/server/game/`, CM and VM under `src/game/`.
Short names: `Spell.cpp`, `SpellInfo.cpp`, `SpellMgr.cpp`, `SpellEffects.cpp`, `SpellHistory.cpp` are in `Spells/`; `SpellAuras.cpp` and
`SpellAuraEffects.cpp` in `Spells/Auras/`; `Unit.cpp`, `Player.cpp`, `Object.cpp` in `Entities/{Unit,Player,Object}/`.
WC files are under `Magic/MagicClient/` unless a folder is given. "Player rows" means 4,686 spells: class skill lines plus talent ranks.
Counts of data come from the real 3.3.5a `Spell.dbc` (49,839 rows). **[guess]** marks numbers the emulators chose without evidence in the code.

1. The rules *between* spells (stacking, procs, diminishing returns, chain distance, cone angle) are not in WoW's client data. Every emulator fills that gap with C++ or private tables.
2. Effects are few: 10 kinds cover 90% of player effect rows. Auras are the real work: 58 kinds for the same 90%.
3. A cast has two moments, launch and hit.

| | TC | AC | CM | VM (1.12) |
|---|---:|---:|---:|---:|
| Effect table entries | 165 | 165 | 165 | 132 |
| ... with a real handler (distinct functions) | 133 (122) | 139 (122) | 140 (123) | 107 (93) |
| Aura table entries | 317 | 317 | 316 | 192 |
| ... with an apply handler (distinct) | 153 (134) | 156 (137) | 186 (165) | 127 (120) |
| Aura names used anywhere else in code | 266 | 255 | 249 | not counted |
| Spell + aura script classes found | 299 + 408 | 382 + 493 | 753 + 490, 46 both | not counted |
| Lines with a literal spell id in the spell code | 261 | 450 | 2,401 | 812 |
| Icon or visual ids used as rules | 52 | 53 | 103 | 111 |

- Six TC effects that look like stubs are area auras, handled by aura code (TC:SpellAuras.cpp:2650-2680), so TC covers 139.
- "Used anywhere" is an upper estimate: naming a kind is not implementing it. Many auras rightly have no apply handler because a formula reads them.
- TC has only its `Spells` script folder here and VM none, so boss scripts are missing.

## 1. The spell record and its side tables

- One row holds cost, timing, target limits, up to three effects, proc settings and family. Only 153 of 165 effects and 292 of 317 auras occur in the data; players use 72 and 177.
- **Scaling** clamps caster level to the base and max level, subtracts the spell level and multiplies by the per-level value; then adds a die roll of 1..sides and the combo point bonus, and last applies modifiers (TC:SpellInfo.cpp:433-520; negative dice 458-470). Duration with combo points is `min + (max - min) * points / 5` (TC:Object.cpp:2303-2319).
- Both ends load the same row (WC:../../DB/Rec/SpellRec.h). TC adds server-only tables: talent ranks, spell ranks, requirements, learned spells, target positions, stack groups and rules, procs, bonus coefficients, threat, pet auras, enchant procs, linked spells, areas (TC:SpellMgr.cpp:782-2321).
- **Avoid:** over 2,000 lines of C++ that rewrite loaded rows (TC:SpellMgr.cpp:2929-5041; AC has 731 such calls), and derived flags computed in code (2562-2928). We own our rows, so a wrong row is fixed in the row.

How many player rows use a field we do not have, for when a spell needs it:

| Field | Player rows |
|---|---:|
| Global cooldown category | 2,002 |
| Spell, base and max level | 2,822 / 2,288 / 1,041 |
| Defence type (magic, melee, ranged) and prevention type (silence, pacify) | 2,043 and 2,082 |
| Modifier priority, for charged modifiers | 1,262 |
| Facing | 751 |
| Required weapon or armour class | 463 |
| Forms excluded | 332 |
| Mechanic on an effect, not the spell | 226, of which 175 differ from the spell's |
| Reagents, created item, value multiplier for leech and drain | 171, 163, 162 |
| Channel interrupt flags | 118 |
| Caster and target aura states, required or forbidden auras (Execute, Overpower, Forbearance) | about 100 |
| Runes, target creature type, falloff, maximum targets, cost per second | 98, 68, 18, 10, 9 |

Player rows use 182 different attribute bits.

**Ours:** `SpellDef`, `SpellEffectDef` and `SpellProcDef` in `game/defs.d`. A field is added when the first row needs it.

## 2. Cast pipeline and its checks

**Start** (TC:Spell.cpp:3103-3302): set explicit target; refuse if disabled or already casting; compute cost; run the check; compute cast time (after the check, 3211); refuse if moving; drop auras broken by casting; store the current cast; send start; start the global cooldown (3285); run instants at once (3297).
**Finish** (TC:Spell.cpp:3383-3643): target still exists; check again, less strictly (3446); choose targets (3507); pay power and reagents (3549); start cooldowns (3560); launch phase (3562); send go; either wait for the projectile or hit now (3572-3590); cast-phase procs (3623).

**Check order** (TC:Spell.cpp:5160-6176). First failure wins:

| # | Check | Line |
|---|---|---|
| 1 | Caster alive; spell ready (cooldown); global cooldown, first check only | 5163-5203 |
| 2 | Indoors/outdoors; shapeshift form and stealth, first check only | 5214-5251 |
| 3 | Caster aura states, required and forbidden auras; in combat; moving | 5271-5292 |
| 4 | Content conditions from the database | 5312-5329 |
| 5 | Target: valid kind, in front or behind, line of sight, to a ground point too | 5335-5380 |
| 6 | Pet present; battleground, arena and area rules; mounted | 5389-5433 |
| 7 | Focus object; items, reagents, equipped item | 5446-5458 |
| 8 | Range and facing, then power | 5467-5471 |
| 9 | Caster stunned, silenced, pacified, feared or confused | 5478 |
| 10 | Script; something to dispel; per-effect and per-aura rules | 5486-6123 |
| 11 | A stronger exclusive aura is present; combo points last | 6126-6172 |

**Range.** Three rules, read again on 21 December 2026:

- *Reach:* both units' combat reach is added to a ranged spell (TC:Spell.cpp:6602). Melee uses the reach of audit 1 §5.
- *Both running:* **+8/3 yd (2.67)** when caster and target both move forward, strafe or fall, and neither walks. It counts for melee spells and for any spell on a player. Running backward does not count. The client does this itself (WC:Spell_C.cpp:3613-3614, `Spell_C_GetMinMaxRange`, movement flags 0x100D), as do TC (6609-6611), CM (CM:Spells/Spell.cpp:7491-7494) and AC, with 2.66 (AC:Entities/Object/Object.cpp:1763-1773). TC accepts any movement.
- *At the end of a cast:* ranged spells allow 10% more range, up to 3 yd. Instants are not checked twice (TC:Spell.cpp:6520-6624, Spell.h:73; same in AC:Spells/Spell.cpp:7513-7515 and CM). VM allows 5 yd more (VM:Spells/Spell.cpp:6916-6917). Only the server knows this rule.

Players need the target in the front 180 degrees (6546).
**Silence** blocks only spells whose prevention type is silence; spells may be flagged usable while stunned, feared or confused, or allowed because they remove that state (TC:Spell.cpp:6219-6343).
**Cost:** flat plus percent of base mana or health, or of maximum for rage-like powers; then school additions, modifiers, percent auras multiplied one by one (TC:SpellInfo.cpp:3235-3335).
**Client:** its own list in a different order (WC:Spell_C.cpp:8168-8546), so the error shown can differ. It picks the buff rank that fits the target, stands up, dismounts or leaves a form by itself (7627-7726). The server also refuses spells the player does not know and passives (TC:Handlers/SpellHandler.cpp:274-339).
**Avoid:** two spell ids in the stun check (TC:Spell.cpp:6243), and a failed movement check that finishes as a success because an error enum goes into a boolean (TC:Spell.cpp:3239, Spell.h:320).

**Ours:** one function `whyNot` in `game/cast_.d` for client and server. Order: known, alive, stunned; casting, global cooldown, cooldown; movement ability allowed, school lock, combat, stealth; target, range, facing, sight; moving; power, combo points.
**Both running** is in our rules since 21 December 2026: `inRange` in `game/space.d` adds `combat_rules.runningReach` (8/3 yd) to melee abilities when both run or fall. Not to ranged spells, where WoW adds it too, and not to auto attacks.
**One difference from WoW, not written down as a choice:** the range is just as strict at the end of a cast as at the start, so one step past the limit loses the Beam.

## 3. Cast time, pushback, channels, autorepeat, next swing, queue

- **Cast time:** modifiers first, then multiplied by cast speed; ranged shots use ranged speed and some get +500 ms (TC:Object.cpp:2415-2435, SpellInfo.cpp:3170-3185). A chef-hat id sits in that formula (Object.cpp:2433).
- **Pushback:** 500 ms per hit, at most twice, players only, never beyond the full cast time, reducible (TC:Spell.cpp:7226-7263, Spell.h:510-516).
- **Channels:** each hit removes 25% of the full duration, at most twice, and shortens the aura on the target too (7265-7313). Haste shortens a channel only with a flag (TC:Object.cpp:2437-2458).
- **Slots:** four current casts: melee, generic, channel, autorepeat. A generic cast breaks a channel; a channel breaks a generic cast; both break a wand but not Auto Shot (TC:Unit.cpp:2968-3042).
- **Autorepeat** refires when the ranged timer is ready; moving stops a wand and pauses Auto Shot; a 500 ms delay follows (TC:Unit.cpp:2925-2966). Tested by spell id 75 seven times (2930-3018).
- **Next swing** waits in the melee slot and replaces the next main-hand attack (TC:Unit.cpp:2114).
- **Early casts.** Wrath's client could send another request during a longer cast once local cooldowns allowed. The original server's cutoff and replacement policy are unresolved. TC and CM reject conflicting counted casts on the paths checked. AC can queue by spell category with a 400 ms default.
  See [the build 12340 evidence and emulator comparison](spell-queue-335a.md). VM's shared interval for effects models 1.12 batching, a separate question (VM:Spells/Spell.cpp:829–864).
- **Data:** channel flags on 118 player rows, 104 channelled, 42 next-swing and 2 autorepeat player rows.

**Ours:** one cast and one queued request (400 ms, ours), pushback as WoW's. No channel, next swing or autorepeat; no agreed ability needs one.

## 4. Cooldowns

- **Global:** needs a start category. Modifiers apply, then haste, clamped to 1.0-1.5 s, only for category 133 with a 1.5 s base that is neither melee nor ranged (TC:Spell.cpp:8248-8317). Cancelling the cast cancels it (8304). Player rows: 1,642 at 1.5 s, 284 at 1.0 s, 5 at 0.5 s, 2,755 with none. Other categories, such as 330 and 1152, exist.
- **Spell and category:** separate timers, both changed by the cooldown modifier (TC:SpellHistory.cpp:269-350). **On event:** some start when an aura ends (284-289); 20 player rows. **Potions** wait for the end of combat (170-181).
- **School lockout** blocks only silence-type spells of those schools (189-199, 506-556). An interrupt works only on a cast with the interrupt flag and silence prevention type (TC:SpellEffects.cpp:3329-3368).
- The client predicts the global cooldown with the same formula (WC:Spell_C.cpp:6048-6087) and clears it on failure (6251).
- **Avoid:** a "one month" value that means infinite (TC:SpellHistory.cpp:286), and pointers from one map into another (387-388).

**Ours:** per spell and per school, plus stored uses. No categories and no cooldown on event.

## 5. Targeting

WoW's target numbers (97 in use, 44 by players) reduce to four choices (TC:SpellInfo.h:42-86): **from where** (caster, target, last, source point, destination point), **how** (direct, nearby, cone, area, chain, along a path), **what** (unit, object, item, corpse, point) and **which** (enemy, ally, party, raid, same class in raid, listed entry).

- **Order:** explicit target first, then per effect target A then B; effects with equal settings share one list (TC:Spell.cpp:769-929, 789-827).
- **Area:** candidates filtered, line of sight from the centre, then cut **at random** to the maximum count (1287-1370). Player area damage is capped at the total of 10 full targets (Spell.h:75, Spell.cpp:7802-7809).
- **Cone:** fixed 90 degrees in TC (1246) **[guess]**; radius falls back to spell range as a workaround (1249).
- **Chain:** jump 5 yd melee, 7.5 ranged, 10 magic, 12.5 chain heal; heals choose the largest health deficit, others the nearest (1947-2041). Distances are inferred from damage class (1951-1970). Each jump multiplies the amount (7813-7819).
- The client validates the picked target, shows the ground cursor and casts on self automatically (WC:Spell_C.cpp:8147, 8466-8511). The server finds all others.
- CM uses a flat table of names with type, filter, shape and line-of-sight mode (CM:Spells/SpellTargets.cpp:33-), a better form than a big switch.

**Ours:** `TargetRule` has caster, target, and a circle around the caster that takes every enemy in sight. **No ally shape:** `Shape.target` demands an enemy. Step 4e needs one.

## 6. Launch, travel and hit

1. **While choosing targets:** hit or miss is rolled (TC:Spell.cpp:2208) and travel time fixed as distance (at least 5 yd) / speed (2212-2226). A reflected spell returns after 1.5 times the delay, once (2231-2248).
2. **At launch:** direct damage is computed, with area cap and chain falloff, and critical rolled (7766-7823).
3. **At hit:** evade and immunity again for projectiles, diminishing returns and aura duration (2793-2920); amounts of all effects are added to one hit; armour and absorbs apply (2628); damage lands **before** the new aura's effects start, so a spell does not break its own control (2719-2732); then on-hit triggers (2735). Effects are the outer loop, targets the inner (3646-3658).
4. Combo points are cleared and added at the end; a miss or dodge does not spend them (2688, 3829-3849).
5. Vanish-like effects cancel harmful spells already in flight (2490).

- **Hit chance** and its order: audit 1 §6 and §7 (TC:Object.cpp:2470-2562, 2572-2619; TC:Unit.cpp:2421-2560).
- The client flies the missile from the go message and keeps an in-transit list (WC:Spell_C.cpp:4600-4653, 8940-9024). Impact is visual; damage arrives from the server. 229 player rows have a speed.
- **Flaw:** distance is measured once, so a moving target is hit when it was "due", called a hack in the comment (TC:Spell.cpp:2215).

**Ours:** `game/launch.d`, the same order: hit, critical and amount at launch, immunity and absorb on arrival, damage before auras. Distance is measured once too.

**Abilities start the auto attack.** In WoW the client does it: at the press for spells with AttributesEx 0x200 (Sinister Strike, Eviscerate, Rupture, Kidney
Shot, Kick), and when the server confirms for AttributesExB 0x100000 (Cheap Shot). Ours is one rule in `game/launch.d`, the flag `startsAttack`, at the launch for
all. So a press that is refused starts no attack, where in WoW it does.

## 7. Spell effects

- One handler per effect kind, called for each phase (launch, launch per target, hit, hit per target); each returns early in the wrong phase (e.g. TC:SpellEffects.cpp:323, 708, 2996).
- Most used in player rows: apply aura 5,125; school damage 546; dummy 211; heal 163; summon 114; trigger spell 93; add combo points 91; weapon percent 90; normalised weapon 88; weapon flat 87.
- **Weapon effects combine:** a spell's several weapon rows are computed once, at the last of them (TC:SpellEffects.cpp:3008-3022).
- **Avoid:** Shield Slam, Victory Rush, Shockwave and Incinerate by family bit, icon and id inside the general damage handler (346-383); the same for seven classes in weapon damage (3030-3186); four ids in trigger spell (722-769).

**Ours:** the `EffectKind` list in `game/defs.d`, handled in `game/effects.d`. No heal, dispel or summon.

## 8. Aura kinds

Four sorts: **stat** (read by a formula), **state** (stun, root, silence), **periodic**, and **rule changer** (modifiers, procs, immunity).
Top player kinds: percent modifier 830, flat modifier 724, proc trigger 468, dummy 452, periodic damage 261, percent stat 123, damage done 121, damage taken 100, slow 90, periodic heal 84, weapon crit 74, healing percent 70, resistance 70, control duration 67.
Most are "the sum of a kind with a filter", so one general query serves them. **Avoid** dummy auras searched by family and icon inside unrelated code, e.g. Rend and Tear in weapon damage (TC:SpellEffects.cpp:3122-3126).

**Ours:** the `AuraKind` list in `game/defs.d`. No silence, fear or healing kinds.

## 9. Application, ownership, area auras, ranks

- An aura has one **owner** (a unit or a ground object) and an **application** on each unit it affects (TC:SpellAuras.cpp:300-423, 2607-2753). The owner holds caster, duration, charges and amounts.
- Party, raid, friend, enemy, pet and owner area auras refresh their list every 500 ms (625-759, SpellAuras.h:52). New targets are checked for immunity and stacking.
- A recast by the same caster refreshes: new amounts, +1 stack, full duration and charges (TC:Unit.cpp:3236-3296, SpellAuras.cpp:1023-1058). Time left is **not** carried over.
- Some auras may exist on only one target per caster (TC:Unit.cpp:3298-3333). Buff ranks drop to fit a low-level target (TC:Spell.cpp:3118-3140).
- The client gets slot, id, level, stacks and duration. **Avoid** 540 lines of per-spell side effects when an aura is added or removed (TC:SpellAuras.cpp:1260-1800).

**Ours:** a plain list of auras on each unit (`Unit.auras`), each with caster, end, stacks and a reason when it goes. **GAMEPLAY §3 already describes owner and application; the code does not have them.**
Nothing needs them before an aura covers a group or stays on the ground.

## 10. Stacking and exclusivity

- TC decides pairwise (TC:SpellAuras.cpp:1826-1966): the same aura, passive ranks, "specific" classes such as one curse per caster, stack group rules, then the default: different casters' periodics stack, ranks of one spell do not, everything else stacks.
- Group rules: exclusive, exclusive per caster, exclusive per effect, highest wins (TC:SpellMgr.cpp:403-482). "Highest" compares amount, then number of effects (TC:Unit.cpp:13750-13797). A cast of a weaker exclusive aura is refused before paying (TC:Spell.cpp:6126).
- Nothing of this is in the client's tables. Specific classes are hardcoded by family and icon (TC:SpellInfo.cpp:1408-1458). CM decides mostly from a switch per aura kind, with comments that call it a hack and two buffs by id (CM:Spells/SpellStacking.cpp:122-367). **The two emulators disagree in method**, and neither has proof.

**Ours:** the same spell of the same caster replaces itself; a spell with more than one stack is shared by all casters; the strongest slow and speed-up count; everything else stacks. There is no `stack_groups` table.
So damage taken and damage done from two sources multiply. That matters as soon as two players of one spec fight on one side.

## 11. Periodic effects

- Ticks = duration / period, rounded down, plus one if flagged to tick at once (TC:SpellAuraEffects.cpp:538-549). **No partial tick exists in 3.3.5.** Late ticks are caught up in a loop (813-839).
- Caster bonuses are **snapshotted** on apply or refresh (504-520); critical chance too (843). The target's side (taken bonuses, armour, absorb) and the critical roll are done each tick (5095-5121). Ground areas compute and roll per tick (5051-5068).
- Haste shortens the period only with a flag or a special aura, and the duration as well, so the tick count stays the same (563-635).
- Ignite-style auras add the unpaid remainder of the old one (522-531). The first stack resets the tick timer; extra stacks keep it (TC:Spell.cpp:2936).
- Control breaks on damage at 10% of maximum health, in code (TC:SpellAuraEffects.cpp:468-495) **[guess]**.

**Ours:** snapshot on apply, whole ticks, target's side at each tick, no critical ticks, tick timer reset at every refresh. The 10% is `breakDamageShare` on Frost Nova.

## 12. Dispel, steal, immunity, mechanics

- **Dispel:** the amount is the number of tries; each picks a random removable aura, rolls its resistance, and removes one stack or charge (TC:SpellEffects.cpp:2269-2360). The comment says the level part of the chance is missing (TC:SpellAuras.cpp:1172-1190) **[guess]**. **Steal** takes stealable magic buffs (4895-4999).
- **Immunity** is tested in order: spell, "ignores immunity" flag, dispel type, mechanic, every effect, school. A multi-school spell is blocked only if **all** its schools are (TC:Unit.cpp:7631-7809). Tested at target choice, at hit and on area refresh. Corrections are code (TC:SpellMgr.cpp:5074-).
- **Mechanic** belongs to the spell or to one effect.

**Ours:** school immunity only, and an effect that removes auras by mechanic. **No immunity to a mechanic or to interrupts**, which the agreed talent "Harden stops interrupts" needs.

## 13. Diminishing returns

- Per target and group: 100%, 50%, 25%, immune. It resets 15 s after the last aura of the group **ended** (TC:Unit.cpp:8774-8855). Stuns and taunts count on everyone, most others only on players (TC:SpellInfo.cpp:2442-2459). Triggered stuns and roots form their own groups (2431-2435).
- Against players control is limited to 10 s, with exceptions of 6, 12, 40 and 120 (2472-2546). The limit applies before the share.
- Taunt goes 65, 42, 27, 0%, only on flagged creatures (TC:Unit.cpp:8821-8836).
- The group is computed from family bits, icon and visual ids in 300 lines (TC:SpellInfo.cpp:2250-2560); nothing is in the client.

**Ours:** `diminishing_groups` with stun, opening stun, root and silence (TC: DIMINISHING_SILENCE). Bind is a root and Pin a stun, so they do not shorten each other on one target.

## 14. Procs

- A combat event carries who, what kind, school, spell family, spell type (damage, heal, other), phase (cast, hit, finish) and result (critical, dodge, absorb ...). TC distinguishes 14 hit results and 3 phases (TC:Spells/SpellMgr.h:210-233). Its `spell_proc` table filters on all, plus procs per minute, chance, cooldown, charges and disabled effects (TC:SpellMgr.cpp:501-565, 1487-1490).
- **Order:** not by itself; not from a triggered spell unless flagged; charges; cooldown; filter; conditions; script; equipment; **then** the roll (TC:SpellAuras.cpp:2003-2123; triggered 2018). Charge and cooldown are taken **before** the result runs (1983-2001). All auras of the actor roll first, then run, then the target's (TC:Unit.cpp:10166-10230).
- Procs per minute become a chance from weapon speed: `speed in s * ppm / 60` (8110-8122).
- **Breaking control on damage is also a proc** (TC:SpellAuraEffects.cpp:937-958).
- The client row has events, chance and charges only. 785 player rows use events, 117 charges.
- **Avoid:** defaults from an aura list in code (TC:SpellMgr.cpp:1631-1840), an order that follows the aura map by accident, reactive states per class (TC:Unit.cpp:10085-10131), and CM's 2,000 lines of one switch for dummy procs (CM:Spells/UnitAuraProcHandler.cpp:1000-2997).

**Ours:** `spell_procs`: events of the auras' own bearer (spell, main hand, off hand, periodic), tags, chance, per minute, required aura on the target. Order is that of the aura list.
No filter on the result, no internal cooldown, and nothing on *being* hit, which "Harden broken makes the next Impale ready" needs.

## 15. Modifiers and families

- A modifier names an operation and a family mask. Real data uses 29 operations. Top: damage 361, cost 304, cooldown 249, all effects 191, periodic damage 182, crit 170, cast time 156, duration 133, effect 1 109, effect 2 108.
- **Formula.** The client: all flats are added, then all percents as one sum, floored at 0 (WC:Spell_C.cpp:1177-1225). CM is the same (CM:Entities/Player.h:3091-3145), TC too with special cases (TC:Player.cpp:20809-20872), VM too (VM:Objects/Player.cpp:22518-22567). **AC disagrees:** it multiplies percents for damage and periodic damage, and adds the flat part after the percent except for cast time, duration and cost (AC:Entities/Player/Player.cpp:10176-10255).
- **Match.** The client wants equal families and a shared bit (WC:Spell_C.cpp:3392-3406). TC also lets family 0 match all, and an empty mask match the whole family (TC:SpellInfo.cpp:1323-1335). There are 15 families, with up to 85 bits used in one.
- With several charged modifiers TC uses only the one with the highest priority. A 100% cut never makes a cast of 10 s or more instant (TC:Player.cpp:20827; CM:Entities/Player.h:3111). TC has special cases by spell (20830-20838).
- The client keeps its own table for tooltips, costs and the predicted cooldown; the server sends changes per family bit (TC:Player.cpp:20882-20905).

**Ours:** `game/modifiers.d`, the client's formula with named tags instead of masks. No rule for casts of 10 s.

## 16. Talents, glyphs, forms

- **Talent:** a rank is a spell; a new rank removes the other (TC:Player.cpp:2895-2952); passives are cast on self.
- **Glyph:** six slots, unlocked by slot number at level 15, 15, 50, 30, 70, 80, each with a kind; a new glyph removes the old spell and casts the new (TC:SpellEffects.cpp:3761-3819).
- **Form:** an aura that removes other forms, changes the power bar and model, adds helper passives, casts all known passives that need this form, and gives temporary spells from the form row (TC:SpellAuraEffects.cpp:1639-1903, 1161-1200). Helper spells, power type and kept rage are in switches (1090-1159, 1650-1694, 1812-1857). The client leaves a form by itself when the spell needs that (WC:Spell_C.cpp:7685-7712).
- **Data:** `Talent`, `GlyphProperties`, `SpellShapeshiftForm`.

**Ours:** a talent is a passive spell in `class_spells`, the same for every unit of a class. No choice by the player yet.

## 17. Item and enchant spells

- **On hit:** after a hit that dealt damage or was absorbed, each weapon spell and each combat enchant rolls its chance, or procs per minute by weapon speed (TC:Player.cpp:7661-7824). A second proc system beside auras, with Shiv by id (7799-7801).
- **On equip:** passive cast with the item as source, removed by item (13489-13524). An enchant may instead add stats, damage or resistance (13475-13600).
- **Data:** `SpellItemEnchantment`; the enchant proc table is private (TC:SpellMgr.cpp:2045-).

**Ours:** no items. Poisons are procs of passive auras.

## 18. Corrections and scripts

- TC runs hooks around cast, launch, hit, aura apply, periodic, absorb and proc. Use in its spell scripts: effect proc 204, effect hit target 165, **compute amount 102**, check proc 98, after remove 52, after apply 46, periodic 39, effect hit 34, check cast 32, **choose area targets 31**, absorb 14. So scripts mostly say when and what a proc does, an amount that depends on something, a custom hit, or which targets.
- By file: item 121, generic 126, druid 53, shaman 51, dk 62, paladin 48, pet 44, hunter 37, warlock 35, priest 34, mage 33, rogue 30, warrior 29.
- "Database, corrections, script, hardcoded switch" gives four places for one spell; TC itself marks switches "move to spell scripts" (TC:SpellEffects.cpp:716).

**Ours:** no script and no corrections layer. GAMEPLAY §5 lists the hooks if one is ever needed.

## 19. Client prediction and visuals

- On a key press the client starts the cast animation and the global cooldown **before** the server answers (WC:Spell_C.cpp:7855-7865). The server's start message gives the real cast time and the bar (919-972). A failure reverts them by cast number (6251, 4574).
- **Visual** row: kits for precast, cast, impact, state, channel and persistent area, plus missile model, path, attachment and sound (WC:../../DB/Rec/SpellVisualRec.h). A **kit** row: animation, effects per body part, sound, camera shake, colour processing (WC:../../DB/Rec/SpellVisualKitRec.h). Missiles have motion scripts, ground following and bounce (WC:../../Object/ObjectClient/Missile_C.cpp:344-455, 759, 1490).
- **Avoid** visual and icon ids as rules: 52 places in TC, 111 in VM.

**Ours:** shows the bar and an instant's swing at the press too, on purpose. See [audit 14](audit-14-prediction.md) and [audit 11](audit-11-feel.md).

## 20. Older lineage check

AN is the same design in three files (Spell.cpp 3,834 lines, SpellEffects.cpp 4,067, SpellAuras.cpp 6,431) with about 350 lines of literal ids. Only measured.

## 24. Not checked

- On-use item casts, reagents consumption details, trade-window casts, vehicle spells, totems and summons.
- Retail behaviour: no client or server was run. Where only emulators agree, they may share an ancestor and an error.
- CM and VM cast pipelines and AC's aura code were sampled, not read in full. VM scripts and boss scripts are not in the checkouts.
- The number of aura kinds that truly work per emulator; section 0 gives bounds, not proof.
- The duration and coefficient formulas were read in TC only. The range bonus was not tried in a running client.

## Facing of a spell that carries its caster away

Read for the caster's Lunge, from Spell.dbc of build 12340.

- **Disengage 781:** effect 138 (leap back), target A 1, so only the caster itself. `FacingCasterFlags` 0 and `Targets` 0: it asks neither for a target nor for facing. Range row 13, anywhere. It goes 20 yards a second (misc 200 / 10) along and 7.5 up, opposite to where the caster **looks**, wherever the enemy is. Its text says that it can only be used in combat; we did not look for the bit.
- **The servers agree:** TrinityCore (`EffectLeapBack`, SpellEffects.cpp 4338) and AzerothCore (5295) jump backwards from the caster's own facing. All three that we read ask for facing only if `FacingCasterFlags & 1` (TrinityCore Spell.cpp 6547, AzerothCore 7542, CMaNGOS 7540).
- **Feral Charge 16979**, the model for the way to somebody, has the flag 1 and must be faced.
- **Ours:** the caster's Lunge needs no facing either, but keeps its target, and goes away from the target and not from where one looks.

## Healing whoever hits a marked enemy

Read for Infest, from Spell.dbc of build 12340 and the servers. WoW has two that are near:

| | Judgement of Light 20185 (heal 20267) | Vampiric Embrace 15286 (heal 15290) |
|---|---|---|
| Lies on | the enemy | the priest |
| Heals | whoever attacks that enemy, by 2% of their own health | the priest by 15% of the damage, the party by a fifth of that |
| Hits or ticks | hits (proc flags 0x222A8) | both (0x50000) |
| Absorbed damage | not asked, the heal is no share of it | pays nothing: `GetDamage` is what the shields have left |
| Beyond death | not asked | counts, for `GetDamage` is not cut to the health that is left |
| Pet | is an attacker itself, and is healed itself | has no part in it |
| Two casters | one lies there, the newer. It has neither a tick nor AttributesExC 0x80 (stacks for different casters), so `Aura::CanStackWith` (TrinityCore SpellAuras.cpp 1826) lets the second take the place of the first. `spell_group` is not needed for it | each has their own |

- Both are ordinary heals, so what makes healing less counts. Neither can be critical. WoW has no rule that a second heal in a row counts for less.
- **Ours, Infest:** 40% of the health lost, to whoever of the caster's side makes a direct hit, the caster too. No tick pays, no absorbed damage, and nothing beyond death: as Tithe, which had this kind of aura (`leech`) already. Never critical. Dampening counts.
- **Two Infests:** both must stay, since both hurt. So the second cannot take the place of the first, as in WoW, and `paysOnce` says that only one pays. Two Tithes pay both, unchanged.

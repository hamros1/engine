# Audit 1: combat and units

Scope: WoW 3.3.5a. The four emulators and the client decompilation were read, nothing was built or run. Behaviour is described in our own words. Do not copy code from any of these sources.

**Citation roots**

| Prefix | Root, and short file names used below |
|---|---|
| TC: | `emus/trinity/src/server/game/`. `Unit`=Entities/Unit/Unit.cpp, `Unit.h`=Entities/Unit/Unit.h, `Stat`=Entities/Unit/StatSystem.cpp, `Player`=Entities/Player/Player.cpp, `Object`=Entities/Object/Object.cpp, `Pet`=Entities/Pet/Pet.cpp, `Combat`=Combat/CombatManager.cpp, `Threat`=Combat/ThreatManager.cpp, `Spell`=Spells/Spell.cpp, `World`=World/World.cpp |
| AC: | `emus/azeroth/src/server/game/`, same short names (3.3.5) |
| CM: | `emus/cmangos/src/game/`. `Unit`=Entities/Unit.cpp, `Player`=Entities/Player.cpp (this copy has Wrath rules) |
| VM: | `emus/vmangos/src/game/`. `Caster`=Objects/SpellCaster.cpp, `Player`=Objects/Player.cpp (1.12 rules: comparison only) |
| AN: | `antrix-src/src/game/` (old; comparison only) |
| WC: | client `WoW/Source/`. `Unit_C`=Object/ObjectClient/Unit_C.cpp |
| DM: / GM: | `~/dmangos/docs/` / `~/engine/GAMEPLAY.md` |

**Trust.** Server formulas are emulator reconstructions, not Blizzard source. Agreement between TC, AC and CM is weak evidence, because they share ancestry. Where they disagree it is stated.

**Top findings**

1. GAMEPLAY.md describes spells well and has almost no combat model. Auto attack, armour, ratings, damage order, combat state, death, pets and hostility are absent or one line.
2. The one-step linear stat conversion (GM:252) cannot express WoW's stats. Use ordered layers and curves.
3. The worst emulator flaw is calculation that changes state: absorbing consumes shields and deals split damage while still "calculating". Make it *resolve* (pure) and then *apply*.
4. Copy TC's two-way combat references. It is the best design found in this area.
5. Every large hardcoded list (pet scaling, attack power by class, avoidance caps, shield order) is a small table.

## 1. Unit and object model, update fields

1. **How it works.** Object, WorldObject, Unit, then Player or Creature; pets are Creature > TempSummon > Minion > Guardian > Pet, and Totem is a Minion (TC:Entities/Object/Object.h:338, Unit.h:782, Entities/Creature/TemporarySummon.h:68-94, Entities/Pet/Pet.h:39, Entities/Totem/Totem.h:38). State that clients see is an array of 32-bit words: 6 for object, 142 more for unit, 1,178 more for player (TC:Entities/Object/Updates/UpdateFields.h:30,175,392). A bit mask marks changed words. Creation sends non-zero words, updates send changed words (TC:Unit:13547-13709).
   Each field has an audience: public, private, owner, special info, party member (TC:Entities/Object/Updates/UpdateFieldFlags.h). Health, power, level, faction and target are public. Stats and attack power go to self and owner. Resistances and weapon damage also go to whoever has "special info" (UpdateFields.h:92-172).
2. **Client / server.** The client has the same layout and audience flags (WC:ObjectMgrClient/Mirror.cpp:64-158, WC:Object/Unit.h:52-110). The server writes; the client reads, animates and predicts power only.
3. **Data.** None. Layout is hardcoded on both sides. Creature flags and reach come from templates.
4. **Flaws to avoid.** The replicated array *is* the game state, so rules read floats back out of packet words. Per-viewer exceptions (tapped, lootable, faction, display) are a chain of index checks in the serialiser (TC:Unit:13583-13698). Unit.cpp is 13,946 lines and Player.cpp 26,502. A packed "bytes" field mixes unrelated meanings.
5. **Port.** `game`: `Unit` as a struct of plain parts (`Identity`, `Vitals`, `Stats`, `AuraList`, `Casting`, `Swing`, `CombatRefs`, `Control`). No inheritance: behaviour depends on which parts are present. `server` compares a replicated view per area step and builds one message per **audience** (self, controller, group, everyone). `protocol` owns the view types. GM: **missing**. Section 3 lists contents but not identity rules, audience or change tracking.
6. **Depends on.** Nothing; everything depends on it.
7. **Size** L. 8. **Priority: slice.** Audience rules are cheap now and a cheating risk later.

## 2. Primary and derived stats, modifier groups

1. **How it works.** A value is `((base + baseFlat) × basePct + totalFlat) × totalPct` (TC:Unit:9206-9230; groups Unit.h:137-155). Item armour sits inside `basePct`; buffs go in `totalFlat`. Conversions (3.3.5):
   - Stamina: first 20 points give 1 health each, the rest 10. Intellect: first 20 give 1 mana, the rest 15 (TC:Stat:289-306).
   - Agility gives 2 armour, outside `basePct` (Stat:263-287).
   - Attack power has a per-class formula, such as 3×level + 2×str − 20 for warriors (Stat:340-449).
   - Weapon damage adds attackPower / 14 × weapon speed (Stat:529-604). Off hand deals half (Unit:9172-9175). Normalised abilities use fixed speeds: 1.7 dagger, 2.4 one-hand, 2.8 ranged, 3.3 two-hand (Unit:10782-10820).
   - Critical chance from agility or intellect: class base + stat × a table ratio per level (TC:Player:5115-5130, 5185-5200).
   - Dodge, parry and extra miss from gear diminish: `cap·x / (x + cap·k)`, plus an undiminished part (Stat:688-724). Parry caps are 47.0 or 145.6, dodge caps 88.1 to 150.4 (Stat:752-807).
   - Chains exist: armour to attack power, attack power to spell power, stat to rating (Stat:474-482, 513; Player:5316-5319).
2. **Client / server.** The server sends finished totals plus positive and negative buff parts (WC:Object/Unit.h:93-109). The client's character sheet repeats some conversions for tooltips (WC:Ui/ScriptEvents_Scripts.cpp:3213, 3327, 3408).
3. **Data.** `gtChanceToMeleeCrit(Base)`, `gtChanceToSpellCrit(Base)`, class level stats in the database. Hardcoded but should be data: attack power formulas, the 20-point thresholds, dodge arrays, all caps and k values, normalised speeds. Miss cap: TC uses 16 for every class with "?" comments (Stat:726-739), CM gives 16 to tanks only and 0 to others (CM:Unit:4392-4406). **That number is a guess.**
4. **Flaws.** Flat modifiers are added and subtracted and percentages multiplied in and out of running totals (TC:Unit:8963-9009). That drifts, and one missed removal is permanent. The order of dependent updates is written by hand (Stat:99-176). Creatures skip primary stats and use another path (Stat:1072-1215).
5. **Port.** `game/stats`: `StatId`, `Modifier{stat, group, amount, source}`, `StatSheet recompute(inputs)`. Compute in fixed layers: primary, ratings, power stats, derived, caps. A conversion row may only read an **earlier** layer, and `cook` checks that. Tables: `stat_conversions` gains `threshold`, `group` and a curve reference; add `stat_curves` (diminishing), `level_curves` (value by level and class), `weapon_classes` (normalised speed). Mark sheets dirty and recompute once per step. GM: **contradicts** (lines 134, 252; see list).
6. **Depends on.** 1, auras, items.
7. **Size** L. 8. **Priority: slice** for layers and recompute, core for diminishing and items.

## 3. Combat ratings

1. **How it works.** 25 ratings (TC:Unit.h:334-363). Percentage = rating × class scalar / level table value (TC:Player:5202-5221). Expertise truncates to whole points, each removing 0.25% dodge and parry (Player:5223-5235; CM:Unit:4573-4591). Defence rating gives skill points, each worth 0.04% of miss, dodge, parry, block and critical taken (TC:Unit:2595-2797).
   Resilience lowers critical chance taken by its percentage, critical damage by 2.2 times that (cap 33%), and all player damage by 2.0 times (Unit.h:1067-1079). It applies only to players and what they own (TC:Entities/Player/Player.h:1674, Unit:12000-12003; AC:Player:422, Unit:7631).
2. **Client / server.** The client receives raw ratings and converts with its own copy of the tables (WC:Ui/ScriptEvents_Scripts.cpp:3193-3207).
3. **Data.** `gtCombatRatings`, `gtOCTClassCombatRatingScalar`. The mapping from rating to effect is a switch in code (Player:5311-5396).
4. **Flaws.** Haste removes the old percentage and applies the new one, with float error (Player:5279-5309). Three nearly identical ratings (melee, ranged, spell) for hit, critical and haste.
5. **Port.** Ratings are ordinary stats whose conversion row has a level curve. No separate system, no 25 enum members until items use them. `ui` asks `game` for "what does this rating give me" instead of repeating the formula. GM: **missing**, though "similar" at line 179 hints at it.
6. **Depends on.** 2. 7. **Size** S. 8. **Priority: core**, with items. Decide first whether the game wants ratings at all: they exist so gear loses value per level.

## 4. Powers and regeneration

1. **How it works.** Seven powers; rage and runic power are stored ×10 (TC:Unit:9464-9489).

   | Power | Maximum | In combat | Out of combat | Gained by |
   |---|---|---|---|---|
   | Mana | Stats | Spirit regen stops for 5 s after spending mana, except an aura share | √int × spirit × table, plus flat | Regen |
   | Rage | 100 | Holds | −1.25/s | Hits dealt and taken |
   | Energy | 100 | +10/s | +10/s | Regen |
   | Focus (pet) | 100 | +5/s in the client table | same | Regen |
   | Runic power | 100 | Holds | −1.25/s | Spending runes |
   | Runes | 6 | 10 s each | same | Time |
   | Happiness (pet) | 1,050,000 | Falls 1.5× faster (**emulator guess**) | −670 each 7.5 s | Feeding |

   Sources: TC:Stat:924-985, Unit:10822-10825, Player.h:284, Pet:713-732; WC:Object/Unit.cpp:194-215. Below level 15 mana regen gets a bonus (Stat:978).
   Rage from a hit dealt is (damage/c × 7.5 + weapon speed × factor)/2 and from a hit taken damage/c × 2.5, with c a quadratic in level (TC:Unit:13021-13043, 803-818). Absorbed damage counts (Unit:726, 933). AC also caps the dealt part at twice the damage term (AC:Unit:15979).
   Health regenerates every 2 s out of combat, ×1.5 sitting (TC:Player:1922-1933, 2056).
   Runes: three types, two of each (DM:wotlk-survey/2-spells-combat.md section 9). Up to 2.5 s of waiting is credited to the next recharge (Player:24333-24399).
2. **Client / server.** The client **predicts** power each frame from the same base table and the replicated regen modifiers, keeps its own five-second timer, and predicts runes (WC:Unit_C:17879-17980, WC:Ui/RuneInfo.cpp:331-395). Rage gained arrives in the attack message (WC:Object/ObjectClient/UnitCombatLog_C.cpp:940-945). The server sends other players' power only every 2 s (TC:Player:2019-2022).
3. **Data.** `gtRegenMPPerSpt`, `gtRegenHPPerSpt`, `gtOCTRegenHP`, `SpellRuneCost`. Hardcoded: the rate table, maxima, the rage formula, happiness.
4. **Flaws.** A spell id inside the rage formula, and the emulators do not agree on its value: ×2 TC (Unit:13043), ×3 AC (AC:Unit:15987), ×1.3 CM (CM:Player:2646) and VM (VM:Player:2265). A death knight class check runs in the regen loop (Player:1917).
5. **Port.** `game/powers`: `PowerDef` gains `regenInCombat`, `regenOutOfCombat`, `regenStat` (a derived stat), `pauseAfterSpendMs`, `startsAt`, `deathValue`. Add `power_gains` rows: power, event (hit dealt, hit taken, kill, spend), coefficient, level curve. Keep amounts as fixed-point thousandths so carry is exact. `client` predicts with the same `game` function. GM: **contradicts**. Lines 203-209 hold one regen and one decay, and line 256 says only runes need code; rage and mana do not fit either.
6. **Depends on.** 2, 7, 10 (in combat). 7. **Size** M, runes another M. 8. **Priority: slice** for mana and energy, core for rage, **later** for runes and focus, **skip** happiness (its numbers are guesses; from memory, Blizzard later removed it).

## 5. Auto attack and swing timers

1. **How it works.** Separate timers for main hand, off hand and ranged (TC:Unit:476-481). Each update, if attacking, not casting, and the timer is ready, check range and a 120° front arc, then swing. On failure retry after 100 ms. Two hands stay at least 200 ms apart (Player:1004-1084, Unit.h:779). Melee reach is both combat reaches + 4/3 yd, never below 5 yd (Unit:642-646).
   - Parrying shortens the parrier's current swing by 40% of its length, but not below 20% remaining (Unit:1456-1487; same in CM:Unit:2384-2414).
   - "Next swing" abilities replace the white hit (Unit:2114-2115). Extra attacks wait until the next update (460-473).
   - Ranged auto shot is a repeating spell; moving delays it, while a wand is cancelled (Unit:2925-2965).
2. **Client / server.** The client asks to start or stop, checks `CanAttackNow` first (WC:Unit_C:11855-11877), and plays the attack round the server sends (WC:Object/ObjectClient/UnitCombat_C.cpp:138, 311). The server owns timing and results.
3. **Data.** Weapon speed on the item; attack time and reach on the creature. Hardcoded: 200 ms, 100 ms, arc, parry haste, spell id 75 for auto shot (Unit:2925-3009).
4. **Flaws.** Swing logic for players sits in `Player::Update`, and creatures have another copy in AI. Timers stop at zero, so time past the ready point is lost and real attack speed depends on server tick rate (Unit:477).
5. **Port.** `game/swing`: `Swing{nextTick, weapon, speed, replacedBy}` per hand, stepped once for **all** units. Carry overshoot. Add `Unit.autoAttack{on, target}`. The replaced swing is a `SpellDef` flag `onNextSwing`. Repeating ranged attack is a flag `autoRepeat`. Haste changes the remaining fraction, not the base. GM: **missing** entirely, and it has only one cast slot where WoW has four (generic, channel, melee, auto repeat; Unit.h:620-623).
6. **Depends on.** 2, 6, 8, range and facing. 7. **Size** M. 8. **Priority: slice.** The energy class feels wrong without it, and adding it later changes balance for everything.

## 6. Melee and ranged attack table

1. **How it works.** One roll of 0 to 9,999 is compared against running sums. TC order: miss, dodge, parry, glancing, block, critical, crushing, normal (TC:Unit:2165-2291). Because it is one roll, avoidance pushes critical hits off the table. Against an equal-level creature: miss 5% (+19% for white hits when dual wielding, Unit:12085), dodge, parry and block 5%.
   - Parry and block need the attacker in the front 180°. Players cannot dodge from behind; creatures can (2195-2198). A casting or stunned target cannot avoid (2201).
   - A sitting player always takes a critical (2213).
   - Glancing: player or pet against a creature of equal or higher level only. Crushing: creature 4+ levels above, ×1.5 (1375-1382, 2269-2287).
   - **Abilities use a second procedure**: one roll for miss, resist, dodge, parry, block, then a *separate* critical roll (2421-2563). Ranged cannot be dodged or parried.
   - **Disagreements.** AC rolls block before glancing and crushing before critical (AC:Unit:3166-3240). VM rolls one table for abilities and whites alike (VM:Caster:428-770). AN rolls miss, dodge, parry, block and critical independently (AN:Unit.cpp:1255-1377), which gives different totals.

   | Against +3 levels | TC / AC | CM |
   |---|---|---|
   | Glancing chance | 24% (TC:Unit:2236-2250, AC:Unit:3196) | 25% (CM:Unit:3863-3874) |
   | Glancing damage lost | 20 to 30% (TC:Unit:1345-1374) | 25 to 45% by its formula (CM:Unit:3893-3925) |
   | Critical chance lost | 4.8% (TC:Unit:2790-2797) | 3% (CM:Unit:4375-4379) |

2. **Client / server.** Server only. The client gets outcome, amount, absorb, resist, block and flags, then animates (WC:Object/ObjectClient/UnitCombat_C.cpp:311-374).
3. **Data.** None. All probabilities and the order are code. They belong in one rules table.
4. **Flaws.** Two code paths for nearly the same thing. Weapon damage, including armour, is computed before the outcome is known (TC:Unit:1204-1236). Skill points are an indirect way to say "level difference × 5".
5. **Port.** `game/hit`: `HitOutcome rollAttack(ref Rng, in AttackContext)`, a pure function with one ordered list, plus a flag for abilities (no glancing or crushing, critical rolled apart). `attack_rules` holds base chances and slopes by victim type; no weapon skill. Return every boundary with the outcome so the debug panel can show the table. GM: **partly wrong**. Step 6 (line 153) is one flat list that mixes two procedures and omits glancing, crushing, evade, deflect and reflect.
6. **Depends on.** 2, 14, facing. 7. **Size** M. 8. **Priority: slice** for miss, dodge, critical and facing. Core for parry, block, glancing. **Skip crushing** unless raid tanking needs it.

## 7. Spell hit, critical and resistance

1. **How it works.** `SpellDef`'s defence class chooses the path: none always hits, magic uses the spell roll, melee and ranged use the table above (TC:Object:2572-2619). Order: immune, then friendly or self always lands, evade, reflect, hit.
   - Hit chance is 96% minus 1 per level of difference, up to 2 levels. From 3 on, 94% minus 11 per extra level for creatures, 7 for players: +3 is 83% (TC:Object:2470-2560; same in AC:Object:3591-3593 and CM:Unit:4536-4549). Miss can reach 0% in TC and CM. AC floors hit at 1%. VM has hit between 1 and 99% (VM:Caster:876-878).
   - **Binary** spells (a control effect, no partial) fold resistance into the hit roll. Others lose 0 to 100% in 10% steps around an average (TC:Unit:1681-1701).
   - Critical is a separate roll: ×1.5 for magic, ×2 for melee and ranged class (7197-7238). TC gives creature spells no critical unless a player owns them (6955-7007).
   - Average resistance is R/(R + C). **C disagrees**: 5 × level, with 510 fixed for level 83, in TC (1737-1778); a level curve giving 400 at 80 and 506 at 83 in AC (AC:Unit:2375-2385). CM has no such curve at all: R/(5 × level), capped at 75% (CM:Unit:4629-4640).
   - Repeated control: 100, 50, 25, 0% duration, resetting 15 s after it ends; taunt has its own steps (TC:Unit:8774-8872).
2. **Client / server.** Server rolls. Client shows the miss reason.
3. **Data.** `Spell.dbc` defence class, attributes, mechanic. Hardcoded: hit numbers, the "can critical" list, diminishing groups, one boss level.
4. **Flaws.** Critical chance has a long switch of class icons and ids (Unit:7009-7195). Five or more separate immunity lists (7650-7809).
5. **Port.** `game/hit`: `rollSpell`. Add `DefenseClass defense` and flags `cannotMiss`, `cannotCrit`, `binary`, `cannotReflect` to `SpellDef`. Tables `level_rules`, `diminishing_groups` (group, steps, reset, applies to players or all). One `Immunity{kind, mask, source}` list derived from auras. GM: **missing** defence class in the record (line 26 names it in WoW, line 69-99 drops it); diminishing returns are named in a comment only (line 75).
6. **Depends on.** 2, 14, auras. 7. **Size** M. 8. **Priority: slice** for hit, critical, immunity and diminishing (stuns are in the slice and 3v5 is unplayable without it). **Later or skip** for partial resistance.

## 8. Armour and the damage pipeline

1. **How it works.** White hit in TC (Unit:1145-1440) and spell (1006-1118):

   | # | White hit | Spell |
   |---|---|---|
   | 1 | Weapon roll + attack power share | Base roll + power × coefficient |
   | 2 | Attacker's bonuses | Attacker's bonuses, then spell modifiers |
   | 3 | Victim's "damage taken" | Same |
   | 4 | Armour (physical) | Armour if physical |
   | 5 | Table outcome: ×2, glancing, crushing, −block | Critical, then block if physical |
   | 6 | Resilience | Resilience |
   | 7 | Partial resistance | Same |
   | 8 | Absorb shields, then mana shields | Same |
   | 9 | Split to another unit: flat, then percent | Same |
   | 10 | Apply to health, then effects of being hit | Same |

   - Armour reduction = A/(A + K), capped at 75%, where K = 400 + 85 × L and L grows faster above 59 (Unit:1650-1661; same in AC:Unit:2335-2347, CM:Unit:2610-2620). It uses the **attacker's** level.
   - Armour penetration is limited to (A + K)/3 and uses the victim's level (TC:Unit:1596-1647).
   - Default spell coefficient is cast time / 3.5 s, or duration / 15 s for periodic. Area halves it (Unit:10630-10780). Real spells override it in a table.
   - Applying damage (724-997) does: break auras, rage, duel floor of 1 health, kill or subtract, threat, durability, cast pushback. Pushback is 0.5 s, twice at most; channels lose 25% (Spell:7226-7300).
2. **Client / server.** Server only. The client receives the final amount with absorbed, resisted and blocked parts for text and log.
3. **Data.** Effect values and coefficients. Hardcoded: shield order by family, category 56 and spell 58597 (TC:Spells/Auras/SpellAuraEffects.h:320-345), many class bonuses by icon (Unit:6533-6848).
4. **Flaws.** "Calculate" consumes shields, spends mana and **deals** the split damage before the main hit is logged (Unit:1780-2025; same in CM:Unit:2732-2875). A preview or retry is impossible. `DealDamage` also handles achievements, battleground score, loot rights and duels. Integer rounding happens at each step.
5. **Port.** `game/damage` in two phases. `DamageResult resolve(in DamageRequest, in World, ref Rng)` changes nothing and returns final amount, each reduction, shield drains and split hits. `apply(ref World, in DamageResult)` is the only function that lowers health. It emits `GameEvent`s; threat, power gain, procs, pushback and durability are handlers of the event in a declared order. Absorb auras get `absorbPriority`. Keep a running amount in one integer unit (hundredths) and round once. Table `mitigation_rules` for K and caps. Limit split and reflected hits with a depth counter. GM: **missing**. Line 154 goes from roll straight to effect handlers, so each handler would invent its own order.
6. **Depends on.** 2, 6, 7, auras. 7. **Size** L. 8. **Priority: slice** (stages 1 to 3, 5, 8, 10 with empty hooks for the rest). Armour core, split later.

## 9. Healing

1. **How it works.** (base + healing power × coefficient) × caster's percent × target's "healing taken" × critical 1.5, then heal-absorb shields, then clamp to missing health (TC:Unit:7240-7540, 2027-2088, 6104). Only the strongest positive and the strongest negative "healing taken" apply (7498-7540), so two 50% wounds do not make 75%. Healing that misses health counts as overhealing and gives no threat. No level or hit roll.
2. **Client / server.** Server only. Client shows amount and overheal.
3. **Data.** As damage. A default ×1.88 converts old healing power; it is an artefact of merging two stats.
4. **Flaws.** A near copy of the damage functions with its own class switch. One spell's heal and damage share one critical roll and one number (Spell:2501-2744).
5. **Port.** Same `resolve`/`apply` pair with a shorter stage list: `HealResult{effective, over, absorbed, critical}`. Add to auras a `StackRule` (sum, multiply, strongest). GM: **missing** (only the effect name). The stacking rule is unspecified everywhere, see gap 12.
6. **Depends on.** 2, 8. 7. **Size** S. 8. **Priority: slice.**

## 10. Threat and combat state

1. **How it works.** Combat is a set of **references between pairs** of units, stored on both. A unit is in combat exactly while it has one. References with creatures last until ended; player against player ends 5 s after the last hostile act (TC:Combat:25-87, 188-201, 382-407; CombatManager.h:84). AC has the same 5 s (AC:Combat/CombatManager.h:96); VM uses 5.5 s (VM:Objects/UnitDefines.h:68).
   - Threat: creatures only, not pets or totems (Threat:181-199). 1 damage = 1 threat; effective healing 0.5, split among enemies fighting the target (738-764; Spell:2602). Modifiers come per school and per spell.
   - Target switches above 110% in melee or 130% at range; checked each second (606-659, 220-231). AC, CM and VM agree (AC:Combat/ThreatManager.cpp:748-767, CM:Combat/ThreatManager.cpp:400-411, VM:Threat/ThreatManager.cpp:343-354).
   - Taunt raises threat to the highest and forces the target while it lasts (494-512). Immune or breakably controlled targets are passed over (119-130).
   - Leaving: evade past a leash. CM uses a pursuit timer (15 s default by its own comment) plus distance (CM:Combat/CombatManager.cpp:33-56, 100-125). TC leaves this to creature AI, which I did not read.
2. **Client / server.** Server sends the list ×100 (Threat:846-876); the client turns it into a percentage and a status for frames and sounds (WC:Unit_C:17608-17650).
3. **Data.** `spell_threat` table; default bonus threat is the spell's level, a **guess** (Spell:5085-5135).
4. **Flaws.** CM and VM keep one timer per unit, so it cannot say *who* you fight. Threat is added inside the damage function. AI callbacks fire in the middle of changes.
5. **Port.** `game/combat`: `CombatRef{a, b, kind, expiresTick, suppressed}` in one per-area table with an index per unit; `ThreatEntry{target, amount, taunt, state}` on the creature's side. Threat is a handler of damage and heal events. `SpellDef` gets `threatFlat`, `threatPct`. Rules 110, 130, 5 s go in `combat_rules`. GM: **names "threat list" on `Unit` (126) with no rules**, and has no combat state. `sanctuary` in the first slice, out-of-combat decay and "cannot use in combat" all need it.
6. **Depends on.** 1, 8, 13. 7. **Size** M. 8. **Priority: slice** for combat references (PvP only), core for threat.

## 11. Death, corpse, ghost, resurrection, durability

1. **How it works.** Death removes auras except those marked, stops combat and unsummons totems (TC:Unit:8668-8716). A player is rooted with a 6 min release timer (Player:4462-4491). Release creates a corpse, gives a ghost aura with 1 health, and moves the player to the nearest allowed graveyard (4320-4372, 4792-4840). Returning to the corpse allows resurrection after 30, 60 or 120 s for repeated deaths (120-123, 23788-23868).
   A healer NPC costs resurrection sickness, shorter for the first levels after it starts (4436-4455). Death in PvE costs 10% durability on worn items (4573-4615; TC:World:624-635). Each hit has a 0.5% chance to wear one slot (Unit:923-944). At 0 an item gives no stats (Player:4660-4666).
2. **Client / server.** Server owns state, corpse position and delay. Client shows the dialog, timer, map marker and ghost look.
3. **Data.** Graveyards by zone and faction, durability cost tables. Hardcoded: delays, ghost spell ids, a race check for one ghost form (Player:4326).
4. **Flaws.** `Unit::Kill` (Unit:10903-11227) does loot, experience, procs, pets, durability, instances and a class check for one talent.
5. **Port.** `game/death`: `LifeState` (alive, dead, ghost), `apply` emits `UnitDied{victim, killer, credit}`, and loot, experience and quests subscribe. The corpse is an object in the area, and `characters` stores its position. Ghost is a normal aura. "Survive at 1 health instead" is an aura kind that `resolve` checks. GM: **missing**. The slice has no rule for what happens at 0 health.
6. **Depends on.** 8, 10, maps. 7. **Size** M. 8. **Priority: slice** for dead and instant respawn, core for the corpse run, later for durability (with items).

## 12. Pets, guardians, totems, charm and possession

1. **How it works.** Three relations per unit: summoner, creator, charmer, each with a replicated id (WC:Object/Unit.h:54-60). Minions inherit PvP flags and speed; one controlled pet at a time (TC:Unit:5852-6002). Pets disappear out of range or when unlinked (Pet:609-711).
   - Owner stats scale pets: 30% to 75% of stamina by type, 35% armour, 40% resistance, 22% of ranged attack power for hunter pets and so on (Stat:1234-1603).
   - Totems: four slots, stationary, cast their spell, die with owner or duration (TC:Entities/Totem/Totem.cpp:28-179).
   - Charm replaces faction and gives an action bar; possession also hands over movement and camera. One charmer at a time (Unit:11462-11637).
2. **Client / server.** The client shows the pet bar and, when possessing, sends movement for the unit. The server runs pet AI and validates.
3. **Data.** `PetLevelInfo` in the database, `SummonProperties`, `CreatureFamily`.
4. **Flaws.** Pet scaling tests creature entry ids one by one: 510, 1964, 15352, 15438, 19668, 27829 and more (Pet:997-1104). Charm saves the old faction in a field and restores it (Unit:11532), so any other change in between is lost. One charm path rewrites the creature's class (11599-11605).
5. **Port.** `game/control`: `Control{owner, summonKind, slot, charmAura}`. The **controller is derived**: charm aura's caster, else owner, else self. Faction and PvP state are read through the controller, so nothing is saved or restored. Tables `summons` (kind, slot, duration, limit) and `pet_scaling` (creature, from owner stat, to stat, percent). Possession changes which input stream drives the unit, in `server`. GM: "creatures and pets are all units" (126) and nothing more; **missing** a summon effect, ownership and scaling.
6. **Depends on.** 1, 2, 10, 13, creature AI. 7. **Size** XL. 8. **Priority: core** for owner, guardian and simple pet; later for totems, charm and possession. Put `owner` on `Unit` in the slice, since kill credit and hostility read it.

## 13. PvP flag, duels, factions, hostility

1. **How it works.** Two separate questions. *Reaction* (hostile, neutral, friendly) and *may attack* (valid target).
   - Reaction order: self or same owner, forced reputation, duel, raid member, free-for-all, reputation or at war, then faction template (TC:Object:2663-2748). A template has its own group bits, friend and enemy masks, and up to four listed friends and enemies (WC:DB/Rec/FactionTemplateRec.h). Reaction is **not symmetric**, and may-attack checks both directions (TC:Object:2943).
   - May attack then asks: dead, visible, untargetable, immune flags, sanctuary; player against player needs the target flagged, both free-for-all, or a duel (2857-2998).
   - The PvP flag lasts 5 min after the last cause (Player:20257-20272).
   - Duel: 3 s countdown, 10 s to return when past 50 yd, ends at 1 health, then removes debuffs the opponents placed (Player:6899-7035; TC:Handlers/DuelHandler.cpp:39-43).
2. **Client / server.** **The client runs nearly the same two functions** to colour names, pick the cursor and refuse a target (WC:Unit_C:2899-3040, 3105-3209). The server decides.
3. **Data.** `FactionTemplate`, `Faction`, zone flags. Durations are hardcoded.
4. **Flaws.** The rule is written twice and can drift apart. Group logic is mixed in. Where I compared them they agree: for two units not controlled by players, an attack is valid when *either* hates the other (WC:Unit_C:3158-3160, TC:Object:2929-2930).
5. **Port.** One pure function in `game/hostility`, `Reaction reaction(in View a, in View b, in Relations)` and `bool mayAttack(...)`, used by `server` and `client` with the same inputs. Tables `factions` and `faction_relations` (from, to, reaction). `Relations` holds duel, group, team and free-for-all. Teams in an arena are just another relation. GM: **too thin**. Line 187 says "who may attack whom", which is only the last step.
6. **Depends on.** 1, 10, 12, groups. 7. **Size** M. 8. **Priority: slice** for factions, team relation and `mayAttack`; core for the PvP flag; later for duels and reputation.

## 14. Level difference rules

1. **How it works.** Level difference appears in many formulas: melee miss, dodge, parry, glancing, crushing, critical (6); spell hit (7); armour constant by attacker level (8); extra resistance of 5 per level for non-binary spells (TC:Unit:1764-1765); rating value by level (3); creature daze chance (1499-1520). A boss counts as target level + 3 (TC:Entities/Creature/Creature.cpp:2752-2763).

   | Player against creature | +0 | +1 | +2 | +3 |
   |---|---|---|---|---|
   | Melee special miss (TC:Unit:12090-12099) | 5% | 5.5% | 6% | 8% |
   | Spell miss (TC:Object:2470-2560) | 4% | 5% | 6% | 17% |

2. **Client / server.** Server computes. Client colours the level and hides it when much higher (skull); the exact client threshold was not read.
3. **Data.** None; all constants in code, several per function.
4. **Flaws.** The rule is spread over about ten functions, expressed as skill points, with the cliff at +3 hidden in each. AC exposes a few multipliers as server options (AC:Object:3577-3588), which is configuration, not design.
5. **Port.** One table `level_rules`: difference (clamped −10 to +10), victim kind, miss, spell miss, avoidance, critical, glancing. `LevelRule rule(attacker, victim)` is fetched once per hit. Compare **effective** levels so scaling content is possible later. GM: **missing**.
6. **Depends on.** None; used by 6, 7, 8. 7. **Size** S. 8. **Priority: core.** In the slice everyone is the same level, but `rule()` should exist and return zeros.

## Mistakes and gaps in GAMEPLAY.md

**Wrong or contradicted**

1. **Line 134, stat formula.** It lacks the flat part inside the first percentage. Correct: `((base + baseFlat) × basePct + flat) × totalPct`.
2. **Line 252, "conversions are one step".** WoW chains: strength to attack power to weapon damage; stat to rating to percentage; attack power to spell power. Use layers with a declared order.
3. **Lines 221-228, linear `perPoint`.** Cannot express the first-20-points rule, diminishing avoidance or mana regen (√intellect × spirit, two stats at once).
4. **Lines 203-209 and 256, `PowerDef`.** No five-second rule, no gain from hits, no different rate in combat. "Only runes need code" is false for rage and mana.
5. **Line 153, one roll list.** Auto attacks, weapon abilities and spells use different procedures.
6. **Line 131, "nobody sets or clears a flag".** Right for stuns, too absolute. Death, combat references, the PvP timer and auto attack are stored state. Say "control effects are derived".
7. **Line 128, one `Cast` per unit.** Needs a queued next-swing spell and an auto-repeat beside the cast or channel.

**Missing**

8. A damage and heal pipeline with a fixed order. This is the largest gap, and the one most likely to recreate the "hacked together" engine.
9. Auto attack and swing timers. Required by the energy class in the first slice.
10. Combat state. `sanctuary`, in the slice, has nothing to act on.
11. What happens at 0 health.
12. **Stacking rules.** Do two +10% add or multiply? In TC, spell modifiers sum percentages after flats, and only one charged modifier applies (TC:Player:20809-20871), while stat percentages multiply (TC:Unit:8987-9009). Also: same aura from two casters, strongest only, and current health when the maximum changes.
13. `SpellDef` fields: defence class, threat, required weapon, caster and target condition, reagent, spell level, school lockout on interrupt. `SpellEffectDef`: attack power coefficient, own mechanic, summon reference.
14. Procs (line 142) list five events. TC distinguishes 14 hit results and 3 phases: cast, hit, finish (TC:Spells/SpellMgr.h:210-233). At least dodge, parry, block, absorb and phase are needed, plus an internal cooldown.
15. Armour, resistance, immunity list, diminishing groups, level rules, ownership.
16. **Determinism.** Who owns the random generator, the order in which units step, and rounding. One generator per area, seeded and saved in replays; integers for health and amounts.
17. **Audience** of each replicated value (self, controller, group, all).

**Suggested additions to the first slice:** swing timer, `resolve`/`apply`, combat references for PvP, dead and respawn, `mayAttack`, diminishing stuns, defence class. **Suggested section:** "Combat", between sections 4 and 5.

## Open decisions for the user

1. **Ratings or plain percentages on gear?** Ratings let old gear fade, and cost explanation. Recommendation: plain percentages until levelling exists.
2. **Keep miss on equal-level targets?** WoW has 5% melee and 4% spell, and gear that removes it. Recommendation: no miss at equal level, keep dodge and parry.
3. **Single-roll table or separate rolls?** Recommendation: single roll for auto attack, as WoW, since it makes caps clear.
4. **Does avoiding from behind matter?** Yes keeps positioning; it needs facing on the server.
5. **Partial resistance and crushing blows?** Recommendation: drop both. Emulators do not agree on the resistance numbers, and both add variance a player cannot act on.
6. **Percent modifiers: add or multiply?** Recommendation: add within one property, multiply between the attacker, victim and critical stages.
7. **Pushback:** keep WoW's 0.5 s twice, or none in PvP?
8. **Death cost:** corpse run and durability, or quick respawn?
9. **Pets in the first release?** They are the single largest item here (XL).
10. **Exact WoW numbers or only the structure?** GM:6-7 says shipped numbers are our own. Then the disputed constants above do not matter, and tests should check structure instead.

## Not checked

- Client: `RuneInfo.cpp` bodies, duel and corpse code, the level-colour threshold, the rest of the character sheet. Whether the decompilation matches the binary is unknown.
- TC: pet experience, talents and loading; vehicles; creature AI, evade and leash; battleground and arena death; `worldserver.conf` was not found, so defaults come from World.cpp.
- AC and CM: only the functions cited. Their threat modifiers, healing, pets, death and duels were not compared. VM and AN: hit, resistance, rage, threat switching (VM) and one strike function (AN).
- DM: only FORMULAS.md (first part) and the combat survey; its GAMEPLAY.md and `research/` were not read, RULES-AUDIT.md was only searched.
- No number was checked against retail logs or data files. The database contents and `.dbc` values were not opened.

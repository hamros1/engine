# Audit 1: combat and units

How WoW 3.3.5a turns stats, weapons and hits into damage, and how four emulators and the client differ. Everything comes from reading; nothing was run.
**Used today:** §2 to §8 (stats, ratings, mana and energy, swings, hits, armour, damage), player combat from §10 and sides from §13, all for level 80 only.
**Not built:** healing (§9), threat, respawn, pets, factions, level differences. "Ours" lines were checked against the code on 21 December 2026.

**Where the sources are.** Emulators are in `~/engine-research/emulators/`.

| Prefix | Root, and short file names |
|---|---|
| TC: | `trinity/src/server/game/`. `Unit`=Entities/Unit/Unit.cpp, `Unit.h`=Entities/Unit/Unit.h, `Stat`=Entities/Unit/StatSystem.cpp, `Player`=Entities/Player/Player.cpp, `Object`=Entities/Object/Object.cpp, `Pet`=Entities/Pet/Pet.cpp, `Combat`=Combat/CombatManager.cpp, `Threat`=Combat/ThreatManager.cpp, `Spell`=Spells/Spell.cpp, `World`=World/World.cpp |
| AC: | `azeroth/src/server/game/`, same short names |
| CM: | `cmangos/src/game/`. `Unit`=Entities/Unit.cpp, `Player`=Entities/Player.cpp (Wrath rules) |
| VM: | `vmangos/src/game/`. `Caster`=Objects/SpellCaster.cpp, `Player`=Objects/Player.cpp (1.12, comparison only) |
| AN: | `~/Downloads/antrix-src/src/game/` (old, comparison only) |
| WC: | client `~/wow-dev/WoW/Source/`. `Unit_C`=Object/ObjectClient/Unit_C.cpp |
| DM: | `~/dmangos/docs/` |

A bare number repeats the last file named. A reference without a prefix is TC's.
**Trust.** Server formulas are emulator reconstructions, not Blizzard's. TC, AC and CM share ancestry, so their agreement is weak evidence.

**The two lessons.** Emulators change state while they "calculate": absorbing consumes shields and deals split damage. And every long hardcoded list
(pet scaling, attack power by class, avoidance caps, shield order) is really a small table.

## 1. Unit and object model, update fields

- Object, WorldObject, Unit, then Player or Creature. Pets are Creature > TempSummon > Minion > Guardian > Pet; a Totem is a Minion (TC:Entities/Object/Object.h:338, Unit.h:782, Entities/Creature/TemporarySummon.h:68-94, Entities/Pet/Pet.h:39, Entities/Totem/Totem.h:38).
- What clients see is an array of 32-bit words: 6 for the object, 142 more for a unit, 1,178 more for a player (TC:Entities/Object/Updates/UpdateFields.h:30,175,392). A bit mask marks changed words. Creation sends the non-zero ones, updates the changed ones (Unit:13547-13709). The client has the same layout (WC:ObjectMgrClient/Mirror.cpp:64-158, WC:Object/Unit.h:52-110).
- **Audience:** public, private, owner, special info, party member (TC:Entities/Object/Updates/UpdateFieldFlags.h). Health, power, level, faction and target are public. Stats and attack power go to self and owner. Resistances and weapon damage also go to whoever has "special info" (UpdateFields.h:92-172).
- **Avoid:** rules that read floats back out of packet words; per-viewer exceptions (tapped, lootable, faction, display) as index checks in the serialiser (Unit:13583-13698).

**Ours:** one plain struct without inheritance (`game/unit.d`). `server/area.d` and `snapshots.d` decide what each player is told.

## 2. Primary and derived stats, modifier groups

- A value is `((base + baseFlat) × basePct + totalFlat) × totalPct` (TC:Unit:9206-9230; groups Unit.h:137-155). Item armour sits inside `basePct`; buffs go in `totalFlat`.
- Stamina: the first 20 points give 1 health each, the rest 10. Intellect: the first 20 give 1 mana, the rest 15 (Stat:289-306).
- Agility gives 2 armour, outside `basePct` (Stat:263-287).
- Attack power has a formula for each class, such as 3 × level + 2 × strength − 20 for warriors (Stat:340-449).
- Weapon damage adds attack power / 14 × weapon speed (Stat:529-604). The off hand deals half (Unit:9172-9175). Normalised abilities use fixed speeds: 1.7 dagger, 2.4 one-hand, 2.8 ranged, 3.3 two-hand (Unit:10782-10820).
- Critical chance from agility or intellect: class base + stat × a table ratio per level (Player:5115-5130, 5185-5200). Tables `gtChanceToMeleeCrit(Base)`, `gtChanceToSpellCrit(Base)`.
- Dodge, parry and extra miss from gear diminish: `cap·x / (x + cap·k)`, plus an undiminished part (Stat:688-724). Parry caps are 47.0 or 145.6, dodge caps 88.1 to 150.4 (Stat:752-807). **Miss cap is a guess:** TC uses 16 for every class with "?" comments (Stat:726-739), CM 16 for tanks and 0 for others (CM:Unit:4392-4406).
- Chains exist: armour to attack power, attack power to spell power, stat to rating (Stat:474-482, 513; Player:5316-5319; aura type in TC:Spells/Auras/SpellAuraDefines.h:365).
- **Two percentages:** spell modifiers add their percentages after the flat parts, and only one charged modifier applies (Player:20809-20871). Stat percentages multiply (Unit:8987-9009).
- The server sends finished totals plus positive and negative buff parts (WC:Object/Unit.h:93-109). The client's character sheet repeats some conversions for tooltips (WC:Ui/ScriptEvents_Scripts.cpp:3213, 3327, 3408).
- **Avoid:** adding and removing modifiers on running totals (Unit:8963-9009): it drifts, and one missed removal is permanent. The order of dependent updates is written by hand (Stat:99-176), and creatures take another path (Stat:1072-1215).

**Ours:** `game/stats.d` recomputes everything from rows, in the order of the `Stat` enum. Flat auras are added, then aura percentages multiply the whole.
There is no percentage on the base alone, because no row needs one.

## 3. Combat ratings

- 25 ratings (TC:Unit.h:334-363). Percentage = rating × class scalar / level table value (Player:5202-5221; `gtCombatRatings`, `gtOCTClassCombatRatingScalar`). What each rating does is a switch in code (Player:5311-5396).
- Expertise truncates to whole points, each removing 0.25% dodge and parry (Player:5223-5235; CM:Unit:4573-4591). Defence rating gives skill points, each worth 0.04% of miss, dodge, parry, block and critical taken (Unit:2595-2797).
- **Resilience** lowers critical chance taken by its percentage, critical damage by 2.2 times that (cap 33%), and all player damage by 2.0 times (Unit.h:1067-1079). Only for players and what they own (TC:Entities/Player/Player.h:1674, Unit:12000-12003; AC:Player:422, Unit:7631).
- The client converts raw ratings with its own copy of the tables (WC:Ui/ScriptEvents_Scripts.cpp:3193-3207).
- **Avoid:** haste that removes the old percentage and applies the new one, with float error (Player:5279-5309).

**Ours:** hit, critical, haste and resilience ratings, as rows of `stat_conversions` for level 80. No expertise or defence. The Living Weapon's loadout has no resilience.

## 4. Powers and regeneration

Seven powers; rage and runic power are stored × 10 (TC:Unit:9464-9489).

| Power | Maximum | In combat | Out of combat | Gained by |
|---|---|---|---|---|
| Mana | Stats | Spirit regeneration stops for 5 s after spending mana, except an aura's share | √int × spirit × table, plus flat | Regeneration |
| Rage | 100 | Holds | −1.25/s | Hits dealt and taken |
| Energy | 100 | +10/s | +10/s | Regeneration |
| Focus (pet) | 100 | +5/s in the client table | same | Regeneration |
| Runic power | 100 | Holds | −1.25/s | Spending runes |
| Runes | 6 | 10 s each | same | Time |
| Happiness (pet) | 1,050,000 | Falls 1.5× faster (**emulator guess**) | −670 each 7.5 s | Feeding |

Sources: Stat:924-985, Unit:10822-10825, Player.h:284, Pet:713-732; WC:Object/Unit.cpp:194-215. Below level 15 mana regeneration gets a bonus (Stat:978).
Tables: `gtRegenMPPerSpt`, `gtRegenHPPerSpt`, `gtOCTRegenHP`, `SpellRuneCost`.

- **Rage** from a hit dealt is (damage/c × 7.5 + weapon speed × factor) / 2, from a hit taken damage/c × 2.5, with c a quadratic in level (Unit:13021-13043, 803-818). Absorbed damage counts (Unit:726, 933). AC also caps the dealt part at twice the damage term (AC:Unit:15979). One spell id inside the formula has a different value everywhere: ×2 TC (Unit:13043), ×3 AC (AC:Unit:15987), ×1.3 CM (CM:Player:2646) and VM (VM:Player:2265).
- **Health** regenerates every 2 s out of combat, ×1.5 sitting (Player:1922-1933, 2056).
- **Runes:** three types, two of each (DM:wotlk-survey/2-spells-combat.md section 9). Up to 2.5 s of waiting is credited to the next recharge (Player:24333-24399). A death knight class check runs in the regeneration loop (Player:1917).
- The client **predicts** power each frame from the same table and the replicated modifiers, with its own five-second timer, and predicts runes (WC:Unit_C:17879-17980, WC:Ui/RuneInfo.cpp:331-395). Rage gained arrives in the attack message (WC:Object/ObjectClient/UnitCombatLog_C.cpp:940-945). Other players' power is sent only every 2 s (Player:2019-2022).

**Ours:** mana and energy as WoW's, in thousandths so that nothing is lost to rounding, and our own Strain, filled from health lost on both sides
(`game/powers.d`, `powers`, `power_gains`). Unlike rage, absorbed damage gives no Strain. No health regeneration.

## 5. Auto attack and swing timers

- Separate timers for main hand, off hand and ranged (TC:Unit:476-481). When attacking, not casting and ready: check range and a 120° front arc, then swing. On failure try again after 100 ms. Two hands stay at least 200 ms apart (Player:1004-1084, Unit.h:779).
- Melee reach is both combat reaches + 4/3 yd, never below 5 yd (Unit:642-646). **More when both run:** see audit 2 §2. CM gives the 8/3 yd to auto attacks too (CM:Unit:793-794).
- A parry shortens the parrier's current swing by 40% of its length, but not below 20% remaining (Unit:1456-1487; same in CM:Unit:2384-2414).
- "Next swing" abilities replace the white hit (Unit:2114-2115). Extra attacks wait until the next update (460-473).
- Auto shot is a repeating spell; moving delays it, while a wand is cancelled (Unit:2925-2965). It is tested by spell id 75 (Unit:2925-3009).
- The client asks to start or stop, checks `CanAttackNow` first (WC:Unit_C:11855-11877), and plays the round that the server sends (WC:Object/ObjectClient/UnitCombat_C.cpp:138, 311).
- **Avoid:** timers that stop at zero, so that attack speed depends on the server's tick rate (Unit:477).

**Ours:** `game/swing.d`, one path for every unit. A late swing carries over, and a blocked one is tried again in every step. No ranged attack, next swing or extra attacks.

## 6. Melee and ranged attack table

One roll of 0 to 9,999 against running sums. TC's order: miss, dodge, parry, glancing, block, critical, crushing, normal (TC:Unit:2165-2291). So avoidance pushes critical hits off the table.

- Against an equal level creature: miss 5% (+19% for white hits when dual wielding, Unit:12085), dodge, parry and block 5%.
- Parry and block need the attacker in the front 180°. Players cannot dodge from behind; creatures can (2195-2198). A casting or stunned target cannot avoid (2201). A sitting player always takes a critical (2213).
- Glancing: player or pet against a creature of equal or higher level only. Crushing: creature 4+ levels above, ×1.5 (1375-1382, 2269-2287).
- **Abilities use a second procedure:** one roll for miss, resist, dodge, parry, block, then a *separate* critical roll (2421-2563). Ranged cannot be dodged or parried.
- **Disagreements.** AC rolls block before glancing and crushing before critical (AC:Unit:3166-3240). VM rolls one table for abilities and whites alike (VM:Caster:428-770). AN rolls miss, dodge, parry, block and critical independently (AN:Unit.cpp:1255-1377).

| Against +3 levels | TC / AC | CM |
|---|---|---|
| Glancing chance | 24% (TC:Unit:2236-2250, AC:Unit:3196) | 25% (CM:Unit:3863-3874) |
| Glancing damage lost | 20 to 30% (TC:Unit:1345-1374) | 25 to 45% by its formula (CM:Unit:3893-3925) |
| Critical chance lost | 4.8% (TC:Unit:2790-2797) | 3% (CM:Unit:4375-4379) |

- The client gets outcome, amount, absorb, resist, block and flags, then animates (WC:Object/ObjectClient/UnitCombat_C.cpp:311-374).
- **Avoid:** computing weapon damage and armour before the outcome is known (Unit:1204-1236).

**Ours:** `game/hit.d`. White hits: one table of miss, dodge, parry, critical. Abilities: avoidance, then a critical roll. No block, glancing or crushing.

## 7. Spell hit, critical and resistance

- The defence class chooses the path: none always hits, magic uses the spell roll, melee and ranged use the table above (TC:Object:2572-2619). Order: immune, then friendly or self always lands, evade, reflect, hit.
- **Hit** is 96% minus 1 per level of difference, up to 2 levels. From 3 on, 94% minus 11 per extra level for creatures, 7 for players: +3 is 83% (Object:2470-2560; same in AC:Object:3591-3593 and CM:Unit:4536-4549). Miss can reach 0% in TC and CM. AC floors it at 1%. VM keeps hit between 1 and 99% (VM:Caster:876-878).
- **Critical** is a separate roll: ×1.5 for magic, ×2 for melee and ranged class (Unit:7197-7238). TC gives creature spells no critical unless a player owns them (6955-7007).
- **Resistance.** *Binary* spells (a control effect, no partial) fold it into the hit roll. Others lose 0 to 100% in 10% steps around an average (Unit:1681-1701). The average is R/(R + C). **C disagrees:** 5 × level, with 510 fixed for level 83, in TC (1737-1778); a level curve giving 400 at 80 and 506 at 83 in AC (AC:Unit:2375-2385). CM has no such curve: R/(5 × level), capped at 75% (CM:Unit:4629-4640).
- **Repeated control:** 100, 50, 25, 0% duration, reset 15 s after it ends; taunt has its own steps (Unit:8774-8872). See audit 2 §13.
- **Avoid:** a long switch of class icons and ids for critical chance (Unit:7009-7195), and five or more separate immunity lists (7650-7809).

**Ours:** immune, then a 4% miss less spell hit, then critical. School immunity is tested again on arrival. No resistance, reflect, evade or friendly spells.

## 8. Armour and the damage pipeline

TC's order for a white hit (Unit:1145-1440) and a spell (1006-1118):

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

- **Armour** reduction = A/(A + K), capped at 75%, with K = 400 + 85 × L, where L grows faster above 59 (Unit:1650-1661; same in AC:Unit:2335-2347, CM:Unit:2610-2620). It uses the **attacker's** level. At 80, K = 15232.5.
- Armour penetration is limited to (A + K)/3 and uses the victim's level (Unit:1596-1647).
- **Default coefficient** is cast time / 3.5 s, or duration / 15 s for periodic. Area halves it (Unit:10630-10780). Real spells override it in a table.
- **Applying damage** (724-997): break auras, rage, duel floor of 1 health, kill or subtract, threat, durability, pushback. Pushback is 0.5 s, twice at most; channels lose 25% (Spell:7226-7300). Periodic and fully absorbed damage push nothing back (Unit:947).
- **Hardcoded:** shield order by family, category 56 and spell 58597 (TC:Spells/Auras/SpellAuraEffects.h:320-345), and many class bonuses by icon (Unit:6533-6848).
- **Avoid:** a "calculation" that consumes shields, spends mana and **deals** the split damage before the main hit is logged (Unit:1780-2025; same in CM:Unit:2732-2875), and rounding at each step.

**Ours:** `game/damage.d`: stages 3 to 6 in `resolve`, rounded once at the end; then `apply` takes shields, oldest first, and health. No armour penetration, resistance, mana shields or split.
Shields are worked out inside `apply`, so `resolve` does not yet return the whole result as GAMEPLAY §3 describes.

## 9. Healing

- (base + healing power × coefficient) × caster's percent × target's "healing taken" × critical 1.5, then heal-absorb shields, then clamp to missing health (TC:Unit:7240-7540, 2027-2088, 6104).
- Only the strongest positive and the strongest negative "healing taken" apply (7498-7540), so two 50% wounds do not make 75%.
- Healing above full health counts as overhealing and gives no threat. No level or hit roll.
- A default ×1.88 converts old healing power, left over from merging two stats.
- One spell's heal and damage share one critical roll and one number (Spell:2501-2744).

**Ours:** nothing yet. Step 4e needs it, with a target rule for allies and a rule for "strongest only".

## 10. Threat and combat state

- Combat is a set of **references between pairs** of units, stored on both. A unit is in combat exactly while it has one. References with creatures last until ended; player against player ends 5 s after the last hostile act (TC:Combat:25-87, 188-201, 382-407; CombatManager.h:84). AC has the same 5 s (AC:Combat/CombatManager.h:96); VM uses 5.5 s (VM:Objects/UnitDefines.h:68). CM and VM keep one timer per unit, which cannot say *who* you fight.
- **Threat:** creatures only, not pets or totems (Threat:181-199). 1 damage = 1 threat; effective healing 0.5, split among enemies fighting the target (738-764; Spell:2602). Table `spell_threat`; the default bonus is the spell's level, a **guess** (Spell:5085-5135).
- Target switches above 110% in melee or 130% at range, checked each second (606-659, 220-231). AC, CM and VM agree (AC:Combat/ThreatManager.cpp:748-767, CM:Combat/ThreatManager.cpp:400-411, VM:Threat/ThreatManager.cpp:343-354).
- Taunt raises threat to the highest and forces the target while it lasts (494-512). Immune or breakably controlled targets are passed over (119-130).
- **What others see of it:** one public bit of the unit, 0x80000 in UNIT_FIELD_FLAGS (3.3.5 branch: Entities/Object/Updates/UpdateFieldFlags.cpp:223). It is set with the first reference and cleared with the last (Combat/CombatManager.cpp, UpdateOwnerCombatState). The client asks nothing else for UnitAffectingCombat, for spells that need calm and for its own regeneration (WC:Ui/ScriptEvents_Scripts.cpp:564, WC:Magic/MagicClient/Spell_C.cpp:588, WC:Unit_C.cpp:18519). Ours is MoverFlag.inCombat.
- Leaving: CM uses a pursuit timer (15 s by its own comment) plus distance (CM:Combat/CombatManager.cpp:33-56, 100-125). See audit 4 §4.
- The list is sent × 100 (Threat:846-876); the client makes a percentage and a status of it (WC:Unit_C:17608-17650).

**Ours:** pairs with 5 s (`game/combat.d`). No threat.

## 11. Death, corpse, ghost, resurrection, durability

- Death removes auras except those marked, stops combat and unsummons totems (TC:Unit:8668-8716). A player is rooted with a 6 min release timer (Player:4462-4491). Release creates a corpse, gives a ghost aura with 1 health and moves the player to the nearest allowed graveyard (4320-4372, 4792-4840).
- Returning to the corpse allows resurrection after 30, 60 or 120 s for repeated deaths (120-123, 23788-23868). A healer NPC costs resurrection sickness, shorter for the first levels after it starts (4436-4455).
- PvE death costs 10% durability on worn items (4573-4615; World:624-635). Each hit has a 0.5% chance to wear one slot (Unit:923-944). At 0 an item gives no stats (Player:4660-4666).
- **Hardcoded:** delays, ghost spell ids, a race check for one ghost form (Player:4326). `Unit::Kill` (Unit:10903-11227) does loot, experience, procs, pets, durability, instances and a class check for one talent.

**Ours:** `die` in `game/damage.d` removes all but passive auras, ends casts, combat and travel, and the unit stays dead until the round ends. No respawn. Step 4g needs it; WoW's
corpse run does not fit, so its times are a decision for the user.

## 12. Pets, guardians, totems, charm and possession

- Three relations per unit: summoner, creator, charmer, each with a replicated id (WC:Object/Unit.h:54-60). Minions inherit PvP flags and speed; one controlled pet at a time (TC:Unit:5852-6002). Pets disappear out of range or when unlinked (Pet:609-711).
- Owner stats scale pets: 30% to 75% of stamina by type, 35% armour, 40% resistance, 22% of ranged attack power for hunter pets and so on (Stat:1234-1603). Tests creature ids one by one: 510, 1964, 15352, 15438, 19668, 27829 and more (Pet:997-1104). Tables `PetLevelInfo`, `SummonProperties`, `CreatureFamily`.
- Totems: four slots, stationary, cast their spell, die with owner or duration (TC:Entities/Totem/Totem.cpp:28-179).
- Charm replaces faction and gives an action bar; possession also hands over movement and camera. One charmer at a time (Unit:11462-11637). Charm saves the old faction in a field and restores it (Unit:11532), so a change in between is lost. One path rewrites the creature's class (11599-11605).

**Ours:** nothing, and `Unit` has no owner field. If a class gets a summoned body, derive the controller (charmer, else owner, else self) instead of saving and restoring.

## 13. PvP flag, duels, factions, hostility

Two separate questions: *reaction* (hostile, neutral, friendly) and *may attack*.

- Reaction order: self or same owner, forced reputation, duel, raid member, free-for-all, reputation or at war, then faction template (TC:Object:2663-2748). A template has group bits, friend and enemy masks, and up to four listed friends and enemies (WC:DB/Rec/FactionTemplateRec.h). Tables `FactionTemplate`, `Faction`. Reaction is **not symmetric**; may-attack checks both directions (Object:2943).
- May attack then asks: dead, visible, untargetable, immune flags, sanctuary. Player against player needs the target flagged, both free-for-all, or a duel (2857-2998). Between two units not controlled by players it is enough that *either* hates the other (WC:Unit_C:3158-3160, Object:2929-2930).
- The PvP flag lasts 5 min after the last cause (Player:20257-20272).
- **Duel:** 3 s countdown, 10 s to return when past 50 yd, ends at 1 health, then removes debuffs the opponents placed (Player:6899-7035; TC:Handlers/DuelHandler.cpp:39-43).
- The client runs nearly the same two functions for name colour, cursor and refusals (WC:Unit_C:2899-3040, 3105-3209).

**Ours:** `mayAttack` and `mayHelp` in `game/space.d` compare only sides and life, for client and server alike.

## 14. Level difference rules

Level difference is spread over about ten functions: melee miss, dodge, parry, glancing, crushing, critical (§6), spell hit (§7), armour by attacker level (§8), extra resistance of 5 per level for non-binary spells (TC:Unit:1764-1765), rating value (§3), creature daze chance (1499-1520).
A boss counts as target level + 3 (TC:Entities/Creature/Creature.cpp:2752-2763). AC exposes a few multipliers as server options (AC:Object:3577-3588).

| Player against creature | +0 | +1 | +2 | +3 |
|---|---|---|---|---|
| Melee special miss (TC:Unit:12090-12099) | 5% | 5.5% | 6% | 8% |
| Spell miss (TC:Object:2470-2560) | 4% | 5% | 6% | 17% |

**Ours:** none. Everybody is level 80, and only the +0 column is in `combat_rules`.

## Not checked

- Client: `RuneInfo.cpp` bodies, duel and corpse code, the level-colour threshold, the rest of the character sheet. Whether the decompilation matches the binary is unknown.
- TC: pet experience, talents and loading; vehicles; creature AI, evade and leash; battleground and arena death. `worldserver.conf` was not found, so defaults come from World.cpp.
- AC and CM: only the functions cited; not their threat modifiers, healing, pets, death and duels. VM and AN: hit, resistance, rage, threat switching (VM) and one strike function (AN).
- DM: only FORMULAS.md (first part) and the combat survey; RULES-AUDIT.md was only searched.
- No number was checked against retail logs or data files. The database and `.dbc` values were not opened.

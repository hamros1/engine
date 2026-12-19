# Audit 2: spells, auras and procs

## 0. How to read this

Paths are relative to each source root: TC, AC and CM/VM files sit under `src/server/game/` (TC, AC) or `src/game/` (CM, VM).
Short names: `Spell.cpp`, `SpellInfo.cpp`, `SpellMgr.cpp`, `SpellEffects.cpp`, `SpellHistory.cpp` are in `Spells/`; `SpellAuras.cpp` and
`SpellAuraEffects.cpp` in `Spells/Auras/`; `Unit.cpp`, `Player.cpp`, `Object.cpp` in `Entities/{Unit,Player,Object}/`.
WC files are under `Magic/MagicClient/` unless a folder is given. "Player rows" means 4,686 spells: class skill lines plus talent ranks.
Counts of data come from the real 3.3.5a `Spell.dbc` (49,839 rows). **[guess]** marks numbers the emulators chose without evidence in the code.

**The three facts that matter most**

1. The spell record is right, but the rules between records (stacking, procs, diminishing returns, chain distance, cone angle) are not in WoW's client data. Every emulator fills that gap with C++ or private tables. Ours must be tables from day one.
2. Effects are easy and few: 10 effect kinds cover 90% of player effect rows. Auras are the real work: 58 kinds for the same 90%.
3. A cast has two moments, launch and hit. GAMEPLAY.md section 4 has both but puts the rolls on the wrong side (compared with TC).

### Counts per emulator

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

- Six TC effects that look like stubs are area auras, handled by aura code (TC:SpellAuras.cpp:2650-2680), so TC really covers 139.
- "Used anywhere" is an upper estimate for auras: naming a kind is not the same as implementing it. Many auras have no apply handler because another formula reads them, which is correct design.
- Script counts cover what is in these checkouts. TC has only its `Spells` script folder here and VM has no script folder, so boss scripts are missing.

## 1. The spell record and its side tables

1. **How it works.** One row holds cost, timing, target limits, up to three effects, proc settings and family. Only 153 of 165 effects and
   292 of 317 auras occur in the data; players use 72 and 177. Scaling clamps caster level to the base and max level, subtracts the spell level and multiplies by the per-level value; then adds a die roll of 1..sides and combo point bonus, and last applies modifiers (TC:SpellInfo.cpp:433-520). Duration with combo points is `min + (max - min) * points / 5` (TC:Object.cpp:2303-2319).
2. **Client / server.** Both load the same row (WC:../../DB/Rec/SpellRec.h). The server adds private tables.
3. **Tables.** Server-only side tables loaded by TC: talent ranks, spell ranks, requirements, learned spells, target positions, stack groups and rules, procs, bonus coefficients, threat, pet auras, enchant procs, linked spells, areas (TC:SpellMgr.cpp:782-2321). Bonus coefficients and threat are data already; ranks are derived.
4. **Flaws.** Over 2,000 lines of C++ rewrite loaded rows (TC:SpellMgr.cpp:2929-5041); AC has 731 such calls. Further derived flags are computed in code (TC:SpellMgr.cpp:2562-2928). We own our rows, so a wrong row is fixed in the row.
5. **Port.** `game/spells`: `SpellDef`, `SpellEffectDef`. Partly covered; the missing fields are in section 22.
6. **Needs** store, `cook`. 7. **L** (the record is S, finding the right split is the work). 8. **Slice**: everything else reads it.

## 2. Cast pipeline and its checks

1. **Start** (TC:Spell.cpp:3103-3302): set explicit target; refuse if disabled or already casting; compute cost; run the check; compute cast time (after the check, 3211); refuse if moving; drop auras broken by casting; store the current cast; send start; start the global cooldown (3285); run instants at once (3297).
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

   **Range:** instants are not rechecked after the cast; a recheck allows 10% more, up to 3 yd (TC:Spell.cpp:6520-6624, Spell.h:73). Both units' reach is added (6602), plus 8/3 yd when both are running (6609). Players need the target in the front 180 degrees (6546).
   **Silence** blocks only spells whose prevention type is silence; spells may be flagged usable while stunned, feared or confused, or allowed because they remove that state (TC:Spell.cpp:6219-6343).
   **Cost:** flat plus percent of base mana or health, or of maximum for rage-like powers; then school additions, modifiers, percent auras multiplied one by one (TC:SpellInfo.cpp:3235-3335).
2. **Client** runs its own list in a different order, then sends (WC:Spell_C.cpp:8168-8546). It picks the buff rank that fits the target, stands up, dismounts or leaves a form by itself (WC:Spell_C.cpp:7627-7726). **Server** decides. It also refuses spells the player does not know and passives (TC:Handlers/SpellHandler.cpp:274-339).
3. **Tables.** The limits are row fields. Hardcoded: two spell ids in the stun check (TC:Spell.cpp:6243), potion rules, zone rules.
4. **Flaws.** One function of 1,000 lines mixes general rules with rules for one effect (TC:Spell.cpp:5160-6176). Client and server orders differ, so the error shown can differ. A failed movement check passes an error enum to a "did it succeed" boolean, so it finishes as a success (TC:Spell.cpp:3239, Spell.h:320).
5. **Port.** `game/cast`: `CastError checkCast(in World, in CastRequest, CheckPhase)`, a list of small pure functions in one fixed order, plus an optional `check` hook beside each effect handler. Client calls the **same** function. GAMEPLAY section 4 covers the steps but never lists the order, strict and relaxed phases, range tolerance or reach.
6. **Needs** units, factions, line of sight, inventory for reagents. 7. **L.** 8. **Slice** with rows 1-3, 5, 8, 9, 11; the others arrive with their systems.

## 3. Cast time, pushback, channels, autorepeat, next swing, queue

1. **Cast time:** modifiers first, then multiplied by cast speed; ranged shots use ranged speed and some get +500 ms (TC:Object.cpp:2415-2435, SpellInfo.cpp:3170-3185).
   **Pushback:** 500 ms per hit, at most twice, players only, never beyond the full cast time, reducible (TC:Spell.cpp:7226-7263, Spell.h:510-516).
   **Channels:** each hit removes 25% of the full duration, at most twice, and shortens the aura on the target too (TC:Spell.cpp:7265-7313). Haste shortens a channel only with a flag (TC:Object.cpp:2437-2458).
   **Slots:** a unit has four current casts: melee, generic, channel, autorepeat. A generic cast breaks a channel; a channel breaks a generic cast; both break a wand but not Auto Shot (TC:Unit.cpp:2968-3042). **Autorepeat** refires when the ranged timer is ready; moving stops a wand and pauses Auto Shot; a 500 ms delay follows (TC:Unit.cpp:2925-2966).
   **Next swing** waits in the melee slot and replaces the next main-hand attack (TC:Unit.cpp:2114).
   **Early casts.** Wrath could chain ordinary casts. Once local cooldowns allowed it, another request could go out during the current cast.
   The original server cutoff and replacement policy are unresolved. TC and CM reject conflicting counted casts on the paths checked.
   AC can queue by spell category with a 400 ms default. See [the build 12340 evidence and emulator comparison](spell-queue-335a.md).
   VM's shared interval for effects models 1.12 batching, a separate question (VM:Spells/Spell.cpp:829–864).
2. **Client** draws the bar and cancels on movement; **server** owns the timer.
3. **Data:** cast time, interrupt flags for cast, aura **and channel** (channel flags set on 118 player rows), 104 channelled, 42 next-swing and 2 autorepeat player rows.
4. **Flaws.** Auto Shot is tested by spell id 75 seven times in two functions (TC:Unit.cpp:2930-3018). A chef-hat id sits in the cast time formula (TC:Object.cpp:2433).
5. **Port.** `game/cast`: `Cast` with `CastSlot` {generic, channel, nextSwing, autoRepeat} and an optional queued request. Our game now has one current cast and one queued request per caster. The other cast slots remain future work. Flag "survives other casts" replaces id 75.
6. **Needs** sections 2 and 4, attack timers. 7. **M.** 8. **Slice** for cast, pushback, channel and queue (a fight feels bad without a queue); next swing and autorepeat **core**.

## 4. Cooldowns

1. **Global:** needs a start category. Modifiers apply, then haste, clamped to 1.0-1.5 s, only for category 133 with a 1.5 s base that is neither melee nor ranged (TC:Spell.cpp:8248-8317). Cancelling the cast cancels it (8304). Player rows: 1,642 at 1.5 s, 284 at 1.0 s, 5 at 0.5 s, 2,755 with none.
   **Spell and category:** separate timers, both changed by the cooldown modifier (TC:SpellHistory.cpp:269-350). **On event:** some start when an aura ends (284-289);
   20 player rows. **Potions** wait for the end of combat (170-181). **School lockout** blocks only silence-type spells of those schools (189-199, 506-556). An interrupt works only on a cast with the interrupt flag and silence prevention type (TC:SpellEffects.cpp:3329-3368).
2. **Client** predicts the global cooldown itself with the same formula (WC:Spell_C.cpp:6048-6087) and clears it on failure (6251). **Server** sends real cooldowns.
3. **Data:** all in the row. Hardcoded: category 133 and the clamp.
4. **Flaws.** Wall-clock time, a "one month" value that means infinite (TC:SpellHistory.cpp:286), and pointers from one map into another (387-388).
5. **Port.** `game/cooldowns`: `Cooldowns` with end ticks by spell, category and school, and an explicit "waiting for event" state. `CooldownCategoryDef` gets `hasteMin`, `hasteMax`, `sharedLockout`. GAMEPLAY has the times but **no global cooldown category** and only an `offGlobal` flag; categories 330, 1152 and others exist. Lockout and on-event are **missing**.
6. **Needs** ticks, modifiers. 7. **S.** 8. **Slice.**

## 5. Targeting

1. WoW's target numbers (97 in use, 44 by players) reduce to four choices (TC:SpellInfo.h:42-86): **from where** (caster, target, last, source point, destination point), **how** (direct, nearby, cone, area, chain, along a path), **what** (unit, object, item, corpse, point) and **which** (enemy, ally, party, raid, same class in raid, listed entry).
   - Order: explicit target first, then per effect target A then B; effects with equal settings share one list (TC:Spell.cpp:769-929, 789-827).
   - Area: candidates filtered, line of sight from the centre, then cut **at random** to the maximum count (1287-1370). Cone: fixed 90 degrees in TC (1246) **[guess]**.
   - Chain: jump 5 yd melee, 7.5 ranged, 10 magic, 12.5 chain heal; heals choose the largest health deficit, others the nearest (1947-2041). Each jump multiplies the amount (7813-7819).
   - Player area damage is capped at the total of 10 full targets (Spell.h:75, Spell.cpp:7802-7809).
   - Ground areas live on an object in the world that owns the aura (section 9).
2. **Client** validates the picked target, shows the ground cursor and casts on self automatically (WC:Spell_C.cpp:8147, 8466-8511). **Server** finds all others.
3. **Should be data:** cone angle, jump distance, choice rule, falloff, target cap. Emulators take conditions from a private table.
4. **Flaws.** Jump distances inferred from damage class (TC:Spell.cpp:1951-1970); cone radius falls back to spell range as a workaround (1249). CM uses a flat table of names with type, filter, shape and line-of-sight mode (CM:Spells/SpellTargets.cpp:33-), a better shape than a big switch.
5. **Port.** `game/targeting`: `struct TargetRule { TargetOrigin origin; TargetShape shape; TargetFilter filter; float radius, angle, jump; ubyte max; TargetPick pick; }`. GAMEPLAY's `Target targetA, targetB` is undefined and its `radius` and `chainTargets` are too little: **missing**. Do not copy the 97 ids. Sort candidates by unit id before any random cut (G5).
6. **Needs** spatial queries, factions, groups, collision. 7. **L.** 8. **Slice** (direct, area, cone, self), chain **core**, trajectory **later**.

## 6. Launch, travel and hit

1. Order in TC:
   1. **While choosing targets:** hit or miss is rolled (TC:Spell.cpp:2208) and travel time fixed as distance (at least 5 yd) / speed (2212-2226). A reflected spell returns after 1.5 times the delay, once (2231-2248).
   2. **At launch:** direct damage is computed, with area cap and chain falloff, and critical rolled (7766-7823).
   3. **At hit:** evade and immunity again for projectiles, diminishing returns and aura duration (2793-2920); amounts of all effects are added to one hit; armour and absorbs apply (2628); damage lands
      **before** the new aura's effects start, so a spell does not break its own control (2719-2732); then on-hit triggers (2735). Effects are the outer loop, targets the inner (3646-3658).
   4. Combo points are cleared and added at the end; a miss or dodge does not spend them (2688, 3829-3849).
   5. Vanish-like effects cancel harmful spells already in flight (2490).
   - **Hit chance:** 96% minus 1 per level up to 2 levels above; from 3 levels, 94 - (d - 2) * 11, or * 7 against players (TC:Object.cpp:2470-2562). Melee uses one roll over miss,
     resist, dodge, parry, block (TC:Unit.cpp:2421-2560). Order: immunity, then positive spells never miss, self, evade, reflect (TC:Object.cpp:2572-2619).
2. **Client** flies the missile from the go message and keeps an in-transit list (WC:Spell_C.cpp:4600-4653, 8940-9024). Impact is visual; damage arrives from the server.
3. **Data:** speed in the row (229 player rows). The hit formulas are C++ constants and belong in rule tables.
4. **Flaws.** Distance is measured once, so a moving target is hit when it was "due", called a hack in the comment (TC:Spell.cpp:2215). In-flight spells are live objects with pointers to units.
5. **Port.** `game/impact`: plain struct `PendingHit { castId, caster, spell, target or point, hitTick, outcome, amounts, critical }` in `World`, sorted by tick then id. GAMEPLAY **contradicts** this order: it rolls everything after arrival (step 6). Rolling at launch is needed so the client can show a miss in flight. The type itself is **missing**.
6. **Needs** combat formulas (other audit), targeting. 7. **M.** 8. **Slice.**

**Abilities start the auto attack.** In WoW the client does it: at the press for spells with AttributesEx 0x200 (Sinister Strike, Eviscerate, Rupture, Kidney
Shot, Kick), and when the server confirms for AttributesExB 0x100000 (Cheap Shot). Ours is one rule in `game/launch.d`, the flag `startsAttack`, at the launch for
all six. So a press that is refused starts no attack, where in WoW it does.

## 7. Spell effects

1. One handler function per effect kind, called for each phase (launch, launch per target, hit, hit per target); each handler returns early for the wrong phase (e.g. TC:SpellEffects.cpp:323, 708, 2996). Most used in player rows: apply aura 5,125; school damage 546; dummy 211; heal 163; summon 114; trigger spell 93; add combo points 91; weapon percent 90; normalised weapon 88; weapon flat 87.
   **Weapon effects combine:** a spell's several weapon rows are computed once, at the last of them (TC:SpellEffects.cpp:3008-3022).
2. **Client** only previews a few; **server** runs all.
3. **Data:** kind, amounts, misc. Attack power shares live partly in a bonus table, partly in code.
4. **Flaws.** The general damage handler contains Shield Slam, Victory Rush, Shockwave and Incinerate by family bit, icon and id (TC:SpellEffects.cpp:346-383); weapon damage has the same for seven classes (3030-3186); trigger spell has four ids (722-769).
5. **Port.** `game/effects`, one file per group. GAMEPLAY covers the dispatch. Corrections: declare the phase in the attribute, `@Effect(kind, Phase.hit)`; make `weaponDamage` one kind with flat, percent and normalised parts; add `scalesWith` (attack power, spell power, block value, target state) so the cases above become rows.
6. **Needs** sections 5-6. 7. **L** over time. 8. **Slice** 9 kinds; **core** adds dispel, summon, threat, power drain, knockback, charge, resurrect, leech, area aura; housing and other rare kinds **skip**.

## 8. Aura kinds

1. Four sorts: **stat** (read by a formula), **state** (stun, root, silence), **periodic**, and **rule changer** (modifiers, procs, immunity). Top player kinds: percent modifier 830, flat modifier 724, proc trigger 468, dummy 452, periodic damage 261, percent stat 123, damage done 121, damage taken 100, slow 90, periodic heal 84, weapon crit 74, healing percent 70, resistance 70, control duration 67.
2. **Client** shows icon, timer, stacks and reads modifiers; **server** computes the results.
3. **Data:** kind, misc, amount. 4. **Flaws.** Dummy auras are searched by family and icon number inside unrelated code, e.g. Rend and Tear in weapon damage (TC:SpellEffects.cpp:3122-3126).
5. **Port.** `game/auras/kinds`. Only 45% of player rows (2,111 of 4,686) can be built from the slice kinds in GAMEPLAY section 7. The cheapest gains are damage done and taken, crit chance, healing percent, attack and cast speed, percent stat, threat, dispel and periodic trigger: all "sum of a kind with a filter", so one generic query should serve them.
6. **Needs** stats. 7. **XL** for all, **M** for the slice. 8. **Slice** 14 plus the 8 above; the rest **core** or **later** by use count.

## 9. Application, ownership, area auras, ranks

1. An aura has one **owner** (a unit or a ground object) and an **application** on each unit it affects (TC:SpellAuras.cpp:300-423, 2607-2753). The owner holds caster, duration, charges and amounts. Party, raid, friend, enemy, pet and owner area auras refresh their list every 500 ms (625-759, SpellAuras.h:52). New targets are checked for immunity and stacking. A recast by the same caster refreshes: new amounts, +1 stack, full duration and charges (TC:Unit.cpp:3236-3296, SpellAuras.cpp:1023-1058). Time left is **not** carried over. Some auras may exist on only one target per caster (TC:Unit.cpp:3298-3333). Buff ranks drop to fit a low-level target (TC:Spell.cpp:3118-3140).
2. **Client** gets slot, id, level, stacks, duration. **Server** owns all.
3. **Data:** area effect kind and radius. 4. **Flaws.** 540 lines of per-spell side effects when an aura is added or removed (TC:SpellAuras.cpp:1260-1800).
5. **Port.** `game/auras`: `Aura` in a world list, with owner, and `AuraApplication { auraId, effectMask, sinceTick }` on units. GAMEPLAY's `Aura` sits on the unit, so paladin-style auras, totems and ground areas cannot be expressed: **contradiction**. Also need `onRemove` with a reason (expired, dispelled, cancelled, died, replaced): **missing**.
6. **Needs** targeting. 7. **L.** 8. **Slice** for the split and persistent areas; party auras **core**.

## 10. Stacking and exclusivity

1. TC decides pairwise (TC:SpellAuras.cpp:1826-1966): the same aura, passive ranks, "specific" classes such as one curse per caster, stack group rules, then default rules: different caster's periodics stack, ranks of one spell do not, everything else stacks. Group rules: exclusive, exclusive per caster, exclusive per effect, highest wins (TC:SpellMgr.cpp:403-482). "Highest" compares amount, then number of effects (TC:Unit.cpp:13750-13797). A cast of a weaker exclusive aura is refused before paying (TC:Spell.cpp:6126).
2. **Server** only. 3. **Data:** nothing in the client tables; private group tables. 4. **Flaws.** Specific classes are hardcoded by family and icon (TC:SpellInfo.cpp:1408-1458). CM decides mostly from a switch per aura kind, with comments that call it a hack and two buffs by id (CM:Spells/SpellStacking.cpp:122-367). **The two emulators disagree in method**, and neither has proof.
5. **Port.** Tables `stack_groups { id, rule, perCaster }` and `spell_stack_groups { spell, group }`; `cook` lists any two spells with the same stat aura and no group. GAMEPLAY is **missing** it: "a list of auras" says nothing on when the second one replaces the first.
6. **Needs** ranks (a `ranks` chain, also for talents). 7. **M.** 8. **Slice** (two slows and two shields show it at once).

## 11. Periodic effects

1. Ticks = duration / period, rounded down, plus one if flagged to tick at once (TC:SpellAuraEffects.cpp:538-549). **No partial tick exists in 3.3.5.** Late ticks are caught up in a loop (813-839). Caster bonuses are **snapshotted** on apply or refresh (504-520); critical chance too (843). The target's side (taken bonuses, armour, absorb) and the critical roll are done each tick (5095-5121). Ground areas compute and roll per tick (5051-5068). Haste shortens the period only with a flag or a special aura, and shortens the duration as well, so the tick count stays the same (563-635). Ignite-style auras add the unpaid remainder of the old one (522-531). The first stack resets the tick timer; extra stacks keep it (TC:Spell.cpp:2936).
2. **Client** shows numbers sent by the server. 3. **Data:** period, flags. 4. **Flaws.** Control breaking on damage uses 10% of maximum health in code (TC:SpellAuraEffects.cpp:468-495) **[guess]**.
5. **Port.** `game/auras/periodic`: `PeriodicState { nextTick, periodTicks, done, total, snapshot }`. GAMEPLAY stores an amount, which implies snapshot, but **does not say** so, nor what refresh does. Choose and write it down.
6. **Needs** modifiers. 7. **M.** 8. **Slice.**

## 12. Dispel, steal, immunity, mechanics

1. **Dispel:** the amount is the number of tries; each picks a random removable aura, rolls its resistance, and removes one stack or charge (TC:SpellEffects.cpp:2269-2360). The comment says the level part of the chance is missing (TC:SpellAuras.cpp:1172-1190) **[guess]**.
   **Steal** takes stealable magic buffs (4895-4999).
   **Immunity** is tested in order: spell, "ignores immunity" flag, dispel type, mechanic, every effect, school. A multi-school spell is blocked only if **all** its schools are (TC:Unit.cpp:7631-7809). Tested at target choice, at hit and on area refresh.
   **Mechanic** belongs to the spell or to one effect; 175 player rows have an effect mechanic that differs from the spell's.
2. **Server.** Client prevents useless dispels only through its error text. 3. **Data:** dispel type, mechanic; creature immunities from private tables.
4. **Flaws.** Corrections to immunities are code (TC:SpellMgr.cpp:5074-). 5. **Port.** `game/immunity`, derived from auras as GAMEPLAY wants. **Missing:** mechanic on `SpellEffectDef`, kind `dispel`, `immunity` auras, partial immunity per effect.
6. **Needs** auras. 7. **M.** 8. **Core**, but mechanic on the effect belongs in the first record.

## 13. Diminishing returns

1. Per target and group: 100%, 50%, 25%, immune. It resets 15 s after the last aura of the group **ended** (TC:Unit.cpp:8774-8855). Stuns and taunts count on everyone, most others only on players (TC:SpellInfo.cpp:2442-2459). Triggered stuns and roots form own groups (2431-2435). Against players control is limited to 10 s, with exceptions of 6, 12, 40 and 120 (2472-2546). Taunt goes 65, 42, 27, 0%, only on flagged creatures (TC:Unit.cpp:8821-8836).
2. **Server** only. 3. **Data:** nothing in the client. 4. **Flaws.** The group is computed from family bits, icon and visual ids in 300 lines (TC:SpellInfo.cpp:2250-2560).
5. **Port.** `diminishing_groups { id, appliesTo, steps[], resetMs, pvpMaxMs }` and a group reference on the spell **or** effect. GAMEPLAY mentions it in one comment on `mechanic`; the mechanic alone is too coarse: **missing**.
6. **Needs** mechanics. 7. **S.** 8. **Core**; slice if 3v5 has stuns, which it does. I recommend slice.

## 14. Procs

1. A combat event carries: who, what kind, school, spell family, spell type (damage, heal, other), phase (cast, hit, finish) and result (critical, dodge, absorb ...). TC's `spell_proc` table filters on all of them, plus procs per minute, chance, cooldown, charges and disabled effects (TC:SpellMgr.cpp:501-565, 1487-1490). Order: not by itself; not from a triggered spell unless flagged; charges; cooldown; filter; conditions; script; equipment; **then** the roll (TC:SpellAuras.cpp:2003-2123). Charge and cooldown are taken **before** the result runs (1983-2001). All auras of the actor roll first, then run, then the target's (TC:Unit.cpp:10166-10230). Procs per minute turn into a chance from weapon speed: `speed in s * ppm / 60` (8110-8122).
   **Breaking control on damage is also a proc** (TC:SpellAuraEffects.cpp:937-958).
2. **Server** only; the client sees the new aura. 3. **Data:** the client row has events, chance and charges only. 785 player rows use events, 117 charges.
4. **Flaws.** Defaults come from an aura list in code (TC:SpellMgr.cpp:1631-1840). Order follows the aura map, so it is by accident. Reactive states are per class (TC:Unit.cpp:10085-10131). CM spends 2,000 lines on one switch for dummy procs (CM:Spells/UnitAuraProcHandler.cpp:1000-2997).
5. **Port.** `game/procs` and table `spell_procs { spell, events, schools, family, mask, spellType, phase, result, chance, perMinute, cooldownMs, charges, flags }`. GAMEPLAY's three fields cover a fraction: **missing** cooldown, per minute, result and family filter, phase. Write down the order (aura id) and a depth limit.
6. **Needs** modifiers (chance can be modified), events. 7. **L.** 8. **Slice** with the full table, since five talents per class already need "on critical".

## 15. Modifiers and families

1. A modifier names an operation and a family mask. Real data uses 29 operations. Top: damage 361, cost 304, cooldown 249, all effects 191, periodic damage 182, crit 170, cast time 156, duration 133, effect 1 109, effect 2 108.
   **Formula.** The client: all flats are added, then all percents as one sum, floored at 0 (WC:Spell_C.cpp:1177-1225). CM is the same (CM:Entities/Player.h:3091-3145). TC too, with special cases (TC:Player.cpp:20809-20872). VM is also the same, written differently (VM:Objects/Player.cpp:22518-22567). **AC disagrees:** it multiplies percents for damage and periodic damage, and adds the flat part after the percent except for cast time, duration and cost (AC:Entities/Player/Player.cpp:10176-10255).
   **Match.** The client wants equal families and a shared bit (WC:Spell_C.cpp:3392-3406). TC also lets family 0 match all, and an empty mask match the whole family (TC:SpellInfo.cpp:1323-1335). With several charged modifiers TC uses only the one with the highest priority. A 100% cut never makes a cast of 10 s or more instant (TC:Player.cpp:20827; CM:Entities/Player.h:3111).
2. **Client** keeps its own table for tooltips, costs and the predicted cooldown; the server sends changes per family bit (TC:Player.cpp:20882-20905).
3. **Data:** misc = operation, class mask. Families 15, up to 85 bits used in one, so the mask needs at least 96 bits.
4. **Flaws.** Special cases by spell (TC:Player.cpp:20830-20838); charges are handled by a side list on the player.
5. **Port.** `game/modifiers`: `int modified(in Unit, in SpellDef, SpellProperty, int base, ref Consumed)`. GAMEPLAY's test is right for the client. **Missing:** the formula, empty mask rule, charge use, 10 s rule, "ignores modifiers" flag, and that creatures may have them. Use fixed-point rounding in one place.
6. **Needs** auras. 7. **M.** 8. **Slice**: talents are nothing but this.

## 16. Talents, glyphs, forms

1. **Talent:** a rank is a spell; a new rank removes the other (TC:Player.cpp:2895-2952); passives are cast on self. **Glyph:** slot with level (15, 15, 50, 30, 70, 80) and kind; removes the old spell and casts the new (TC:SpellEffects.cpp:3761-3819).
   **Form:** an aura that removes other forms, changes the power bar and model, adds helper passives, casts all known passives that need this form, and gives temporary spells from the form row (TC:SpellAuraEffects.cpp:1639-1903, 1161-1200).
2. **Client** shows trees and the form bar; it leaves a form by itself when the spell needs that (WC:Spell_C.cpp:7685-7712). 3. **Data:** `Talent`, `GlyphProperties`, `SpellShapeshiftForm`.
4. **Flaws.** Form helper spells, power type and rage kept on stance change are in switches (TC:SpellAuraEffects.cpp:1090-1159, 1650-1694, 1812-1857); glyph slot levels are too (TC:SpellEffects.cpp:3775-3783).
5. **Port.** `forms { id, power, model, flags, presetSpells, passiveSpells, startPower, keptPower }`. GAMEPLAY's talents are right. **Missing:** `formsExcluded` (332 player rows use it), form passives, glyphs (not mentioned at all), talent tier points and reset rules.
6. **Needs** class tables. 7. **M.** 8. Talents and stealth form **slice**, stances **core**, glyphs **later** (no new mechanics).

## 17. Item and enchant spells

1. **On hit:** after a hit that dealt damage or was absorbed, each weapon spell and each combat enchant rolls its chance, or procs per minute by weapon speed (TC:Player.cpp:7661-7824). **On equip:** passive cast with the item as source, removed by item (13489-13524). An enchant may instead add stats, damage or resistance (13475-13600).
   **On use:** normal cast with item cooldown and charges; not followed further.
2. **Client** casts on-use items. **Server** the rest. 3. **Data:** `SpellItemEnchantment`; enchant proc table is private (TC:SpellMgr.cpp:2045-).
4. **Flaws.** A second proc system beside auras, with Shiv by id (TC:Player.cpp:7799-7801).
5. **Port.** Item effects create a hidden aura whose source is the item and use section 14. C6 already says this; `Aura` needs `sourceItem`: **missing**.
6. **Needs** inventory. 7. **S** after procs. 8. **Core** (items wait in the slice).

## 18. Corrections and scripts

1. TC runs hooks around cast, launch, hit, aura apply, periodic, absorb and proc. Use in its spell scripts: effect proc 204, effect hit target 165, **compute amount 102**, check proc 98, after remove 52, after apply 46, periodic 39, effect hit 34, check cast 32, **choose area targets 31**, absorb 14. So scripts are needed mostly for (a) when and what a proc does, (b) an amount that depends on something, (c) a custom hit, (d) picking targets. By file: item 121, generic 126, druid 53, shaman 51, dk 62, paladin 48, pet 44, hunter 37, warlock 35, priest 34, mage 33, rogue 30, warrior 29.
2. **Server** only. 3. **Data:** binding of id to script name. 4. **Flaws.** The order "database, corrections, script, hardcoded switch" gives four places for one spell; TC itself marks switches "move to spell scripts" (TC:SpellEffects.cpp:716).
5. **Port.** GAMEPLAY's four hooks are too few. Add `onAmount`, `onTargets`, `onApply`, `onRemove(reason)`, `onAbsorb`, and split `onProc` into check and run. No corrections layer at all. The "13 to 20%" ceiling counts markers; one script can serve many ranks, so also report the plain number of scripts.
6. **Needs** all above. 7. **S** for hooks. 8. **Core**; the slice has none, but reserve the points.

## 19. Client prediction and visuals

1. On a key press the client starts the cast animation and the global cooldown **before** the server answers (WC:Spell_C.cpp:7855-7865). The server's start message gives the real cast time and the bar (919-972). A failure reverts them by cast number (6251, 4574).
   **Visual** row: kits for precast, cast, impact, state, channel and persistent area, plus missile model, path, attachment and sound (WC:../../DB/Rec/SpellVisualRec.h). A **kit** row: animation, effects per body part, sound, camera shake, colour processing (WC:../../DB/Rec/SpellVisualKitRec.h). Missiles have motion scripts, ground following and bounce (WC:../../Object/ObjectClient/Missile_C.cpp:344-455, 759, 1490).
2. Split as above. 3. **Data:** all visual. 4. **Flaws.** Server code uses visual and icon ids as rules: 52 places in TC, 111 in VM. Never do it; our `game` must not see the row.
5. **Port.** `client/prediction`: `PredictedCast { requestId, spell, startTick }`, ended by a typed server answer (accepted with ticks, or rejected with `CastError`). `client/spellvisuals` reads events. GAMEPLAY's "client runs step 1 to grey out buttons" is **too little**: no predicted cooldown or bar, no rollback rule. It does not break U4 as long as `client` calls `game`'s check and the UI shows the result.
6. **Needs** protocol with request ids. 7. **M** prediction, **L** visuals. 8. Prediction **slice**; visuals **core**.

## 20. Older lineage check

AN is the same design with everything in three files (Spell.cpp 3,834 lines, SpellEffects.cpp 4,067, SpellAuras.cpp 6,431) and about 350 lines with literal ids in switches. I only measured it; it adds nothing to the port.

## 21. Suggested build order

1. Record with all slice fields, loader and checks. 2. Cast with slots, cooldowns, prediction. 3. Targeting rule and `PendingHit`. 4. Auras with owner and application, periodic, stack groups. 5. Modifiers, then procs (talents work now). 6. Mechanics, diminishing returns, immunity, dispel. 7. Forms, items, scripts.

## 22. Mistakes and gaps in GAMEPLAY.md

**Contradictions**

| # | GAMEPLAY says | Real behaviour | Change |
|---|---|---|---|
| 1 | Roll every result after the projectile arrives (4.6) | Hit at target choice, critical and damage at launch; immunity, duration, absorb at hit | Split step 6 in two |
| 2 | Pay and start cooldowns before choosing targets (4.3, 4.4) | Targets first (TC:Spell.cpp:3507), then pay (3549, 3560) | Swap, so "no target" costs nothing |
| 3 | An aura lives in a list on the unit (3) | Owner plus one application per affected unit | Two types |
| 4 | One current cast per unit (3) | Four slots | `CastSlot` |
| 5 | "Enough kinds for every Real row" and talents with "on critical" (7) | Its proc fields cannot say "critical only" or "this family only" | `spell_procs` table |

**SpellDef, field by field**

| Field now | Problem or missing part (player rows that use it) |
|---|---|
| `mechanic` | Also needed per effect (226) |
| `cost`, `costPercent` | Say percent of what; add cost per second (9), reagents (171), runes later (98) |
| `globalCooldownMs` | Needs a category (2,002) |
| `rangeMin/Max` | WoW has a separate range for friends; say whether reach is added |
| `durationMs`, `durationMaxMs` | Fine. Duration per level exists but is rare; not counted |
| `maxStacks` | No stacking rule or rank chain |
| `castBreaks`, `auraBreaks` | Add `channelBreaks` (118) |
| `forms` | Add `formsExcluded` (332) |
| `procOn`, `procChance`, `procCharges` | Move to `spell_procs` |
| `family`, `familyMask` | At least 96 bits; define the empty mask |
| `flags` | Player rows use 182 different attribute bits, so group them (cast, target, aura, combat), not one enum |
| absent | Spell, base and max level (2,822 / 2,288 / 1,041). `perLevel` cannot work without them |
| absent | Defence type: magic, melee, ranged (2,043); prevention type: silence, pacify (2,082). Silence and interrupts cannot work without it |
| absent | Required weapon or armour class (463) |
| absent | Caster and target aura states and required or forbidden auras (about 100 together): Execute, Overpower, Forbearance |
| absent | Target creature type (68), maximum targets (10), facing (751) |
| absent | Modifier priority (1,262 rows set it), for charged modifiers |
| absent | Icon, description, rank text: belong in a `client` table |

**SpellEffectDef, field by field**

| Field now | Problem |
|---|---|
| `targetA`, `targetB`, `radius`, `chainTargets` | Replace by `TargetRule`: angle, jump distance, falloff (18 rows), pick rule |
| `base`, `dieSides` | Keep negative dice in mind (TC:SpellInfo.cpp:458-470) or store minimum and maximum, which is clearer |
| `coefficient` | Only one; needs spell power **and** attack power shares |
| `periodMs` | Say snapshot, haste, tick on apply |
| `misc`, `miscB` | Untyped. Generate a named view per kind so a handler never reads raw `misc` |
| `order` | Needs the rule that weapon effects combine |
| absent | Mechanic (226), value multiplier for leech and drain (162), created item (163) |

**Other gaps**

1. No tables for stack groups, diminishing returns, procs, reagents, glyphs, or form passives.
2. Modifier formula and rounding are not stated, and AC differs from the client and the other emulators.
3. No dispel, immunity, damage percent, crit or speed kinds in the slice. 45% of player rows can be built; the claim on "Real rows" may still hold but that set is small.
4. "`cook` refuses a kind with no handler" is right, but stat auras have no handler by design; they need a declared reader instead.
5. Scripts cannot compute an amount or filter targets.
6. The † on "triggered spells do not proc" can go: confirmed (TC:SpellAuras.cpp:2018), with a flag and for auto attacks.
7. Rule C7 ("no kind for one spell") is stricter than WoW's own data; keep it, but count uses before refusing a kind.

## 23. Open decisions for the user

| # | Question | Recommendation |
|---|---|---|
| 1 | Roll at launch (WoW) or at arrival | Launch for hit, critical and amount; arrival for immunity and absorb |
| 2 | Periodic amounts snapshot or live | Snapshot. Predictable and cheap; live values need recomputing on every change |
| 3 | Refresh: lose or carry the remaining time | WoW 3.3.5 loses it. Carrying the pending tick is kinder; choose before content |
| 4 | Spell queue window | Our choice is 400 ms in `data/tuning`. See [the timing evidence](spell-queue-335a.md) |
| 5 | Modifier percents: one sum or multiplied | One sum, as the client, TC, CM and VM do; balance stays predictable |
| 6 | Default for two auras of the same stat | Highest wins within a group, other spells stack; `cook` warns if undeclared |
| 7 | Ranks or scaling by level | Scaling by level; ranks only for talents. Saves most of the rank rules |
| 8 | Diminishing returns steps and scope | 100/50/25/0 and 15 s, players and stuns first |
| 9 | Random cut or nearest for capped areas | Random as TC, from the seeded generator, or nearest if easier to read |
| 10 | Combo points on target or caster | Caster, which is simpler to read; WotLK ties them to one target |
| 11 | Procs per minute at all | Yes for weapon effects, with an internal cooldown everywhere else |

## 24. Not checked

- On-use item casts, reagents consumption details, trade-window casts, vehicle spells, totems and summons (other audits).
- Retail behaviour: no client or server was run. Where only emulators agree, they may share an ancestor and an error.
- CM and VM cast pipelines and AC's aura code were sampled, not read in full. AN was measured only. VM scripts and boss scripts are not in the checkouts.
- The number of aura kinds that truly work per emulator; section 0 gives bounds, not proof.
- `docs/wotlk-survey/` in the user's D server was only skimmed; no claim here depends on it.
- The hit, duration and coefficient formulas were read in TC only, not compared with AC or CM line by line.

# Audit 4: creatures, AI, quests and loot
How WoW 3.3.5a's creature, quest and loot systems work in four emulators and the client, and how our D engine should build them.
References: `TC:` TrinityCore, `AC:` AzerothCore, `CM:` CMaNGOS, `VM:` vMangos, `AN:` Antrix, `DM:` dmangos docs, `WC:` the decompiled client.
Shortened roots: `TCg/` = `TC:src/server/game/`, `ACg/` = `AC:src/server/game/`, `CMg/` = `CM:src/game/`. A file without a root is TC's; a bare `:123` repeats the last file named.
The client has none of these server rules, so every server number below is an emulator's, and often a guess. Guesses are marked.
Priorities: **slice** = first playable PvE fight, **core** = needed for a real game, **later**, **skip**.

## 1. Summary
| # | System | Size | Priority | GAMEPLAY.md today |
|---|---|---|---|---|
| 2 | Creature record, level, rank, difficulty | M | slice (difficulty: core) | One table row, no record |
| 3 | Spawns, respawn, groups, pools, formations | L | slice (groups, pools: core) | One table row |
| 4 | Aggro, leash, evade, assist, flee, movement | L | slice (flee, waypoints: core) | Missing |
| 5 | Data-driven behaviour | L | slice (abilities), core (rules) | One word: "AI" |
| 6 | Boss scripts, encounters, instance state | L | core | **Contradicts itself** |
| 7 | Conditions | M | core | Missing |
| 8 | Gossip, vendors, trainers, services | M | core | Missing, and `class_spells` assumes trainers |
| 9 | Quests | XL | core | Missing |
| 10 | Loot | L | core | Missing |
| 11 | Experience from kills | S | core | Missing |
| 12 | Game events | M | later | Missing |
| 13 | Creature text and emotes | S | core | Missing |

Three findings matter most:
1. **The emulators do not have one AI language, they have about four each** counting C++, mostly with untyped numbered parameters. That is the main thing not to copy (section 5).
2. **The same thing is stored several ways.** "These creatures belong together" is four or five tables in TC, three in CM. Loot is twelve tables. Conditions exist twice.
3. **Boss fights are a large body of code.** CM has 263 `boss_*.cpp` files, about 100,000 lines. GAMEPLAY.md has no place for such code.

## 2. Creature record, level, rank and difficulty
- One template row holds identity, four models, level range, faction, NPC flags, speeds, rank, class, type, family, loot ids, spells, gold, AI name, multipliers, immunities and script (`TCg/Entities/Creature/CreatureData.h:293-388`).
- Level is a uniform roll between minimum and maximum (`TCg/Entities/Creature/Creature.cpp:1426-1435`).
- Base health, mana, armor and damage come from a table by level and one of four creature classes. The template multiplies them: health = round(base × health multiplier), at least 1 (`CreatureData.h:393-429`). Damage rolls from base to base × 1.5 (`Creature.cpp:1474-1475`).
- **Rank does not make a creature strong.** It selects server config rates, all 1.0 by default (`Creature.cpp:1493-1510`, `TCg/World/World.cpp:584-597`). The elite strength is in each row's multipliers. Rank still decides corpse time, experience, the portrait frame and boss level.
- A world boss counts as its target's level + 3 (`Creature.cpp:2752-2763`, `World.cpp:1153`).
- Each harder difficulty is a **separate full template**, linked by id, falling back to the easier one when missing (`CreatureData.h:296`, `Creature.cpp:448-462`).
- **Client and server.** The server decides everything. The client asks for a template by id and caches name, type and rank; unit fields carry level and health.
- **Hardcoded, should be data:** the damage spread of 1.5, the boss level offset, the skinning skill chosen from type flags (`CreatureData.h:360-370`).
### Flaws to avoid
- One 60-column row mixing identity, combat, loot, AI and bit flags (`flags_extra`, `CreatureData.h:350`).
- Difficulty as a copied row. A name or immunity fixed in one copy stays wrong in the others.
### Port plan
- `game.creatures`: `CreatureDef`, `CreatureLevelDef` (archetype × level: health, power, armor, damage, spell power), `CreatureRankDef` (default multipliers, corpse time, experience rate, level offset), `CreatureDifficultyDef` (creature, difficulty, **only the fields that change**).
- Put the rank multiplier in the rank row, so "elite" means something. A creature may still override it.
- Looks live in `creature_visuals`, read by `client` only, as `spell_visuals` are.
- **GAMEPLAY.md:** missing. `class_levels` cannot serve creatures: its key is a player class and it holds player stats.
- Depends on: stats, factions, spells. **Size M. Slice**, since nothing else here works without it. Difficulty rows are core.

## 3. Spawns, respawn, groups, pools and formations
- On death the server sets corpse removal = now + corpse delay and respawn = now + respawn delay (`Creature.cpp:1971-2025`). NPC services stop at once (`:2005`).
- A looted corpse stays for corpse delay × a looted rate (`Creature.cpp:2729-2750`). A skinned corpse goes at the next update (`:2744-2745`).
- **Emulators disagree on corpse time.** They are configuration defaults, not measurements:

| | Normal | Rare | Elite | Rare elite | World boss | Looted rate |
|---|---|---|---|---|---|---|
| TC (`World.cpp:1197-1201, 622`), AC (`ACg/World/WorldConfig.cpp:440-444, 163`) | 60 s | 300 | 300 | 300 | 3600 | 0.5 |
| CM (`CMg/World/World.cpp:729-733, 484`) | 300 s | 900 | 600 | 1200 | 3600 | 0.0 |
| VM (`VM:src/game/World.cpp:765-769`) | 300 s | 900 | 600 | 1200 | 3600 | not checked |

- **Dynamic respawn** shortens the delay as a zone fills: delay × rate / players, with a floor (`TCg/Maps/Map.cpp:3312-3354`). Off by default (`World.cpp:1365`).
- **Pools** keep N of M members alive. Members with an explicit chance share one roll, then the rest are picked evenly (`TCg/Pools/PoolMgr.cpp:243-290`). Pools nest.
- **Formations** give members a distance and angle from a leader, and shared aggro (`TCg/Entities/Creature/CreatureGroups.cpp:96-172, 226-260`). The leader waits for members still fighting or returning (`:298-310`).
- **CM's spawn group is the best model.** One group has weighted members with minimum and maximum, a live limit, a condition, a respawn override, shared aggro, evade and respawn, seven formation shapes, and links to other groups (`CMg/Maps/SpawnGroupDefines.h:36-156`).
- **Client and server.** Server only. The client sees objects appear and vanish.
- **Data tables.** TC uses `spawn_group`, `pool_*`, `creature_formations`, `linked_respawn`, `instance_spawn_groups` and `creature_summon_groups` (`TC:sql/base/dev/world_database.sql:3161, 2489, 442, 1843, 1536, 601`). CM adds `creature_linking` with about 18 flags (`CMg/Entities/CreatureLinkingMgr.h:46-82`) next to groups that do the same.
### Flaws to avoid
- Two respawn systems side by side behind a "compatibility mode" flag (`Creature.cpp:1984-1997, 2138-2179`).
- Pool state is one global, not one per map copy (`TCg/Pools/PoolMgr.h:145`). It cannot work with our many copies of an area.
- "A dungeon boss with respawn 0 never returns" is a special case, marked a hack (`Creature.cpp:1986-1987`).
- A formation dissolves when the leader dies (`:2014-2015`).
### Port plan
- `game.spawns`: `SpawnPointDef` (map marker, creature, movement, path), `SpawnGroupDef` (live count, respawn range, condition, shared aggro/evade/respawn, formation, `manual`), `SpawnGroupMemberDef` (point or creature, weight, min, max), `FormationSlotDef`.
- One system only. A single spawn is a group of one. Pool, formation, linking and boss-add lists are all groups.
- State is per area instance and uses the tick and the area's random source (rule G5). Respawn timers survive an area restart only if we choose to save them (open decision 6).
- **GAMEPLAY.md:** one table row. It does not say spawn state is per copy, which SERVER.md needs.
- Depends on: maps with named markers, conditions. **Size L.** Single spawns with respawn are **slice**; groups are **core**; dynamic respawn is **later**, once we have crowds to measure.

## 4. Aggro, leash, evade, assist, flee and movement
### Aggro
- Radius is 20 yards at equal level, 1 yard more or less per level of difference, between 5 and 45 (`Creature.cpp:1929-1969`). The comment cites a wiki. AC starts from a per-creature range and says it lacks 3.3.5a data (`ACg/Entities/Creature/Creature.cpp:3369-3412`). DM traced the same numbers to the wiki (`DM:FORMULAS.md` "Aggro radius").
- A creature attacks when it is aggressive, not engaged, and the target is in radius and in sight (`TCg/AI/CreatureAI.cpp:117-124`, `CMg/AI/BaseAI/UnitAI.cpp:70-104, 548-573`).
- A stealthed player close by makes it turn and look for 5 seconds first (`CreatureAI.cpp:136-155`).
### Leash: no two emulators agree
| Source | Rule |
|---|---|
| TC `Creature.cpp:2467-2516` | Outdoors: distance from **home**, within visibility range. No limit while recently damaged. In dungeons: none |
| AC `ACg/Entities/Creature/Creature.cpp:2757-2783`, `WorldConfig.cpp:398` | A timer extended by combat and shared with helpers, then 30 yards |
| CM `CMg/Combat/CombatManager.cpp:32-53, 84-124` | 15 s timer reset by hits and heals; then evade if the target is over 30 yd from where it was last reset. Optional hard radius |
| VM `VM:src/game/Objects/Creature.cpp:2811, 992, 1039` | 12 s after the last extension; hard range; 24 s if unreachable |
| DM `DM:FORMULAS.md` "Leash" | Measured by players on Classic Era, not 3.3.5: 11 s at levels 1-29 rising to 15 s at 50-60, restarted by damage |

The timer model has the only measurement behind it, and it lets players fight a moving battle.

- **Evade.** Order: drop auras, stop combat and casts, restore default auras, clear loot rights, reset cooldowns, mark evading, walk home, then reset the AI (`CreatureAI.cpp:214-238, 294-319`). An evading creature ignores attacks. Health returns by a third of maximum every 2 seconds (`Creature.cpp:939-972`, `CreatureData.h:283`); the rate is unsourced.
- **Assist.** Once per fight, after 1.5 s (AC 2 s), friends within 10 yards join (`Creature.cpp:2314-2342`, `World.cpp:1149`, `ACg/World/WorldConfig.cpp:400-402`). CM uses 5 yards (`CMg/World/World.cpp:499`) or a per-creature radius (`CMg/Entities/Creature.cpp:2390-2393`). A helper must be aggressive, alive, idle, unowned and of the same faction (`Creature.cpp:2366-2410`).
- **Flee.** The creature looks for a friend within 30 yards, runs to it and calls it, or runs away for 7 seconds, 10 in CM (`Creature.cpp:974-998`, `CMg/World/World.cpp:701`). The health threshold is data or script, not core.
### Movement
- Wander: 2 to 10 hops, then 4 to 10 s rest, to visible and reachable points in a radius (`TCg/Movement/MovementGenerators/RandomMovementGenerator.cpp:74-186`).
- Waypoints: node, delay, optional event with a chance, repeat or stop (`WaypointMovementGenerator.cpp:133-321`). "Home" moves along the path, so evade returns to where the creature left it (`:173-174`).
- **Client and server.** The server decides movement and sends paths. The client interpolates and plays the alert sound.
- **Hardcoded, should be data:** every number above, per creature or in one `ai_tuning` row. CM scripts hold boss leash coordinates in code (`CMg/AI/ScriptDevAI/scripts/eastern_kingdoms/blackwing_lair/boss_broodlord_lashlayer.cpp:56`, `.../karazhan/boss_moroes.cpp:92`).
- **Flaws to avoid:** AC has two different aggro functions (`ACg/Entities/Creature/Creature.cpp:3369, 3562`). AN puts everything in one 2,984-line AI file with fixed radii and flee fields (`AN:AIInterface.cpp:613-617, 739-740, 1417`).
### Port plan
- `game.ai`: an `Engagement` struct with a closed state enum: `idle, alerted, fighting, fleeing, returning, dead`. One function changes the state and emits the event. `game.movement`: one `MoveOrder` sum type: hold, wander, path, follow, chase, flee, return, charge.
- Data: `detectionRange`, `assistRadius`, `pursuitSeconds`, `leashRadius`, optional `boundary` volume from the map, `fleeAtHealth`, `reaction`.
- **GAMEPLAY.md:** "threat list" in `Unit` and nothing else. No aggro, leash, evade or movement.
- Depends on: threat and combat (another audit), pathfinding, collision. **Size L. Slice**: aggro, chase, pursuit timer, evade, assist. Flee, waypoints and stealth alert are **core**.

## 5. Data-driven behaviour
| | SmartAI, TC | SmartAI, AC | EventAI, CM | DB scripts, CM | Spell lists, CM |
|---|---|---|---|---|---|
| Purpose | Reactions, for units and objects | Same | Reactions | Timed scenes | What to cast |
| Events | 91 ids | about 93 | 43 | 10 triggers | none: an evaluation tick |
| Actions | 159 ids, about 13 reserved | about 180 | 66, up to 3 a row | 59 | cast |
| Targets | 31 | about 37 | 19 | search for a "buddy" | own table |
| Phases | 12, bit mask | 12 | 32 | none | none |
| Engine code | 7,200 lines | 9,500 lines | 3,300 lines | 3,500 lines | about 160 lines |
| Where | `TCg/AI/SmartScripts/SmartScriptMgr.h:101, 454, 1222` | `ACg/AI/SmartScripts/SmartScriptMgr.h:97, 540, 1548` | `CMg/AI/EventAI/CreatureEventAI.h:40, 89, 161` | `CMg/DBScripts/ScriptMgr.h:36`, `ScriptMgrDefines.h:25-38` | `CMg/AI/BaseAI/UnitAI.cpp:1242-1349` |

Counts are enum ids read from the headers. Several ids are obsolete or not for 3.3.5a.

- **Strengths.** Designers work without a compiler. SmartAI covers nearly any simple creature. EventAI retries an action whose cast failed (`CMg/AI/EventAI/CreatureEventAI.cpp:637-702`).
- **CM's spell lists are the best piece.** Every 1.2 s the creature filters its list by condition, cooldown and valid target, then chooses by weight or by order, and tries the next one if the cast fails (`UnitAI.cpp:1242-1349`). Each row has first-use and repeat ranges (`CMg/Entities/CreatureSpellList.h:26-92`). That separates *what to cast* from *what happens*.
### Weaknesses, none of which we should copy
- **Untyped parameters.** Six action numbers whose meaning depends on the action id (`TCg/AI/SmartScripts/SmartScript.cpp:2363-2393`). A wrong number is a silent bug.
- **No natural size limit.** Ids were added until SmartAI became a poor programming language, with links, timers, stored targets, counters and nested lists. It has a warning for runaway nested events (`SmartScript.cpp:238`).
- **The forks diverged.** The same id means different actions in TC and AC, such as 46 and 60. Data cannot move between them.
- **Overlap.** TC still has `event_scripts` and `waypoint_scripts` beside SmartAI (`world_database.sql:870, 3931`). CM has three languages plus C++.
### Recommendation: three layers, no Lua, no SmartAI
**Layer 1: fields and an ability list.** Covers most creatures. No logic is written.

```d
@Table("creature_abilities") struct CreatureAbilityDef
{
    @Key uint id;
    @Ref!CreatureDef CreatureId creature;
    @Optional @Ref!DifficultyDef uint difficulty;   // 0: all
    @Optional ubyte phase;                          // 0: any; set by a rule or a script
    ubyte priority;                                 // highest usable first; weight breaks ties
    float weight;
    @Ref!SpellDef SpellId spell;
    Aim aim;                                        // victim, self, randomEnemy, farthest, woundedFriend, ...
    uint firstMinMs, firstMaxMs, everyMinMs, everyMaxMs;
    @Optional @Ref!ConditionDef uint condition;
    @Optional @Ref!CreatureTextDef uint say;
}
```

A refused cast is tried again after a short fixed delay, and never loses its turn. Cooldowns and range stay in the spell.

**Layer 2: a small set of typed rules.** A rule is *when* + *if* + *do*. Each kind is a D struct with named fields, and the row is a tagged union of them, so `cook` rejects a wrong or missing field.
- **When (start with 12):** engaged, reset, died, killed an enemy, health below, power below, timer, spell hit, ally died nearby, path node reached, gossip chosen, signal received.
- **Do (start with 14):** say, cast, set phase, call for help, flee, spawn group, despawn, start path, play emote, send signal, give quest credit, set reaction, use object, stop combat.
- **No** variables, loops, stored targets, nested lists or links. One rule may hold a *sequence* of actions with delays, which replaces DB scripts.
- **Growth rule:** the same as C7. A creature that needs more gets a script. When a second one needs the same thing, add a kind. A report lists the kinds by use.

**Layer 3: D scripts for encounters.** See section 6. Priority: layer 1 is **slice**, layer 2 is **core**. **Size L** together. Depends on: spells, conditions, text, spawn groups.

## 6. Boss scripts, encounters and instance state
- A boss script usually derives from a base with an event timer map, a list of summons and an encounter number (`TCg/AI/ScriptedAI/ScriptedCreature.h:312-355`). Engage, reset and death set the encounter's state (`ScriptedCreature.cpp:507-534`).
- A boss may only attack inside its boundary (`:599-602`), and after a wipe it despawns and returns after 30 seconds by default (`:604-626`).
- The instance script holds one state per encounter: not started, in progress, failed, done, special. Doors are *room* (closed in the fight), *passage* (opens when done) or *spawn hole* (open in the fight) (`TCg/Instances/InstanceScript.h:71-87`). It also owns minions and boundaries (`:101-135`).
- Progress is saved as a text string that each script may extend by hand (`:174, 297-302`).
- A bit mask records finished encounters, from client data that names the creature or spell that completes each (`InstanceScript.cpp:743`).
- **Client.** The server tells it to add, remove or reorder boss frames, and to start timers and objectives. One message has eight sub-kinds (`WC:Ui/InstanceEncounter_C.cpp:251-286`). The client has no fight logic.
- **Hardcoded, should be data:** door lists, boundaries, positions, spell ids, timers and difficulty values, all in C++ arrays.
### Flaws to avoid
- Inheritance as the way to share. A comment on TC's summon list calls its original inheritance approach a problem (`ScriptedCreature.h:40`).
- Raw creature pointers and hand-written save strings. DM found that pointers held over time crash, and that state which cannot be saved cannot be moved (`DM:SCRIPTING-SURVEY.md`).
- Rules for one spell inside the core. Spirit of Redemption is inside the general kill function (`TCg/Entities/Unit/Unit.cpp:11048-11060`).
### Recommendation: how a boss fight is authored
**Data holds the shape, and a small script holds only what is unique.** Use a new module `content`, which may import `core` and `game.scripting` and nothing else. `apps` passes its registry to `server`. `game` never imports it.

```d
@Table("encounters") struct EncounterDef
{
    @Key EncounterId id;
    @Ref!MapDef MapId map;
    MarkerName boundary;                        // a volume in the map, never a coordinate here
    @Ref!SpawnGroupDef uint bosses;
    @Optional @Ref!EncounterDef uint requires;
    uint resetMs, berserkMs;
    ResetRule reset;                            // walk home, or despawn and return
}
// encounter_doors (encounter, marker, room|passage|spawnHole), encounter_adds (encounter, spawn group, tag),
// encounter_phases (encounter, number, entered at health or time), encounter_tuning (name, difficulty, value)

@script("warden") struct Warden                 // names are our own example
{
    EntityRef shielded;                         // plain data only: handles, numbers, enums, small arrays
    ubyte cellsOpened;
    void on(ref EncounterContext fight, in PhaseEntered e) { ... }
    void on(ref EncounterContext fight, in AddDied e) { ... }
}
```

1. **The script is plain data plus `on(event)` handlers.** `cook` and the compiler generate the dispatch and the saving. No base class.
2. **It acts only through the context**: cast, say, spawn a group by tag, open a door by tag, set phase, start a declared sequence. No packets, no clocks, no raw units.
3. **Timed casts stay in `creature_abilities`.** The script never holds a cast timer.
4. **No literals.** Spell ids, positions and numbers come from generated names for rows, map markers and tuning. This is what makes rule C5 hold for bosses.
5. **Every encounter has a headless test**: simulated players engage, wipe, and win. After a wipe the area must equal its starting state: doors, adds, auras and phase.
6. **Target:** a simple dungeon boss needs no script; a raid boss needs under about 200 lines. This is my estimate, not a measurement.

Saved progress is a typed, versioned struct (encounter id, state) per instance. It has one owner, see decision 5. **GAMEPLAY.md** contradicts itself here, see section 14. Depends on: sections 2 to 5, map markers, doors. **Size L** for the framework, plus content. **Core**: one boss should prove it early.

## 7. Conditions
- TC and AC: rows keyed by where they are used, with about 60 tests and 33 places (`TCg/Conditions/ConditionMgr.h:53, 148`). Rows in one group must all hold; any group is enough (`ConditionMgr.cpp:889-925`).
- CM: each condition is its own row with an id, and others combine it with and, or, not (`CMg/Globals/Conditions.h:27`, 43 tests). Loot, gossip and the rest name one id.
- **Client and server.** Server only. The client sees the result, such as a missing gossip line.
- **Flaws to avoid.** TC names a place by number plus two more ids, so a condition cannot be reused and its owner does not show it. Three untyped values follow. Quests also have a second, separate set of requirement columns, and CM has separate combat conditions.
- **Port plan.** `game.conditions`: `ConditionDef` with and/or/not over typed tests, referenced by `@Ref` from quests, gossip, vendors, loot, spawns, abilities and rules. One pure function `holds(condition, subject, target, world)` with no side effects. `cook` rejects loops, and tests that need a subject the caller does not have. Start with: level, class, race, spell known, aura, item, quest state, reputation, skill, world state, health, distance, difficulty.
- **C8 needs a wording change:** a condition may test class as *data*; code may not.
- **GAMEPLAY.md:** missing. Depends on: nothing but the unit. **Size M. Core**: build it before quests and loot, or they each grow their own.

## 8. Gossip, vendors, trainers and services
- A menu has conditional texts and options. 32 options at most, 21 kinds (`TCg/Entities/Creature/GossipDef.h:30-81`). Options are filtered by condition and NPC flag (`TCg/Entities/Player/Player.cpp:13886-13975`). The last matching text wins (`:14233-14249`).
- On a choice the server checks menu, option and money again (`:14087-14176`).
- Vendor purchase checks, in order: alive, class and binding, faction, range, condition, slot, stock, reputation, special cost (`:21406-21495`). Limited stock refills with time but is held only in the creature object (`Creature.cpp:2817-2849`), so a restart refills it.
- Trainers show each spell as known, available or not, by class, skill, required spells, level, previous rank and free profession slot (`TCg/Entities/Creature/Trainer.cpp:37-192`). Reputation lowers the price.
- **Client.** It shows at most 32 options, checks money and confirms, then sends the menu and option id (`WC:Ui/GossipInfo.cpp:204-260, 385-408`). It stores quests in 32 slots but loops over the received count without a limit (`:252-266`): the unchecked read that our rule A2 forbids. A gossip option can also put a marker on the minimap (`:482-497`).
- **Hardcoded, should be data:** the spells cast by spirit healers and for dual talents (`Player.cpp:14145, 14166-14167`), and a class test for stable masters (`:13963`).
- **Port plan.** `game.npc`: `GossipMenuDef`, `GossipOptionDef` (text, condition, cost, typed action: open menu, vendor, trainer, bank, cast spell, start quest, signal), `VendorItemDef`, `TrainerDef`, `TrainerSpellDef`. Services are found from the rows that exist, not from a separate bit mask that can disagree.
- A purchase is one request to `characters` with a unique id (V4). Limited stock is area state; if copies must share it, it is a service.
- **GAMEPLAY.md:** missing. `class_spells.automatic` mentions trainers, but there is no price, skill or trainer table.
- Depends on: conditions, items, money. **Size M. Core.** Mail, auctions and banks belong to other audits.

## 9. Quests
- **Fixed limits:** 25 in the log, 4 creature or object goals, 6 item goals, 6 choice rewards, 4 fixed rewards, 5 reputations (`TCg/Quests/QuestDef.h:36-45`).
- **Objective kinds:** kill, talk, cast on or use, collect items, explore or scripted event, player kills, money, reputation, timer.
- **May I take it?** Checked in this order: disabled, status, exclusive group, class, race, level, skill, reputation, previous quests, timer, day, week, month, season, conditions (`Player.cpp:14455-14465`). Then log space and room for a starting item (`:14467`).
- **Chains.** A previous quest id is positive for "rewarded" and negative for "active" (`:15188-15213`). An exclusive group is positive for "only one of these" (`:15458-15501`) and negative for "all of these" (`:15215-15237`). Meaning in a sign is easy to get wrong.
- **Progress.** A kill credits the killer and nearby group, and a template can count as another creature (`:16152+`, `CreatureData.h:297`). Exploring or a scripted event sets **one** yes/no per quest (`:16020-16041`).
- **Reward order:** take items, give fixed items, give the choice, clear the log slot, experience, money, honor, title, talents, mail, daily mark, reputation, spell, achievements, save (`:14861-15044`).
- **Experience.** Base from quest level and difficulty, times 100% down to 10% as the player passes the quest by more than five levels, then rounded in steps (`TCg/Quests/QuestDef.cpp:204-230`).
- **Daily quests:** 25 a day (`Player.cpp:15503-15538`), reset at 03:00 by default, weekly on Wednesday (`World.cpp:1014, 1021`).
- **Sharing** checks each member's party, log, prerequisites and status (`TCg/Handlers/QuestHandler.cpp:536-625`). I found no distance check there.
- **Escort** is a scripted walk: 2.5 s before it starts, then a check each second that a member is near, or it fails (`TCg/AI/ScriptedAI/ScriptedEscortAI.cpp:37, 160-260`).
### Client
- Gets only log slots: quest id, state bits, counts, end time. It asks for text and goals by id, then builds the list itself, grouped by zone (`WC:Ui/QuestLog.cpp:1043-1200`).
- Builds each goal line from names and counts, and **counts collected items in its own bags** (`:1328-1480`). If a quest has end text it shows that line first, as the "event" goal (`:1378-1393`).
- Repeats the server's experience formula and rounding (`:1263-1304`). Two copies that can disagree.
- Replaces text codes: name, class, race, gender choice, line break, and others (`WC:Ui/QuestTextParser.cpp:1205-1445`).
- Asks for map areas of unknown quests. Each is a list of polygons per goal, drawn smooth and merged (`QuestLog.cpp:1178-1191, 1806-1895`, `WC:Ui/CGQuestPOIFrame.h`). The server answers from a table (`TCg/Handlers/QueryHandler.cpp:289-307`).
- **Data tables.** `quest_template`, `_addon`, `quest_details`, `quest_offer_reward`, `quest_request_items`, starter and ender tables, pools, POI (`world_database.sql:2760, 2877`).
### Flaws to avoid
- Rewards are not one transaction. An item that does not fit at that moment is dropped silently, except for dungeon finder quests (`Player.cpp:14899-14915`). It relies on an earlier check.
- Numbered columns (goal 1 to 4) and one shared "explored" bit, so a quest cannot have two events.
- Prerequisites in three places: columns, addon columns and conditions.
### Port plan
- `game.quests`: `QuestDef` (text, level, flags, repeat rule), `QuestObjectiveDef` (quest, order, **typed kind**, target, count, text, map area, optional), `QuestRewardDef` (fixed or choice), `QuestLinkDef` (creature or object, starts or ends). Prerequisites are one `ConditionDef` plus `ExclusiveGroupDef` with a named rule.
- Progress is one number per objective, changed only by `GameEvent`s: killed, used, reached area, item count, signal. An escort is a path, a rule and a failure rule, not its own system.
- The client gets computed goal lines and rewards as a view model. It repeats no formula. `cook` checks the text codes.
- Turn-in is **one** request to `characters`: take items, give items, money, experience, mark done, with a unique id. If the items do not fit, nothing happens and the player is told.
- **SERVER.md gap:** it commits items first but lets quests and experience follow within a second. A turn-in changes both, so it must use the stricter rule. Otherwise a crash could give the item and leave the quest open, to be turned in again.
- **GAMEPLAY.md:** missing entirely. Depends on: conditions, items, loot, text, spawns, `characters`. **Size XL. Core**: kill, collect, talk, reach. **Later**: dailies, sharing, map areas, escort, pools.

## 10. Loot
- Twelve tables with one format: creature, object, item, skinning, pickpocketing, fishing, disenchanting, milling, prospecting, mail, spell, and shared *references* (`TCg/Loot/LootMgr.cpp:44-55`).
- **Roll.** Each ungrouped row rolls alone. Each *group* gives at most one row: explicit chances in order on one roll, then an even pick from the rest (`:375-402, 562-604`). A reference repeats its table N times (`:586-594`). A mode mask switches rows for hard modes.
- **Limits:** 18 normal and 32 quest items. The rest are dropped silently (`TCg/Loot/Loot.h:63-65`, `Loot.cpp:186`).
- **When.** At death, before experience (`Unit.cpp:10903-11026`). Rights go to whoever tagged it, if players did enough of the damage. Rolls start when the corpse is **opened** (`Player.cpp:8371-8391`).
- **Who sees what.** Quest, free-for-all and conditional items are listed per player (`Loot.cpp:69-112, 268-303`).
- **Group methods:** free for all, round robin, master, group loot, need before greed, with a quality threshold (`TCg/Groups/Group.cpp:1045-1394`). A roll lasts 60 s (`:1115`). Need beats greed; 1 to 100; on a tie the first in map order wins (`:1456-1515`), which favours the lowest player id.
- **Gold** is even between minimum and maximum and shared by members in range (`TCg/Handlers/LootHandler.cpp:99-173`). The range is the whole dungeon, or 74 yards outdoors (`Player.cpp:23643-23656`, `World.cpp:765`).
- **Skinning** opens after the corpse is emptied (`Creature.cpp:2731-2733`). **Pickpocketing** has its own table, and gold from a formula in code (`Player.cpp:8328-8349`).
- **Fishing:** below the area's skill, the chance is (skill / required)² × 100, else junk. A nearby pool always works; the search radius is marked a guess (`TCg/Entities/GameObject/GameObject.cpp:1846-1915`). Loot comes from the sub-zone, then zone, then a default (`:974-990`).
- **Client.** It shows up to 18 slots and waits for all item data before opening (`WC:Ui/LootFrame.cpp:646-726`). It shows at most four rolls and queues the rest; it asks for confirmation on bind-on-pickup items and rare disenchants; closing all rolls sends a pass for each (`WC:Object/ObjectClient/LootRoll.cpp:56-166`).
### Flaws to avoid
- Three per-player lists with slot numbers calculated across them (`Loot.cpp:479+`).
- A bit shift to fit large gold amounts (`:466-477`), and groups tolerated up to 101% (`LootMgr.cpp:474`).
- A class test decides who may loot a living creature (`LootHandler.cpp:148`).
### Port plan
- `game.loot`: `LootTableDef`, `LootEntryDef` (table, group, weight or chance, item **or** table **or** currency, count range, condition, difficulty, `eligibility`: one person or everyone). Any source names a table: creature, object, item, fishing area, skinning.
- The result is one `LootPile`: a list of entries, each with a stable id, a state (free, rolling, taken) and who may take it. One list, no slot arithmetic.
- `cook` rejects groups over 100%, reference loops and empty tables, and prints expected drops per 1,000 kills.
- Taking an item is asynchronous: free → reserved → committed by `characters` → taken, or back to free. A tick never waits (V1).
- Ties are rolled again. The area's random source makes loot repeatable in tests.
- **GAMEPLAY.md:** missing. It calls opening a chest a spell, which holds for the cast but not for what is inside.
- Depends on: items, conditions, groups, `characters`. **Size L. Core**: tables, gold, one group method. **Later**: the other methods, fishing, pickpocketing, disenchanting.

## 11. Experience from kills
- Base at equal level is 5 × level + 45, with 235 and 580 for the two later continents. Each level above adds 5%, up to four. Below, it falls to zero at the "grey" level (`TCg/Miscellaneous/Formulas.h:49-169`).
- Elite doubles it, and 2.75 in dungeons (`:184-191`). DM found 2 and 2.5 in wiki sources, and 2.5 rests on one player's note (`DM:FORMULAS.md` "Experience").
- Group bonus is 1, 1, 1.166, 1.3, 1.4 for one to five members (`:207-239`), shared by level. Dead members get none, and higher-level members can halve it (`TCg/Entities/Player/KillRewarder.cpp:86-247`). Raids use 1 with a "fix me" note.
- **Client and server.** Server only. The client keeps its own grey-range table for quest colours (`WC:Ui/QuestLog.cpp:111-127`).
- **Port plan.** `game.progression`: `XpLevelDef` (level, to next, base kill, grey level), `XpGroupDef` (size, bonus), and one `RewardKill` function in a fixed order: rights, loot, experience, reputation, quest credit, encounter credit. The constants are WoW's balance, so choose our own.
- **GAMEPLAY.md:** missing; there is no experience or level-up at all. Depends on: groups, tagging. **Size S. Core.**

## 12. Game events and holidays
- An event has a start, end, repeat time, length, holiday id, prerequisites and a state for world-wide goals (`TCg/Events/GameEventMgr.h:33-78`). Whether it runs is a modulo of time (`GameEventMgr.cpp:40-76`).
- Starting one adds or removes spawns, swaps models, adds quests and vendor items, and sets world states (`:1135-1170`). That takes about a dozen `game_event_*` tables (`world_database.sql:928-1149`).
- **Flaw:** it changes shared quest lists in place, through functions their authors named hacks (`:1519, 1544`).
- **Client:** a calendar and world state values (client code not read).
- **Port plan.** An event is **only a world state that is on or off**. Spawn groups, vendor rows, quests and gossip test it with a condition. No event tables per system, and nothing is changed in place. The schedule and shared goals are one small service, since all areas must agree.
- **GAMEPLAY.md:** missing. Depends on: conditions, spawn groups. **Size M. Later**: but build conditions so that it fits.

## 13. Creature text and emotes
- A creature has text groups. One line is picked by weight, with no repeat until the group is used up, with its sound, emote, language and range (`TCg/Texts/CreatureTextMgr.cpp:221-305`). Ranges are normal, area, zone, map and world (`CreatureTextMgr.h:33-56`).
- **Flaw:** text also lives in gossip, broadcast, quest and script tables, so translation has many homes.
- **Port plan.** `CreatureTextDef` (creature, group, weight, text id, kind, sound, emote, range). All player-visible text goes through one `texts` table by id and language. `game` emits `Spoke(unit, textId, target)` and `client` resolves the words and the bubble.
- **GAMEPLAY.md:** missing, and it stores `name` as a string in each record, which blocks translation. **Size S. Core.**

## 14. Mistakes and gaps in GAMEPLAY.md
### Contradictions
1. **There is no legal home for a boss fight.** Proof 1 says content needs no code, G7 forbids code for one creature, and only *spells* get scripts (section 5). Section 1 calls a boss mechanic "a spell", but phases, adds, doors, resets and wipes are not. Change proof 1 to "no code for ordinary content", add creature and encounter scripts to section 5, and exempt the `content` module in G7.
2. **C5 forbids coordinates in D**, but nothing provides the alternative. Say that maps carry **named markers, volumes and paths**, and that scripts use the names.
3. **C8 forbids testing class**, but quests, trainers and loot must. Allow it in data, through a condition.
4. **"Everything is a spell"** is true for actions only. Aggro, loot content, quests and encounters are not spells. Say so, or someone will try.
### Gaps
5. `creatures` and `spawns` are one row in a table: no record, no level stats, no rank, no difficulty.
6. No AI model at all: aggro, leash, evade, assist, movement. The state machine and its events must be written before code.
7. Section 3 has no `Engagement`, `MoveOrder`, `LootPile`, `QuestProgress`, `Encounter`, or owner and tag on a unit.
8. No conditions, quests, loot, experience, gossip, vendors or text tables.
9. `class_spells` has no price or source beyond "automatic", so trainers cannot be built from it.
10. `misc`/`miscB` "meaning set by kind" is SmartAI's untyped parameter in small. `cook` checks it, so it can stay for imported spells. Do not repeat it in AI rules, conditions or objectives.
11. Proof 2 searches code for content names. It will not catch **numbers** such as spell ids or coordinates in scripts. Add a check for literals there.
12. Proof 3 asks for 1v1 and 3v5. Add a fight against creatures, a wipe with a clean reset, and two copies of one area running at once.
13. The first slice has no creature. If the game is PvE, the slice proves the wrong half: add one melee creature, one caster and a pack of three that assist.

**In SERVER.md, found on the way:** quest turn-in needs the strict transaction rule (section 9); instance progress has no owner when an area node dies; world events need a service.

## 15. Build order for this area
1. Creature record, level stats, spawns, aggro, pursuit, evade, assist, ability list. *(slice)*
2. Conditions, text, loot tables with gold, kill rewards.
3. Gossip, vendors, trainers, then quests: kill, collect, talk, reach.
4. Spawn groups, waypoints, rules (layer 2).
5. One dungeon with two bosses: one from data alone, one with a script. Then freeze the script interface.
6. Group loot, difficulty, instance saving. Then dailies, events and map areas.

## 16. Decisions for you
| # | Question | My suggestion |
|---|---|---|
| 1 | Are boss scripts in D allowed, in a separate `content` module? | Yes. The alternative is growing a data language into SmartAI |
| 2 | Leash by time, by distance from home, or both? | Time without a hit, plus an optional hard boundary |
| 3 | Is loot shared, or personal for each player? | Decide early: it changes the loot pile, rolls and trading. Personal is simpler and avoids disputes |
| 4 | Does the first player to hit own the kill, or everyone who helped? | Everyone who helped. It suits crowded areas |
| 5 | Who keeps instance progress, and for how long? | A small `instances` service. An area node must not be its only holder |
| 6 | Do rare spawn timers survive a restart, and are they per copy? | Save only those marked rare; one timer for all copies |
| 7 | Random level range, fixed level, or scaling to the player? | Fixed per spawn. Scaling later, if wanted |
| 8 | Quest log limit and daily limit? | A setting for each, not an array size |
| 9 | Can the table format hold a tagged union (one of several typed shapes)? | It must, for rules, conditions and objectives. Settle it before `cook` |
| 10 | May we reuse ideas from dmangos' scripting design? | Ideas only. It has solved saving, handles and declared abilities. GAMEPLAY.md says nothing comes from earlier attempts, so this needs your word |

## 17. Not checked
- **Boss scripts in TC, AC and VM:** absent from these partial checkouts. Claims about boss code rest on CM and the base classes.
- **Table contents:** only table definitions. Nothing here says how many creatures use each AI kind.
- **AN:** only searched, not read through. **AC and VM:** read where they differ from TC; their quest, gossip and loot code was not compared.
- **Client:** quest log, loot, rolls, gossip and encounter messages were read in part. Not read: trainer, merchant and quest frames, chat bubbles, and the polygon drawing.
- **Real server behaviour:** nothing was measured or run. Pathfinding, threat formulas, vehicles, dungeon finder, pets and battleground scripts were left out.

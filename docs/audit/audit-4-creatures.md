# Audit 4: creatures, AI, quests and loot

How WoW 3.3.5a's creatures, their AI, bosses, conditions, quests and loot work in four emulators and the client.
**Used today: nothing.** Creatures are *maybe later*, and equal gear leaves no loot, vendors or experience ([DESIGN.md](../DESIGN.md)). How we would build creatures and bosses is in GAMEPLAY §5 and §6.
If creatures come, start with §2 to §6. §8 to §11 are kept for their facts.

Prefixes as in [audit 1](audit-1-combat.md). Shortened roots: `TCg/` = `TC:src/server/game/`, `ACg/` = `AC:src/server/game/`, `CMg/` = `CM:src/game/`. A file without a root is TC's; a bare `:123` repeats the last file named.
The client has none of these server rules, so every number is an emulator's and often a guess.

## 1. What matters most

1. **The emulators have about four AI languages each**, counting C++, mostly with untyped numbered parameters (§5).
2. **The same thing is stored several ways.** "These creatures belong together" is four or five tables in TC, three in CM. Loot is twelve tables. Conditions exist twice.
3. **Boss fights are a large body of code.** CM has 263 `boss_*.cpp` files, about 100,000 lines.

## 2. Creature record, level, rank and difficulty

- One template row of 60 columns holds identity, four models, level range, faction, NPC flags, speeds, rank, class, type, family, loot ids, spells, gold, AI name, multipliers, immunities and script (`TCg/Entities/Creature/CreatureData.h:293-388`, `flags_extra` 350).
- Level is a uniform roll between minimum and maximum (`TCg/Entities/Creature/Creature.cpp:1426-1435`).
- Base health, mana, armor and damage come from a table by level and one of four creature classes, times the template's multipliers: health = round(base × health multiplier), at least 1 (`CreatureData.h:393-429`). Damage rolls from base to base × 1.5 (`Creature.cpp:1474-1475`).
- **Rank does not make a creature strong.** It selects server rates, all 1.0 by default (`Creature.cpp:1493-1510`, `TCg/World/World.cpp:584-597`). The elite strength is in each row's multipliers. Rank decides corpse time, experience, the portrait frame and boss level.
- A world boss counts as its target's level + 3 (`Creature.cpp:2752-2763`, `World.cpp:1153`).
- Each harder difficulty is a **separate full template**, falling back to the easier one when missing (`CreatureData.h:296`, `Creature.cpp:448-462`). A fix in one copy stays wrong in the others.
- The client asks for a template by id and caches name, type and rank. The skinning skill is chosen from type flags in code (`CreatureData.h:360-370`).

## 3. Spawns, respawn, groups, pools and formations

- On death: corpse removal = now + corpse delay, respawn = now + respawn delay (`Creature.cpp:1971-2025`). NPC services stop at once (`:2005`). A looted corpse stays for corpse delay × a looted rate (`:2729-2750`). A skinned corpse goes at the next update (`:2744-2745`).
- **Corpse times are configuration defaults, and disagree:**

| | Normal | Rare | Elite | Rare elite | World boss | Looted rate |
|---|---|---|---|---|---|---|
| TC (`World.cpp:1197-1201, 622`), AC (`ACg/World/WorldConfig.cpp:440-444, 163`) | 60 s | 300 | 300 | 300 | 3600 | 0.5 |
| CM (`CMg/World/World.cpp:729-733, 484`) | 300 s | 900 | 600 | 1200 | 3600 | 0.0 |
| VM (`VM:src/game/World.cpp:765-769`) | 300 s | 900 | 600 | 1200 | 3600 | not checked |

- **Dynamic respawn** shortens the delay as a zone fills: delay × rate / players, with a floor (`TCg/Maps/Map.cpp:3312-3354`). Off by default (`World.cpp:1365`).
- **Pools** keep N of M members alive. Members with an explicit chance share one roll, then the rest are picked evenly (`TCg/Pools/PoolMgr.cpp:243-290`). Pools nest. Their state is one global, not one per map copy (`TCg/Pools/PoolMgr.h:145`).
- **Formations** give members a distance and angle from a leader, and shared aggro (`TCg/Entities/Creature/CreatureGroups.cpp:96-172, 226-260`). The leader waits for members still fighting or returning (`:298-310`). A formation dissolves when the leader dies (`Creature.cpp:2014-2015`).
- **CM's spawn group is the best model:** weighted members with minimum and maximum, a live limit, a condition, a respawn override, shared aggro, evade and respawn, seven formation shapes, and links to other groups (`CMg/Maps/SpawnGroupDefines.h:36-156`).
- **Tables.** TC: `spawn_group`, `pool_*`, `creature_formations`, `linked_respawn`, `instance_spawn_groups`, `creature_summon_groups` (`TC:sql/base/dev/world_database.sql:3161, 2489, 442, 1843, 1536, 601`). CM adds `creature_linking` with about 18 flags (`CMg/Entities/CreatureLinkingMgr.h:46-82`).
- **Avoid:** two respawn systems behind a "compatibility mode" flag (`Creature.cpp:1984-1997, 2138-2179`), and "a dungeon boss with respawn 0 never returns" as a special case (`:1986-1987`).

## 4. Aggro, leash, evade, assist, flee and movement

- **Aggro radius** is 20 yards at equal level, 1 yard more or less per level of difference, between 5 and 45 (`Creature.cpp:1929-1969`). The comment cites a wiki. AC starts from a per-creature range and says it lacks 3.3.5a data (`ACg/Entities/Creature/Creature.cpp:3369-3412`; a second aggro function at 3562). DM traced the same numbers to the wiki (`DM:FORMULAS.md` "Aggro radius").
- A creature attacks when it is aggressive, not engaged, and the target is in radius and in sight (`TCg/AI/CreatureAI.cpp:117-124`, `CMg/AI/BaseAI/UnitAI.cpp:70-104, 548-573`). A stealthed player close by makes it turn and look for 5 seconds first (`CreatureAI.cpp:136-155`).
- **Leash: no two emulators agree.** The timer model has the only measurement behind it, and lets players fight a moving battle.

| Source | Rule |
|---|---|
| TC `Creature.cpp:2467-2516` | Outdoors: distance from **home**, within visibility range. No limit while recently damaged. In dungeons: none |
| AC `ACg/Entities/Creature/Creature.cpp:2757-2783`, `WorldConfig.cpp:398` | A timer extended by combat and shared with helpers, then 30 yards |
| CM `CMg/Combat/CombatManager.cpp:32-53, 84-124` | 15 s timer reset by hits and heals; then evade if the target is over 30 yd from where it was last reset. Optional hard radius |
| VM `VM:src/game/Objects/Creature.cpp:2811, 992, 1039` | 12 s after the last extension; hard range; 24 s if unreachable |
| DM `DM:FORMULAS.md` "Leash" | Measured by players on Classic Era, not 3.3.5: 11 s at levels 1-29 rising to 15 s at 50-60, restarted by damage |

- **Evade,** in order: drop auras, stop combat and casts, restore default auras, clear loot rights, reset cooldowns, mark evading, walk home, then reset the AI (`CreatureAI.cpp:214-238, 294-319`). An evading creature ignores attacks. Health returns by a third of maximum every 2 seconds (`Creature.cpp:939-972`, `CreatureData.h:283`); the rate is unsourced.
- **Assist.** Once per fight, after 1.5 s (AC 2 s), friends within 10 yards join (`Creature.cpp:2314-2342`, `World.cpp:1149`, `ACg/World/WorldConfig.cpp:400-402`). CM uses 5 yards (`CMg/World/World.cpp:499`) or a per-creature radius (`CMg/Entities/Creature.cpp:2390-2393`). A helper must be aggressive, alive, idle, unowned and of the same faction (`Creature.cpp:2366-2410`).
- **Flee.** The creature runs to a friend within 30 yards and calls it, or runs away for 7 seconds, 10 in CM (`Creature.cpp:974-998`, `CMg/World/World.cpp:701`). The health threshold is data or script.
- **Wander:** 2 to 10 hops, then 4 to 10 s rest, to visible and reachable points in a radius (`TCg/Movement/MovementGenerators/RandomMovementGenerator.cpp:74-186`). **Waypoints:** node, delay, optional event with a chance, repeat or stop (`WaypointMovementGenerator.cpp:133-321`). "Home" moves along the path (`:173-174`).
- CM scripts hold boss leash coordinates in code (`CMg/AI/ScriptDevAI/scripts/eastern_kingdoms/blackwing_lair/boss_broodlord_lashlayer.cpp:56`, `.../karazhan/boss_moroes.cpp:92`). AN puts everything in one 2,984-line file (`AN:AIInterface.cpp:613-617, 739-740, 1417`).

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

Counts are enum ids read from the headers; several are obsolete.

- **CM's spell lists are the best piece.** Every 1.2 s the creature filters its list by condition, cooldown and valid target, then chooses by weight or by order, and tries the next one if the cast fails (`UnitAI.cpp:1242-1349`). Each row has first-use and repeat ranges (`CMg/Entities/CreatureSpellList.h:26-92`). That separates *what to cast* from *what happens*. EventAI also retries a failed cast (`CMg/AI/EventAI/CreatureEventAI.cpp:637-702`).
- **Avoid:** six action numbers whose meaning depends on the action id (`TCg/AI/SmartScripts/SmartScript.cpp:2363-2393`). Links, timers, stored targets and nested lists, with a warning for runaway nested events (`:238`). The same id means different actions in TC and AC, such as 46 and 60. TC still has `event_scripts` and `waypoint_scripts` beside SmartAI (`world_database.sql:870, 3931`).
- Our plan has three layers: an ability list, a small set of typed rules, and a script for bosses (GAMEPLAY §5).
## 6. Boss scripts, encounters and instance state

- A boss script usually derives from a base with an event timer map, a list of summons and an encounter number (`TCg/AI/ScriptedAI/ScriptedCreature.h:312-355`). Engage, reset and death set the encounter's state (`ScriptedCreature.cpp:507-534`). A boss may only attack inside its boundary (`:599-602`); after a wipe it despawns and returns after 30 seconds by default (`:604-626`).
- The instance script holds one state per encounter: not started, in progress, failed, done, special. Doors are *room* (closed in the fight), *passage* (opens when done) or *spawn hole* (open in the fight) (`TCg/Instances/InstanceScript.h:71-87`). It also owns minions and boundaries (`:101-135`).
- Progress is a text string that each script may extend by hand (`:174, 297-302`). A bit mask records finished encounters, from client data that names the creature or spell that completes each (`InstanceScript.cpp:743`).
- The client is told to add, remove or reorder boss frames, and to start timers and objectives. One message has eight sub-kinds (`WC:Ui/InstanceEncounter_C.cpp:251-286`).
- **Avoid:** inheritance as the way to share (a comment on TC's summon list calls it a problem, `ScriptedCreature.h:40`). Raw creature pointers kept over time crash, and state that cannot be saved cannot be moved (`DM:SCRIPTING-SURVEY.md`). Spirit of Redemption sits inside the general kill function (`TCg/Entities/Unit/Unit.cpp:11048-11060`).

## 7. Conditions

- TC and AC: rows keyed by where they are used, with about 60 tests and 33 places (`TCg/Conditions/ConditionMgr.h:53, 148`). Rows in one group must all hold; any group is enough (`ConditionMgr.cpp:889-925`). A condition cannot be reused, and its values are untyped.
- CM: each condition is its own row with an id, and others combine it with and, or, not (`CMg/Globals/Conditions.h:27`, 43 tests). Loot, gossip and the rest name one id. **The better form.**
- The client sees only the result, such as a missing gossip line.

## 8. Gossip, vendors, trainers and services

- A menu has conditional texts and options. 32 options at most, 21 kinds (`TCg/Entities/Creature/GossipDef.h:30-81`). Options are filtered by condition and NPC flag (`TCg/Entities/Player/Player.cpp:13886-13975`). The last matching text wins (`:14233-14249`). On a choice the server checks menu, option and money again (`:14087-14176`).
- Vendor checks: alive, class and binding, faction, range, condition, slot, stock, reputation, special cost (`:21406-21495`). Limited stock is held only in the creature object (`Creature.cpp:2817-2849`), so a restart refills it. More in audit 5 §14.
- Trainers show each spell as known, available or not, by class, skill, required spells, level, previous rank and free profession slot (`TCg/Entities/Creature/Trainer.cpp:37-192`).
- **Client:** at most 32 options, checks money and confirms, then sends the menu and option id (`WC:Ui/GossipInfo.cpp:204-260, 385-408`). It stores quests in 32 slots but loops over the received count without a limit (`:252-266`). An option can put a marker on the minimap (`:482-497`).
- **Hardcoded:** the spells of spirit healers and dual talents (`Player.cpp:14145, 14166-14167`), and a class test for stable masters (`:13963`).

## 9. Quests

- **Limits:** 25 in the log, 4 creature or object goals, 6 item goals, 6 choice rewards, 4 fixed rewards, 5 reputations (`TCg/Quests/QuestDef.h:36-45`).
- **Objective kinds:** kill, talk, cast on or use, collect items, explore or scripted event, player kills, money, reputation, timer.
- **May I take it,** in order: disabled, status, exclusive group, class, race, level, skill, reputation, previous quests, timer, day, week, month, season, conditions (`Player.cpp:14455-14465`). Then log space and room for a starting item (`:14467`).
- **Chains.** A previous quest id is positive for "rewarded" and negative for "active" (`:15188-15213`). An exclusive group is positive for "only one of these" (`:15458-15501`) and negative for "all of these" (`:15215-15237`).
- **Progress.** A kill credits the killer and nearby group, and a template can count as another creature (`:16152+`, `CreatureData.h:297`). Exploring or a scripted event sets **one** yes/no per quest (`:16020-16041`).
- **Reward order:** take items, give fixed items, give the choice, clear the log slot, experience, money, honor, title, talents, mail, daily mark, reputation, spell, achievements, save (`:14861-15044`). It is not one transaction: an item that does not fit is dropped silently, except for dungeon finder quests (`:14899-14915`).
- **Experience:** base from quest level and difficulty, times 100% down to 10% as the player passes the quest by more than five levels, then rounded in steps (`TCg/Quests/QuestDef.cpp:204-230`).
- **Daily:** 25 a day (`Player.cpp:15503-15538`), reset at 03:00 by default, weekly on Wednesday (`World.cpp:1014, 1021`).
- **Sharing** checks each member's party, log, prerequisites and status (`TCg/Handlers/QuestHandler.cpp:536-625`); no distance check was found. **Escort** is a scripted walk: 2.5 s before it starts, then a check each second that a member is near (`TCg/AI/ScriptedAI/ScriptedEscortAI.cpp:37, 160-260`).
- **Client:** gets quest id, state bits, counts and end time, asks for text and goals by id, and builds the list itself, grouped by zone (`WC:Ui/QuestLog.cpp:1043-1200`). It **counts collected items in its own bags** (`:1328-1480`), shows end text first as the "event" goal (`:1378-1393`), and repeats the server's experience formula (`:1263-1304`). Text codes: name, class, race, gender choice, line break, and others (`WC:Ui/QuestTextParser.cpp:1205-1445`). Map areas are polygons per goal, drawn smooth and merged (`QuestLog.cpp:1178-1191, 1806-1895`, `WC:Ui/CGQuestPOIFrame.h`), answered from a table (`TCg/Handlers/QueryHandler.cpp:289-307`).
- **How the tracker words and marks a goal** (read on 25 December 2026). `GetQuestLeaderBoardByID` (`WC:Ui/QuestLog.cpp:1328-1480`) gives one line for each goal: the quest's own sentence with kind "event" and yes or no, or a name with have and need from `QUEST_MONSTERS_KILLED`, `QUEST_OBJECTS_FOUND` or `QUEST_ITEMS_NEEDED`, where the quest can bring its own name. At most 25 quests are watched (`:526-556`), each from when it is taken, and again when it changes (`WC:Ui/GameUI_CVar.cpp:489-490`). The list has no ground of its own by default (`watchFrameBaseAlpha` 0, `:497`). Goals are marked on the map (`showQuestObjectivesOnMap`, `:499`) and places on the minimap, up to three of them as arrows on its edge (`WC:Ui/MinimapFrame.cpp:135-138, 245-248`). In what was read nothing marks a goal in the world itself. Not read: WatchFrame.lua, and the English words behind the keys.
- **Tables:** `quest_template`, `_addon`, `quest_details`, `quest_offer_reward`, `quest_request_items`, starter and ender tables, pools, POI (`world_database.sql:2760, 2877`).

## 10. Loot

- Twelve tables with one format: creature, object, item, skinning, pickpocketing, fishing, disenchanting, milling, prospecting, mail, spell, and shared *references* (`TCg/Loot/LootMgr.cpp:44-55`).
- **Roll.** Each ungrouped row rolls alone. Each *group* gives at most one row: explicit chances in order on one roll, then an even pick from the rest (`:375-402, 562-604`). A reference repeats its table N times (`:586-594`). A mode mask switches rows for hard modes. Groups are tolerated up to 101% (`:474`).
- **Limits:** 18 normal and 32 quest items; the rest are dropped silently (`TCg/Loot/Loot.h:63-65`, `Loot.cpp:186`).
- **When.** At death, before experience (`Unit.cpp:10903-11026`). Rights go to whoever tagged it, if players did enough of the damage. Rolls start when the corpse is **opened** (`Player.cpp:8371-8391`). Quest, free-for-all and conditional items are listed per player (`Loot.cpp:69-112, 268-303`).
- **Group methods:** free for all, round robin, master, group loot, need before greed, with a quality threshold (`TCg/Groups/Group.cpp:1045-1394`). A roll lasts 60 s (`:1115`). Need beats greed; 1 to 100; on a tie the first in map order wins (`:1456-1515`), which favours the lowest player id.
- **Gold** is even between minimum and maximum and shared by members in range (`TCg/Handlers/LootHandler.cpp:99-173`): the whole dungeon, or 74 yards outdoors (`Player.cpp:23643-23656`, `World.cpp:765`).
- **Skinning** opens after the corpse is emptied (`Creature.cpp:2731-2733`). **Pickpocketing** has its own table, and gold from a formula in code (`Player.cpp:8328-8349`).
- **Fishing:** below the area's skill, the chance is (skill / required)² × 100, else junk. A nearby pool always works; the search radius is marked a guess (`TCg/Entities/GameObject/GameObject.cpp:1846-1915`). Loot comes from the sub-zone, then zone, then a default (`:974-990`).
- **Client:** up to 18 slots, waits for all item data before opening (`WC:Ui/LootFrame.cpp:646-726`). At most four rolls, the rest queued; asks for confirmation on bind-on-pickup items and rare disenchants; closing all rolls sends a pass for each (`WC:Object/ObjectClient/LootRoll.cpp:56-166`).
- **Avoid:** three per-player lists with slot numbers calculated across them (`Loot.cpp:479+`), a bit shift to fit large gold amounts (`:466-477`), a class test for looting a living creature (`LootHandler.cpp:148`).

## 11. Experience from kills

- Base at equal level is 5 × level + 45, with 235 and 580 for the two later continents. Each level above adds 5%, up to four. Below, it falls to zero at the "grey" level (`TCg/Miscellaneous/Formulas.h:49-169`).
- Elite doubles it, and 2.75 in dungeons (`:184-191`). DM found 2 and 2.5 in wiki sources, and 2.5 rests on one player's note (`DM:FORMULAS.md` "Experience").
- Group bonus is 1, 1, 1.166, 1.3, 1.4 for one to five members (`:207-239`), shared by level. Dead members get none, and higher-level members can halve it (`TCg/Entities/Player/KillRewarder.cpp:86-247`). Raids use 1 with a "fix me" note.
- The client keeps its own grey-range table for quest colours (`WC:Ui/QuestLog.cpp:111-127`).

## 12. Game events and holidays

- An event has a start, end, repeat time, length, holiday id, prerequisites and a state for world-wide goals (`TCg/Events/GameEventMgr.h:33-78`). Whether it runs is a modulo of time (`GameEventMgr.cpp:40-76`).
- Starting one adds or removes spawns, swaps models, adds quests and vendor items, and sets world states (`:1135-1170`), from about a dozen `game_event_*` tables (`world_database.sql:928-1149`). It changes shared quest lists in place, through functions their authors named hacks (`:1519, 1544`). Simpler: an event is a world state that conditions test.

## 13. Creature text and emotes

A creature has text groups. One line is picked by weight, with no repeat until the group is used up, with its sound, emote, language and range (`TCg/Texts/CreatureTextMgr.cpp:221-305`). Ranges are normal, area, zone, map and world (`CreatureTextMgr.h:33-56`). Text also lives in gossip, broadcast, quest and script tables, so translation has many homes.

## 17. Not checked

- **Boss scripts in TC, AC and VM:** absent from these partial checkouts. Claims about boss code rest on CM and the base classes.
- **Table contents:** only table definitions. Nothing here says how many creatures use each AI kind.
- **AN:** only searched. **AC and VM:** read where they differ from TC; their quest, gossip and loot code was not compared.
- **Client:** quest log, loot, rolls, gossip and encounter messages were read in part. Not read: trainer, merchant and quest frames, chat bubbles, and the polygon drawing.
- Nothing was measured or run. Pathfinding is only in outline (audit 3 §5). Vehicles, dungeon finder, pets and battleground scripts were left out.

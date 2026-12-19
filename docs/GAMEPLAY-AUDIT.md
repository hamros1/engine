# Gameplay audit: WoW and its emulators, and how we port them

December 2026. The merged result of six area reports, which hold the detail, formulas and file references:
[combat](audit/audit-1-combat.md) · [spells](audit/audit-2-spells.md) · [movement and world](audit/audit-3-world.md) ·
[creatures, quests, loot](audit/audit-4-creatures.md) · [items and economy](audit/audit-5-items.md) · [social, PvP, client](audit/audit-6-social.md)

## 1. What was read, and how far to trust it

| Source | Version | Used for |
|---|---|---|
| WoW 3.3.5a client decompilation, `~/wow-dev` | local copy | What the client does |
| 3.3.5a `.dbc` tables | local copy | Counting real spells (spell report only) |
| [TrinityCore](https://github.com/TrinityCore/TrinityCore), branch 3.3.5 | `41e42a9` | Main server reference |
| [AzerothCore](https://github.com/azerothcore/azerothcore-wotlk) | `ad589e5` | Comparison |
| [CMaNGOS WotLK](https://github.com/cmangos/mangos-wotlk) | `3d7766e` | Comparison; spawn groups, spell lists |
| [vmangos](https://github.com/vmangos/core) (1.12) | `6ac8a74` | Comparison; anticheat, stealth |
| Antrix (old), dmangos docs | local copies | Comparison, earlier research |

- **Nothing was run.** Everything comes from reading. Bugs and crash cases are inferred from the order of statements.
- **Server rules are the emulators' reconstruction, not Blizzard's.** They share ancestry, so agreement proves little. Where they
  disagree the reports say so.
- 24 claims the design depends on were read a second time in the source, and hold. For all other references, only the file and line were
  checked to exist.
- The area reports cite GAMEPLAY.md, SERVER.md and ARCHITECTURE.md **as they were before the audit**. Their line numbers and listed faults are history.
- **Not covered:** boss and zone scripts of TrinityCore, AzerothCore and vmangos (not in the downloads), database contents,
  the emulators' database layer, voice chat. Vehicles, calendar and some client windows were only skimmed. Each report ends with its own list.

**"Port" means building the behaviour anew.** The emulators are GPL or similar and the decompilation has no licence. Do not copy or
translate code from either. Whoever implements a system should work from these descriptions.

## 2. What the emulators teach

| # | Seen in the emulators | Our rule |
|---|---|---|
| 1 | "Calculate damage" uses up shields and deals split damage before the main hit | **Resolve, then apply.** A pure function works out the whole result; one function changes state |
| 2 | Rules missing from the client (stacking, procs, diminishing returns) filled in by C++ that tests spell, icon and visual ids | Those rules are tables from the first day |
| 3 | About four creature scripting languages per emulator, with untyped numbers | One ability list, a small closed set of typed rules, and short D scripts for bosses |
| 4 | Twelve loot tables, four or five ways to say "these creatures belong together", two condition systems | One loot table, one spawn group, one condition |
| 5 | Every battleground is a C++ class | Match modes are rows built from objective kinds, as spells are built from effects |
| 6 | Faction doubles as match side, which makes Eye of the Storm's capture cap one-sided | Sides are given by the match |
| 7 | Player positions are trusted and relayed, then examined | The server simulates intents |
| 8 | Memory changes first, saving comes up to 15 minutes later | Valuable changes are transactions with a pending state |
| 9 | Client and server each have their own copy of cast checks, hostility, quest experience and tooltips | One D function in `game`, used by both |
| 10 | Objects with 24 numbers whose meaning depends on a type | Objects composed of named parts |
| 11 | A class per thing: `Unit.cpp` 13,946 lines, `Player.cpp` 26,502 | Plain data in parts, functions by system |

## 3. Every system, and where it goes

**Priority:** *slice* = first playable fight; *core* = needed for a real game; *later*; *skip*. **Size** is relative: S, M, L, XL.
"Report" gives the report and its section.

### Units and combat

| System | Where | Main tables | Size | Priority | Report |
|---|---|---|---|---|---|
| Unit, replicated views by audience | `game`, `server`, `protocol` | none | L | slice | 1 §1 |
| Stats in layers, recomputed | `game.stats` | `stat_conversions`, `stat_limits`, `class_stats` | L | slice | 1 §2 |
| Combat ratings | `game.stats` | `stat_conversions` | S | slice | 1 §3 |
| Powers: mana and energy, rage, runes | `game.powers` | `powers`, `power_gains` | M | slice, core, later | 1 §4 |
| Auto attack and swing timers | `game.swing` | weapon data | M | slice | 1 §5 |
| Melee, ranged and spell hit, critical | `game.hit` | `attack_rules`, `level_rules` | M | slice | 1 §6, 7, 14 |
| Damage and healing pipeline | `game.damage` | `mitigation_rules` | L | slice | 1 §8, 9 |
| Combat state | `game.combat` | `combat_rules` | M | slice | 1 §10 |
| Threat | `game.combat` | threat fields on spells | M | core | 1 §10 |
| Death and respawn; corpse run | `game.death` | `graveyards` | M | slice; core | 1 §11 |
| Hostility and "may attack" | `game.hostility`, shared with `client` | `factions`, `faction_relations` | M | slice | 1 §13 |
| PvP flag; duels | `game.hostility` | rules | M | core; later | 1 §13 |
| Pets and guardians; totems, charm | `game.control` | `summons`, `pet_scaling` | XL | core; later | 1 §12 |

### Spells

| System | Where | Main tables | Size | Priority | Report |
|---|---|---|---|---|---|
| Spell record | `game.spells` | `spells`, `spell_effects`, `spell_reagents` | L | slice | 2 §1 |
| Cast checks, shared with `client` | `game.cast` | none | L | slice | 2 §2 |
| Cast slots, pushback, channels, queue | `game.cast` | none | M | slice | 2 §3 |
| Cooldowns, lockouts | `game.cooldowns` | `cooldown_categories` | S | slice | 2 §4 |
| Targeting; chains | `game.targeting` | `TargetRule` in effects | L | slice; core | 2 §5 |
| Launch, travel, impact | `game.impact` | none | M | slice | 2 §6 |
| Effect and aura kinds | `game.effects`, `game.auras` | handlers | XL | slice set, then by use | 2 §7, 8 |
| Aura ownership, area auras | `game.auras` | none | L | slice | 2 §9 |
| Stacking | `game.auras` | `stack_groups` | M | slice | 2 §10 |
| Periodic effects | `game.auras` | none | M | slice | 2 §11 |
| Immunity, dispel, steal | `game.immunity` | none | M | core; basic immunity in the slice | 2 §12 |
| Diminishing returns | `game.auras` | `diminishing_groups` | S | slice | 2 §13 |
| Procs | `game.procs` | `spell_procs` | L | slice | 2 §14 |
| Spell modifiers | `game.modifiers` | modifier auras | M | slice | 2 §15 |
| Talents; forms; glyphs | `game` | `talents`, `forms`, `glyphs` | M | slice; stances core; glyphs later | 2 §16 |
| Item and enchant spells | `game.procs` | `enchants` | S | core | 2 §17 |
| Scripts | `content` | none | S | core | 2 §18 |
| Cast prediction; visuals | `client` | `spell_visuals`, `visual_kits`, `missiles` | M; L | slice; core | 2 §19, 6 §23 |

### Movement and the world

| System | Where | Main tables | Size | Priority | Report |
|---|---|---|---|---|---|
| Player movement and prediction | `game.movement`, `client` | `movement`, `bodies` | XL | slice | 3 §1 |
| Input checks, audit | `server` | none | S | core | 3 §2 |
| Creature movement | `game.movement` | `paths` | L | core | 3 §3 |
| Collision, height, sight, liquids | `game.collision`, `cook` | collision map | XL | slice | 3 §4 |
| Pathfinding | `game.nav`, `cook` | navigation mesh | L | core | 3 §5 |
| Grid, visibility, updates | `game.spatial`, `server` | zone settings | L | slice; budgets core | 3 §6 |
| Stealth and detection | `game.perception` | `perception` | M | slice: the energy class has stealth | 3 §7 |
| Zones; exploration | `game.zones` | `zones` | M | core; later | 3 §8 |
| Trigger volumes | `game.triggers` | `volumes` | S | core | 3 §9 |
| Teleport near; far | `game`; `server` | `destinations` | M; L | slice; core | 3 §11 |
| Dungeon copies, encounters saved | `server`, `characters` | `maps`, `difficulties`, `encounters` | L | core; raid locks later | 3 §12 |
| Interactable objects | `game.objects` | `objects` and part tables | L | core | 3 §17 |
| Elevators; ships | `game.movement` | `platforms` | L | core; later | 3 §14 |
| Falling, lava, breath | `game` | `hazards` | S | core; breath later | 3 §20 |
| World states, time of day; weather | `game`, `server` | `world_states`, `weather` | S | core; later | 3 §19 |
| Mounts, taxis, vehicles, phasing, resting | several | several | S to L | later | 3 §10, 13, 15, 16, 18 |

### Creatures, quests and loot

| System | Where | Main tables | Size | Priority | Report |
|---|---|---|---|---|---|
| Creature record; difficulty | `game.creatures` | `creatures`, `creature_levels`, `creature_ranks` | M | core | 4 §2 |
| Spawns; groups, pools, formations | `game.spawns` | `spawn_points`, `spawn_groups` | L | core | 4 §3 |
| Aggro, pursuit, evade, assist; flee, patrol | `game.ai` | fields on creatures | L | core | 4 §4 |
| Ability lists; typed rules | `game.ai` | `creature_abilities`, `creature_rules` | L | core | 4 §5 |
| Boss encounters | `content`, `game.encounters` | `encounters` and child tables | L | core | 4 §6 |
| Conditions | `game.conditions` | `conditions` | M | core, before quests and loot | 4 §7 |
| Gossip, vendors, trainers | `game.npc` | `gossip`, `vendor_items`, `trainer_spells` | M | core | 4 §8, 5 §14, 20c |
| Quests; dailies, sharing, escorts | `game.quests` | `quests`, `quest_objectives`, `quest_rewards` | XL | core; later | 4 §9 |
| Loot; roll methods, fishing | `game.loot` | `loot_tables`, `loot_entries` | L | core; later | 4 §10 |
| Creature text | `game`, `client` | `creature_texts`, `texts` | S | core | 4 §13 |
| Holidays and world events | service | `world_events` | M | later | 4 §12 |

### Items, economy and progression

| System | Where | Main tables | Size | Priority | Report |
|---|---|---|---|---|---|
| Money and item transactions | `game.economy`, `characters` | transaction log | M | core, first in this group | 5 §18, 21 |
| Character creation; saving | `game`, `characters` | starting tables | M; L | core | 5 §1, 2 |
| Experience and levels; rest | `game.progression` | `levels`, `group_xp` | S | core; later | 5 §3, 4 §11 |
| Items | `game.items` | `items`, `item_stats`, `item_effects`, `weapons` | L | core; weapons in the slice | 5 §4 |
| Bags, equipment, bank; binding and limits | `game.inventory` | `container_kinds`, `limit_categories` | L | core | 5 §5, 6, 8 |
| Item use | `game.cast` | `item_effects` | M | core | 5 §12 |
| Enchants and sets; sockets, random stats, scaling | `game.items` | `enchants`, `item_sets`, `affixes` | M | core; later | 5 §8, 9, 10 |
| Trade | `game`, `characters` | none | M | core | 5 §15 |
| Mail | service, `characters` | none | M | core | 5 §16 |
| Skills and professions | `game.skills` | `skills`, `recipes`, `gathering` | L | core: one gathering, one crafting | 5 §20a |
| Reputation | `game` | `reputation_ranks` | S | core | 5 §20d |
| Currencies | `game.economy` | `currencies` | S | core as a table | 5 §18, 6 §11 |
| Auctions, guild bank, durability, equipment sets, refunds | several | several | S to L | later | 5 §7, 11, 13, 17, 19 |
| Achievements and titles | `server`, listening to events | `achievements`, `criteria` | L | later | 5 §20e |
| Keyring, ammunition, weapon skill | | | | skip | 5 §5, 20a |

### Social and PvP

| System | Where | Main tables | Size | Priority | Report |
|---|---|---|---|---|---|
| Say and party chat; whisper, mute, flood | area; `chat` service | `chat_types`, `channels` | M | slice; core | 6 §1, 2 |
| Presence, friends, ignore, who | `presence` service | none | M | core | 6 §3 |
| Groups, roles, ready check, markers | `groups` service | sizes by mode | L | core | 6 §4 |
| Match modes | `game.matches` | `match_modes`, `match_objectives`, `match_score_rules` | M, XL for all | slice: elimination; core: one objective | 6 §9 |
| Queues and rating | `matchmaking` service | `queues`, `brackets` | L | core | 6 §8, 10 |
| Staff commands; mute, ban, report; tickets | `server` | roles | M | slice; core; later | 6 §13 |
| Guilds | `guilds` service | none | L | later | 6 §5 |
| Dungeon finder | `matchmaking` | `queues` | L | later | 6 §7 |
| World PvP points; honour, seasons | `game.matches` | `match_objectives`, `currencies` | M | later | 6 §11, 12 |
| Calendar, arena charters, Wintergrasp, weekly ladder | | | | skip | 6 §5, 6, 11, 12 |

### The client

| System | Where | Main tables | Size | Priority | Report |
|---|---|---|---|---|---|
| Target selection, tab, focus, assist | `client.targeting` | settings | M | slice | 6 §14 |
| Camera | `client.camera` | settings | M | slice | 6 §15 |
| Action bars and keys; macros | `client`, `ui` | `forms` | M | slice; core | 6 §16 |
| Frames, cast bar, nameplates, numbers; log, raid frames | `ui`, `client` | none | L | slice; core | 6 §17 |
| Tooltips computed by the rules | `client`, `game` | spell texts | M | core | 6 §18 |
| Action permissions; addons | `uiscript` | attributes | L | core; later | 6 §19 |
| Minimap; world map | `ui`, `cook` | `map_points` | L | core; later | 6 §20 |
| Queries, name cache, saved settings | `client`, `protocol` | none | M | core | 6 §21 |
| Sounds; voices, music | `client`, `audio` | `audio_cues`, `voice_sets` | M | few plain sounds in the slice; later | 6 §22 |
| Login, character list and creation | `client`, `ui` | none | M | core; plain choice in the slice | 6 §24 |

## 4. Order of work

1. **Numbers and tables:** ids, fixed-point amounts, seeded random numbers, the table reader with tagged unions.
2. **Fight without graphics:** stats, powers, the cast, targeting, damage, auras, stacking, diminishing returns, procs, swing timers, combat
   state, hostility, death. Two classes, `elimination`, with WoW's numbers at level 80.
3. **Movement:** collision map and movement step, then prediction under simulated delay and loss.
4. **The client slice:** camera, targeting, action bar, frames, in the look of [LOOK.md](../LOOK.md). **Stop here until the fight is fun.**
5. **Arena for real players:** accounts, presence, chat, mute and report, groups, matchmaking, rating. 2v2, 3v3 and 5v5.
   **Changed by the user on 19 December 2026: after 4 the order of [ROADMAP.md](ROADMAP.md) counts, towards the hero game in [DESIGN.md](DESIGN.md). Of 6 comes the control point, for 6v6. 7, 9 and 10 are *maybe later*, and 8 has no items or vendors.**
6. **First battleground:** one map with points to capture, score and respawn, built from `match_objectives`. Then a flag mode as more rows.
7. **Creatures in battlegrounds**, as in Alterac Valley: guards, captains and a general on each side, patrols, and reinforcements that run out. Needs
   creature records, spawn groups, threat, aggro and return, ability lists, conditions and navigation. The `killBoss` and `reinforcements` objectives join here.
8. **Reasons to continue:** more classes, full talent trees, currencies, item transactions, items and vendors.
9. **PvE:** loot and encounters on top of the same creatures, then one dungeon with one data-only boss and one scripted boss.
10. Open world, quests and everything marked *later*, chosen by what players miss.

## 5. Decisions

**Bold** is decided by the user (18 December 2026). The rest are suggestions that the design documents already assume, so only a different answer
means a change. The reports list about 60 in all; the others can wait for their system.

| # | Question | Suggestion |
|---|---|---|
| 1 | Is the first slice PvP, PvE or both? | **PvP**. Creatures: maybe later (19 December 2026) |
| 2 | WoW's exact numbers, or only its structure? | **WoW's exact numbers first, changed later** |
| 3 | May the game sometimes correct your own character's position? | Yes; it is the price of no movement cheating |
| 4 | Jumping: no steering in a running jump, as in WoW, or a little? | WoW's, then try both in the slice |
| 5 | Does hilly ground block line of sight? | Yes |
| 6 | Miss chance against equal-level targets? | Yes, WoW's 5% and 4%; follows from 2 |
| 7 | Periodic damage: fixed when applied, or following the caster's stats? | Fixed when applied |
| 8 | Pressing a spell early | Our window is 400 ms. [Wrath timing evidence](audit/spell-queue-335a.md) |
| 9 | Boss scripts in D, in their own module? | Yes |
| 10 | Two enemy factions or one population? | **One population**; sides are made per match |
| 11 | Loot shared or personal? Who owns a kill? | No loot: gear is equal (19 December 2026) |
| 12 | Spell ranks, or spells that scale with level? | Highest rank at level 80 now; scaling when levelling comes |
| 13 | What comes first: open world, dungeons, arenas? | **The fight first, then 6v6 over an objective**; arena is the smaller mode (19 December 2026) |
| 14 | Will players ever write addons? | Design for it now, open it later |

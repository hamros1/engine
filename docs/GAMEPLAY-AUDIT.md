# Gameplay audit: what WoW and its emulators taught us, and what each system still needs

The index of the six area reports: which report covers a system, whether we have built it, and what we decided. Read it to find the right report, not for details.
Used in the code: sections 2 and 5 are followed. Section 3 shows what is built, checked on 21 December 2026.
Reports: [1 combat](audit/audit-1-combat.md) · [2 spells](audit/audit-2-spells.md) · [3 movement and world](audit/audit-3-world.md) · [4 creatures, quests, loot](audit/audit-4-creatures.md) · [5 items and economy](audit/audit-5-items.md) · [6 social, PvP, client](audit/audit-6-social.md)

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
- **Server rules are the emulators' reconstruction, not Blizzard's.** They share ancestry, so agreement proves little.
- 24 claims the design depends on were read a second time in the source, and hold. For all other references, only the file and line were checked to exist.
- The reports cite our own documents **as they were before the audit**. Those line numbers and faults are history.
- **Not covered:** boss and zone scripts of TrinityCore, AzerothCore and vmangos, database contents, the emulators' database layer, voice chat. Vehicles, calendar and some client windows were only skimmed.

**"Port" means building the behaviour anew.** The emulators are GPL or similar and the decompilation has no licence. Never copy or translate code from either.

## 2. What the emulators teach

| # | Seen in the emulators | Our rule |
|---|---|---|
| 1 | "Calculate damage" uses up shields and deals split damage before the main hit | **Resolve, then apply.** A pure function works out the whole result; one function changes state |
| 2 | Rules missing from the client (stacking, procs, diminishing returns) filled in by C++ that tests spell, icon and visual ids | Those rules are tables from the first day |
| 3 | About four creature scripting languages per emulator, with untyped numbers | One ability list, a small closed set of typed rules, and short D scripts for bosses |
| 4 | Twelve loot tables, four or five ways to say "these creatures belong together", two condition systems | One of each |
| 5 | Every battleground is a C++ class | Match modes are rows built from objective kinds, as spells are built from effects |
| 6 | Faction doubles as match side, which makes Eye of the Storm's capture cap one-sided | Sides are given by the match |
| 7 | Player positions are trusted and relayed, then examined | The server simulates intents |
| 8 | Memory changes first, saving comes up to 15 minutes later | Valuable changes are transactions with a pending state |
| 9 | Client and server each have their own copy of cast checks, hostility and tooltips | One D function in `game`, used by both |
| 10 | Objects with 24 numbers whose meaning depends on a type | Objects composed of named parts |
| 11 | A class per thing: `Unit.cpp` 13,946 lines, `Player.cpp` 26,502 | Plain data in parts, functions by system |

## 3. Every system, and where it goes

"Report" gives the report and its section. Steps are those of [ROADMAP.md](ROADMAP.md#then-in-this-order). Names of tables that do not exist yet are suggestions.

### Built

| System | Where | Still missing | Report |
|---|---|---|---|
| Unit, and who is told what | `game.unit`, `server.area`, `server.translate` | | 1 §1 |
| Stats in layers, ratings | `game.stats`; `stat_conversions`, `stat_limits`, `class_stats` | Levels other than 80 | 1 §2, 3 |
| Powers: mana, energy, growths, and Strain from damage | `game.powers`; `powers`, `power_gains` | Rage and runes, not needed | 1 §4 |
| Auto attack | `game.swing`; `loadout_weapons` | | 1 §5 |
| Hit, critical, armour | `game.hit`, `game.damage`; `combat_rules` | **Healing** (step 4e) | 1 §6–9, 14 |
| Combat state, death | `game.combat`, `game.damage` | **Respawn** (4g) | 1 §10, 11 |
| Who may attack or help | `game.space` | | 1 §13 |
| Spells, cast checks, pushback, queue, cooldowns | `game.cast_`, `game.defs`, `game.uses` | Channels | 2 §1–4 |
| Targets: self, one enemy, a circle | `game.launch` | **An ally as target** (4e), chains, areas on the ground | 2 §5 |
| Launch, flight, impact, effects | `game.launch`, `game.effects` | | 2 §6, 7 |
| Auras, stacks, periodic effects | `game.auras` | Area auras, stack groups | 2 §8–11 |
| Immunity to schools, locked schools | `game.hit`, `game.cast_` | Dispel, silence, immunity to interrupts (a talent needs it) | 2 §12 |
| Diminishing returns, procs, modifiers | `game.auras`, `game.procs`, `game.modifiers`; `diminishing_groups`, `spell_procs` | | 2 §13–15 |
| Movement, prediction, travel | `game.movement`, `game.travel`, `client.predict` | [Open defects](audit/movement-foundation.md#open-defects) | 3 §1 |
| Collision, height, sight, water | `game.collision`, `game.mapdata` | Cooked files | 3 §4 |
| Visibility, stealth | `server.area`, `game.space` | A grid for many units | 3 §6, 7 |
| Match mode: last side alive | `game.match`; `match_modes` | **Objectives and score** (4g) | 6 §9 |
| Targeting, camera, bars, frames, plates, tooltips, sounds, spell visuals | `client` | Changing keys, clickable and allied frames, macros (5) | 6 §14–18, 22, 23; 2 §19 |

### Needed, not built

| System | Step | Size | Report |
|---|---|---|---|
| Choosing spec and talents, checked by the server; `specs`, `talents` | 4d1 | M | 2 §16 |
| Healing, ally as target, group frames | 4e | M | 1 §8, 2 §5, 6 §17 |
| Control point, score, respawn, overtime; `match_objectives`, `match_score_rules` | 4g | M | 6 §9, 1 §11 |
| Changing class, spec and talents at the spawn | 4g | M | none: WoW has no such thing |
| Storage: accounts, characters, looks, ratings | 6 | L | 5 §2, SERVER.md |
| Accounts, login, choice of character | 7 | M | 6 §24 |
| Groups, chat, whisper, mute, flood limits, friends, ignore | 8 | L | 6 §1–4 |
| Queues by role, rating | 8 | L | 6 §8, 10 |
| Report, ban, staff commands | 8 | M | 6 §13 |
| Checking inputs for bots and modified clients | 8 | S | 3 §2 |
| Minimap | 5 | L | 6 §20 |

### Maybe later: creatures and large battlegrounds

The user put these off on 19 December 2026. No rule may shut them out.

| System | Size | Report |
|---|---|---|
| Creature records, spawns, groups, patrols | L | 4 §2, 3 |
| Threat, aggro, pursuit, return; ability lists and typed rules | L | 1 §10, 4 §4, 5 |
| Boss encounters, conditions | L | 4 §6, 7 |
| Pets, guardians, totems, charm | XL | 1 §12 |
| Creature movement, pathfinding | L | 3 §3, 5 |
| World PvP points, seasons | M | 6 §11, 12 |

### Outside the design

Gear is equal, and there is no trade, loot, vendor or auction ([DESIGN.md](DESIGN.md#decided)). The research stays in the reports: loot and quests 4 §8–12; items, bags, enchants, mail, professions, currencies 5; zones, mounts, taxis, weather, dungeons 3 §8–20; guilds, dungeon finder, calendar 6 §5–7; achievements 5 §20e; addons 6 §19.

## 4. Order of work

Steps 1 to 4 of the first plan are done: numbers and tables, the fight without graphics, movement, and the client. **Since 19 December 2026 the order in [ROADMAP.md](ROADMAP.md#then-in-this-order) counts,** towards the hero game in [DESIGN.md](DESIGN.md): the living weapon, its healer, the machine body, one control point for 6v6, then storage, accounts and public matches.
If creatures return, they need in this order: records and spawn groups, threat, aggro and return, ability lists, conditions, navigation. Then the objectives `killBoss` and `reinforcements`, as in Alterac Valley.

## 5. Decisions

**Bold** is decided by the user. The rest are suggestions that the design documents already assume, so only a different answer means a change.

| # | Question | Answer or suggestion |
|---|---|---|
| 1 | Is the first slice PvP, PvE or both? | **PvP**. Creatures: maybe later |
| 2 | WoW's exact numbers, or only its structure? | **WoW's exact numbers first, changed later** |
| 3 | May the game sometimes correct your own character's position? | Yes; it is the price of no movement cheating |
| 4 | Jumping: no steering in a running jump, as in WoW, or a little? | WoW's. Trying steering first needs the [late jump](audit/movement-foundation.md#open-defects) settled |
| 5 | Does hilly ground block line of sight? | Yes |
| 6 | Miss chance against equal-level targets? | Yes, WoW's 5% and 4%; follows from 2 |
| 7 | Periodic damage: fixed when applied, or following the caster's stats? | Fixed when applied. Built so |
| 8 | Pressing a spell early | **Our window is 400 ms.** [Wrath timing evidence](audit/spell-queue-335a.md) |
| 9 | Boss scripts in D, in their own module? | Yes, if creatures come |
| 10 | Two enemy factions or one population? | **One population**; sides are made per match |
| 11 | Loot shared or personal? | **No loot: gear is equal** |
| 12 | Spell ranks, or spells that scale with level? | Highest rank at level 80. No levelling is planned |
| 13 | What comes first: open world, dungeons, arenas? | **The fight first, then 6v6 over an objective**; arena is the smaller mode |
| 14 | Will players ever write addons? | Design for it now, open it later |

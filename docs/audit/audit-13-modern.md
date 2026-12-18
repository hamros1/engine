# Audit 13: what WoW changed after 3.3.5a, and what we should adopt

Written 2026-12-18. The newest client then was 12.1.7 (Midnight, build 71535). 3.3.5 came out on 2010-06-22.

**How to read this.** Labels such as [P6.0.2] are links in the list at the end; "P" is a patch page on warcraft.wiki.gg, which quotes Blizzard's notes. **Blizzard said** = their own words, read by me, sometimes
through that wiki. **[summary]** = seen only in a search summary, page not opened. **[guess]** = my conclusion. Sources are public pages and Blizzard's exported interface files. No game was started and no executable was studied.

## Summary

1. **Blizzard made the game answer faster, and kept it that way:** a queue for the next ability (2010), actions handled at once instead of in 400 ms groups, casting on key press as default. We should have all three from the start.
2. **They cut control in PvP again and again**, in 2014 and twice in 2026, each time because players could not act. That is the strongest design signal in this report. It is tuning, so not yet.
3. **They removed the numbers that only repay a penalty:** hit, expertise, resilience, PvP power. For us this is later, and only in `data/tuning`.
4. **Midnight lets addons show combat facts but not know them.** The same idea is cheap for us now and very expensive later: scripts bind a bar to a value without being able to read the value.
5. **Modern interface code is 3.7 times larger** than in 3.3.5a. It moved from names and XML to shared templates, parts by key, data sources and reusing lists. Audit 10's plan already points that way.
6. **Pushback was not removed.** I found no patch that did it; the 3.0.2 rule is still described as current [Pushback].

# Part A. What changed

## 1. Casting

| Change | Patch, date | Why, and source |
|---|---|---|
| **Queue for the next ability.** A press shortly before the global cooldown ends is kept and runs when it ends | Cataclysm beta 2010; the setting is dated 4.0.3, 2010-11-16 | An addon author says the queue itself came in 4.0.1 (2010-10-12). In the first version a queued press could not be replaced. Blizzard said a newer press should override it, and the length became a setting in milliseconds; "around your ping" was the advice [Queue2010] [QueueAddon] [QueueCVar] |
| Two settings merged into one, `SpellQueueWindow` | 7.2.0, 2017-03-28 | No reason found [QueueOld] |
| **Cast on key press** is the default; release is the choice | Date not found. Default "on" today | [KeyDown]. 3.3.5a casts on release (audit 10 §6) |
| Hold the key to keep casting; hold and release for charged spells | 10.0.0, 2022-10-25 | Blizzard said: accessibility, fewer repeated presses [HUD10] [Access10] |
| Casting while moving: hunters could, through an aspect | Aspect removed 5.1.0; back as a group cooldown 6.0.2; gone 6.2.0 | No reason found [summary] [Aspect] |
| Fewer instant heals | 6.0.2, 2014-10-14 | Blizzard said moving should cost a healer something, and that instants left silence and control as the only counters [P6.0.2] |
| **Pushback** | 3.0.2: +0.5 s for the first two hits, then nothing | Same rule described today. What grew is protection from it, such as Precognition below [Pushback] |
| **Snapshotting removed.** Periodic damage is worked out again at each tick; a last part-tick; refresh in the last 30% loses nothing | 6.0.2 | Blizzard said it was not intuitive, only addon users reached the top, and balancing around them left others far behind [P6.0.2] |
| Attack cooldowns and trinkets put on the global cooldown | 8.0.1, 2018-07-17 | Blizzard said one macro with many cooldowns is no decision, and the burst leaves no counterplay. Players disliked the slower feel [summary] [GCD8] |
| One button that plays the rotation, and a highlight of the next ability | 11.1.7, 2025-06-17 | Blizzard said: learning and accessibility. The button pays with a slightly longer global cooldown; the highlight does not [Assist] |

## 2. Hit, stats and resilience

| Change | Patch, date | Why, and source |
|---|---|---|
| Counterspell never misses; then every damage-free interrupt | 4.1.0, 2011-04-26; 4.2.0, 2011-06-28 | No reason found; a missed interrupt is luck in the most timed action of the game [guess] [Counterspell] [Interrupt] |
| Hit and expertise removed; only a 3% parry from the front remains | 6.0.2 | Blizzard said they only lifted a penalty, and everyone treated the cap as required [P6.0.2] |
| Reforging (move 40% of one stat) | Added with Cataclysm, removed 6.0.2 | Existed mainly to reach caps [Reforging] |
| Versatility: more damage and healing, half as much less damage taken | 6.0.2 | Replaced spirit on items in 7.0.3 [Versatility] |
| Spell penetration became PvP power | 5.0.4, 2012-08-28 | [P5.0.4] |
| Movement speed bonuses add instead of multiply; passive ones stack, temporary ones do not | 6.0.2 | Blizzard said the old rules were inconsistent and badly explained [P6.0.2] |

**Resilience, step by step** [Resilience]:
- Reduced the chance and size of critical hits, and damage in general (2.0 to 3.3). A hotfix on 2010-01-20 doubled the general part: the rule we use.
- 4.0.1: only damage from players. 4.1.0: each point worth the same survival, where before each was worth more than the last.
- 5.0.4: PvP power added on the attacking side, so that raid and PvP gear could cross over [Power].
- 5.3.0 (2013-05-21): taken off most gear; every level 90 character got 65% for nothing. 5.4.0: 72%. 5.4.7: 77%.
- 6.0.2: zero. Health doubled, and critical hits between players do 150% instead of 200%. Blizzard said characters felt much weaker in PvP than elsewhere [P6.0.2].

**The lesson [guess]:** one number used both as gear reward and as length of the fight had to be raised every season until it was given to everybody. How long a fight lasts should be one rule for all.

## 3. Control

| Change | Patch, date | Why, and source |
|---|---|---|
| Area knockbacks share 10 s of immunity | 5.4.0, 2013-09-10 | [DR] |
| **The big cut.** Interrupts no longer silence. Disarms removed. All roots one group, all stuns one group, sleep-like effects one group. Many control spells gone or no longer instant | 6.0.2 | Blizzard said there was simply too much control in the game [P6.0.2] |
| Reset always 18 s instead of 15 to 20 | Hotfix 2015-03-03 | Blizzard said: consistent and predictable [DR] |
| **Immune after 2 in one group, not 3.** Reset 16 s. Diminishing returns shown in the game | 12.0.0, 2026-01-20 | Blizzard said very short controls felt excessive and made casting hard [P12.0.0] |
| Reset 20 s | 12.1.0, 2026-08-11 | Blizzard said they were pleased with the first step and wanted still less time without control [P12.1.0] |
| Most slows one step weaker in PvP (70 to 50%, 50 to 30%) | 12.1.0 | Blizzard said strong slows that are always on leave no room for positioning [P12.1.0] |

**Interrupts.** Precognition (PvP item effect since 10.1.0, 2023-05-02): if an interrupt hits you while you are *not* casting, you cannot be controlled, interrupted or pushed back for 4 s [Precog]. It pays a caster for faking a cast.
Since 12.1.0 a wasted interrupt shows "missed" over the target, with its own sound [P12.1.0].

**PvP trinket.** 3.3.5a: an item, 2 minutes. 6.0.2: also protects from the same cast taking hold again. 8.0.1: a talent everyone had. 9.0.1 (2020-10-13): an item again [PvPTalent] [P6.0.2].
I found no reason for the last step.

**Dampening.** Healing and shields get weaker during a long arena. It became a visible debuff by hotfix on 2013-10-21; from 5.4.7 it started at 5 minutes instead of 10, with 1% each 10 s. The wiki says 2v2 starts almost at once. Purpose: no draws [Dampening].
Newer start values differ between sources [summary].

## 4. Gear in PvP

1. **5.3.0: a ceiling.** Better gear is scaled down in PvP areas. Blizzard said trying PvP should be easier [PvPGear].
2. **6.0.2: a floor, and PvP items that become stronger when a fight with players starts** [PvPGear].
3. **7.0.3 (2016-07-19): templates.** Gear stats off; each specialisation gets fixed stats. One item level gives 0.1%, so 25 levels mean 2.5% instead of 25%. Blizzard said: an even field, and PvP can be balanced by itself [LegionPvP].
4. **8.0.1: templates dropped, scaling back.** A player's thread from 2019 asks why [Template]; **I found no reason in Blizzard's own words.** Forum users say gear had lost its meaning [summary].
5. Today notes still say "does not affect PvP combat" dozens of times in one patch, and a PvP trinket set adds main stat and health [P12.0.0] [P12.1.0].

## 5. Resources, and lessons from rogue and mage

- **Combo points sit on the rogue, not the target** (6.0.2; shown there from 7.0.3). Changing target no longer throws away work [Combo].
- The extra resource (combo points, holy power) is the one combat value Midnight leaves fully open to addons [Philosophy].
- **Vanish:** 4.0.1 cut improved stealth from 10 to 3 s; 11.0.0 made it 1.5 s in PvP. Most other notes repair cases where an old effect broke it [Vanish]. *Lesson:* "cannot be broken for N ms" must be a rule of its own, not a side effect of order.
- **Presence of Mind and Polymorph:** forbidden in 6.0.2, back in 6.1.0, then only for one spell in 7.0.3 [PoM]. *Lesson:* "next spell is instant" needs a list of spells it accepts.
- **Counterspell:** lockout 8, 7, 6, 7, 6 and 5 s over the years, and since 12.0.0 a different number outside PvP [Counterspell]. A number that will change is a row, never code.
- **Cheap Shot** has a 12 s cooldown since 12.0.0 and 4 s duration in PvP [CheapShot].

## 6. Server timing, latency and scale

- **400 ms groups.** Classic ran with them until 1.13.7 (2021-04-19), which went to 10 ms. Blizzard said abilities would be more responsive and damage and healing faster [Batch]. That the main game changed in 2014 I have only from
  players' posts about an archived developer post [Batch2014]. So the original 3.3.5a most likely had these groups **[guess]**.
- **What players missed afterwards** was the two-sided trade: both stunned, both polymorphed [Batch2014]. An effect of rounding had become loved gameplay.
- **Tick rate:** I found no number from Blizzard for the modern server.
- **Other:** a switch against packet collecting and a low latency mode with NVIDIA Reflex exist in the options [Mirror]; Reflex came in early 2023 [summary].
- **Load.** For 1,500 players in one place Blizzard dropped facing updates, sent movement less often and sent auras in groups [AhnQiraj]. SERVER.md has this already.
- **Launch of 2022:** a hidden-data feature marked its records as changed when they were not, and the server redid the work over a hundred times a second [Launch10]. *Lesson:* count how often each recalculation runs, and alarm on it.
- **Between servers** a generator writes the message code, with negotiation of versions [JAM]. ARCHITECTURE 3.2 does the same except for negotiation, which we do not need while all servers are deployed together.
- **Sharing players:** cross-realm zones against empty areas (5.0.4) [CRZ]; shards against full ones (6.0.2), first built in three days during the launch [Shard]. Mixed-faction groups in rated PvP: 9.2.5, 2022-05-31 [P9.2.5].

## 7. Screens, settings and teaching

| Change | Patch, date | Why, and source |
|---|---|---|
| **Banner for loss of control:** what, and how long | 5.1.0, 2012-11-27 | [P5.1.0] |
| Colour filters for three kinds of colour blindness, with strength | 6.1.0, 2015-02-24 | [Colour] |
| Nameplates rebuilt; own resource under the character; better attack animation, effects and sound | 7.0.3 | [P7.0.3] |
| Chat read aloud | 9.1.0, 2021-06-29 | [summary] [Speech] |
| **Edit mode:** move and size nearly everything, layouts per specialisation, share as text. Interact key, automatic target in front of you, narrower field of view against motion sickness | 10.0.0 and 10.0.2, 2022 | Blizzard said: less clutter, fits each player, accessible; many never install addons [HUD10] [Access10] |
| Cooldown manager | 11.1.5, 2025-04-22; arranged freely 11.2.5 | [Cooldowns] |
| Damage meter counted on the server; nameplates that mark dangerous casts and control; own resource bar free from the nameplate | 12.0.0 and 12.0.1, 2026 | Blizzard said the game, not an addon, should tell you this [UI12] [Nameplates] |
| Spoken combat alerts (health, resource, target) | 12.0.0 | Blizzard said: accessibility addons must not lose out [Addons12] |
| Starting island that teaches the basics | Shadowlands, 2020 | [Exile] |
| **Practice battlegrounds against bots;** 3v3 arena against bots | 12.0.0; 12.1.0 | Blizzard said: learn the maps and how classes work in them without meeting veterans [Training] [P12.1.0] |

**Combat text** has hardly changed as code: 665 lines in 3.3.5a, 766 today [Mirror]. The modern files also contain a swing timer, and a screen that offers new players keys for strafing instead of turning [Mirror].

## 8. Queues, rating and rewards

- **Solo Shuffle** (9.2.0 unrated, 10.0.0 rated): six players, six rounds, partners change; a rating for each specialisation [Shuffle].
  - **Roles starved it.** Blizzard said there were nearly 4 damage dealers for each healer at the busiest time [ShuffleDec]. In 2023 they narrowed the rating gap between healers, and then saw long queues at high rating [summary].
  - **Leavers** first lost only visible rating, which was too weak; from January 2023 also the hidden one, and finished rounds count for the others [ShuffleJan].
- **Battleground Blitz** (10.2.0 as a brawl, rated from 11.0.0, 2024-07-23): 8v8 alone or as a pair, faster rules. Special rules on one map caused stalemates and were reverted in 12.0.0 [Blitz] [P12.0.0].
- **Avoiding the queue:** missing a solo queue costs one minute, growing, for the whole account (12.1.0). Blizzard said: against win trading [P12.1.0].
- **Rating drifts.** December 2023: Blizzard said there is no cap; the top follows from the population and from too little inflation [RatingDec]. October 2024: arenas inflated more, solo most [RatingOct]. 2026: raised again, and the top rank moved from 2400 to 2300 [Hot12] [P12.0.0].
- **Titles at fixed ratings** (1400, 1600, 1800, 2100, 2400) since 8.0.1. Blizzard said the old number was opaque and titles came only after the season [Rating8]. *Contradiction inside their system [guess]:* fixed lines need a stable scale, and it never was.
- **Openness:** matchmaking value on the scoreboard (announced for 10.0.5) [ShuffleJan].
- **Roles** are chosen when queueing for battlegrounds since 5.3.0 [RBG]. **Rewards** became predictable again in 8.0.1: a weekly chest and a currency, after complaints about chance [Rating8].
- **Talents that work only in PvP:** 7.0.3 had to be earned, which left new players weaker; 8.0.1 gave them with levels for that reason [PvPTalent].

## 9. Addons in Midnight

**Aim.** Blizzard said addons shall not give an advantage in combat, but may still change how everything looks. They had to design fights around addons, which made the game worse without them [Philosophy].

**How.** A function may return a *secret*: an addon may store it and hand it to a widget, but not compare it, calculate with it, or use it as a key. A widget that received one answers with secrets too, and so do widgets anchored to it [Secret].

**What an addon can no longer know** (version 12.1.7, from the function documentation [Mirror] and [Secret]):

| Subject | When |
|---|---|
| Health, missing health, shields, expected healing; arena opponent's specialisation; what has stunned or silenced you | Always |
| Others' casts; normal powers such as mana, energy and rage | Always, with single spells and powers exempt |
| Auras and cooldowns, also your own | In combat and in the whole PvP match, with single spells exempt |
| Scoreboard of players; chat lines; sending messages between addons | While a PvP match runs |
| Combat log | Gone as data. The text window remains, unreadable to code |
| Creature names, ids and health limits | In instances, or when the unit is not a player |

**Still open:** own casts, combo points and similar, players' names in PvP, highest health and power of players, sizes, colours, places, textures [Secret] [Addons12].
The 6,681 documented functions contain 19 that always return secrets and 240 that do so on a condition (our text count).

**What Blizzard built instead:** cooldown manager, damage meter, boss timeline and warnings, marked casts on nameplates, diminishing returns on arena frames, raid frames in three layouts, spoken alerts, and widgets that draw a bar, a timer or a colour curve from a secret value [Philosophy] [Addons12] [Notes12].

**The limit of it [guess]:** this only stops addons. A modified client still reads everything the server sent. What a player must not know may never be sent.

## 10. Engine, as far as told

| Area | Patch, date | What Blizzard said |
|---|---|---|
| File storage CASC replaced MPQ | 6.0.2 | MPQ was far beyond its purpose. Files found by content: no duplicates, self-repair, patches without double space, data fixed while running, streaming [CASC] |
| Player models redone | 6.0.2 | Fit newer races while keeping character [Models]. Press: gnome 956 to 5,408 polygons, 130 to 196 bones [summary]. Faces adjusted again in 6.1.0 |
| DirectX 12; drawing prepared by several threads | 8.0.1; 8.1.0 (2018-12-11); DirectX 11 too in 8.1.5 (2019-03-12) | The old path with one thread was kept for compatibility and is called the slowest [Graphics]. Press measured up to 25% on a test server [summary] |
| Flying with momentum (dragonriding, then skyriding) | 10.0 | Speed from diving and turning, as a movement mode of its own [Skyriding] |

Not told publicly, as far as I found: how animation is blended today, how game logic is split over threads, or the server's tick.

# Part B. The modern interface code, measured

No `BlizzardInterfaceCode` folder exists on this machine, so I used a public mirror of the export [Mirror] and counted with my own script. "Modern" = retail and shared files, without the Classic versions and without generated documentation.
Folders without a version name are counted as retail, so the total is slightly too high. 3.3.5a numbers are from audit 10 §10 and §16.

| | 3.3.5a | 12.1.7 | |
|---|---:|---:|---|
| Lua + XML lines | 228,739 | about 855,500 | 3.7 times |
| XML share | 47% | 25% | Layout moves into code and templates |
| Parts (folders) | FrameXML, GlueXML, some addons | 353 | Nearly all is split into small units with dependencies |
| Engine functions / events | 2,911 / 606 | 6,681 / 1,821 documented | Counted differently |
| Per-frame handlers | about 270 | 831 places in the text | Still there, less per line |

| Lines | 3.3.5a | 12.1.7 | | Lines | 12.1.7 only |
|---|---:|---:|---|---|---:|
| Action bars | 3,166 | 10,024 | | Gamepad | 22,492 |
| Unit frames, buffs | 6,149 | 27,116 | | Tutorials | 19,692 |
| Combat text | 665 | 766 | | Edit mode | 14,576 |
| Options | 17,725 | 18,786 | | Cooldown manager | 9,898 |
| PvP windows | 7,655 | 7,338 | | Nameplates | 4,432 |
| Chat | 12,208 | 20,292 | | Damage meter | 3,368 |

**What they reorganised**
1. **Behaviour as mixins.** About 3,700 named tables of functions (all versions) are copied into widgets. XML names the mixin, and handlers name a method: 6,150 by method against 2,251 with code inside the XML.
2. **Parts by key.** 18,234 parts are reached through their parent; 9,405 elements have a name. In 3.3.5a joined global names were the rule.
3. **Shared library.** About 65,000 lines of common templates and helpers, used by both login and game. Audit 10's flaw 8, two copies, is gone.
4. **Lists.** A data source holds rows and announces changes; the scroll box creates only visible rows and reuses them; list, grid and tree are separate views. About 7,800 lines in all.
5. **Own events** between screens through a registry with named events, beside the engine's.
6. **Settings as definitions.** Category, setting, type, text. Same size as before, but only 1,740 lines are XML, and one screen serves keyboard, graphics and accessibility.
7. **Security:** 15 parts (shop, aura widgets, combat log and others) run in a separate script world. The restricted language for addons is about as large as in 2010: 4,821 lines. Secrets came on top.
8. **Work moved from script into the engine:** smooth bars, timer bars and number formatting in 2025 [Notes12], rounding to pixels and number helpers in 12.1.5 [Notes1215].

**What this says about our plan [guess].** Points 1 to 4, 6 and 8 confirm audit 10: parts by key, live widgets in D, reusing lists, settings as data. Two things are missing there: **a data source separate from the list widget**, with sorting and
change events, and **options described by one table** that also feeds search. Both are small now.

# Part C. What we should adopt

"Numbers" = would it change 3.3.5a numbers or rules? If yes it goes to `data/tuning`, never `data/baseline`. "Prepare" = build so that a later change is one row; the baseline value stays 3.3.5a.

| # | Change | When | Reason | Numbers | Touches |
|---|---|---|---|---|---|
| 1 | Queue for next ability, 400 ms, **newest press wins** | Start | Takes latency out of the rhythm; Blizzard's first version without replacing failed | Yes | `game`, tuning |
| 2 | Cast on key press | Start | Saves the length of a key press each time | No | `platform`, `client` |
| 3 | No 400 ms groups | Start | Plainly more responsive. Same-tick trades get a rule instead | Yes, a rule | `game`, `server` |
| 4 | Loss of control banner | Start | Cheap, and answers "why can I not act?" | No | `client`, `uimodel` |
| 5 | Diminishing returns visible | Start | Fairness: a hidden rule both sides must know. The client has the table | No | `uimodel`, `client` |
| 6 | Wasted interrupt visible | Start | One event; needed for the fight test too | No | `game` events, `client` |
| 7 | Scripts bind values without reading them | Start | Cheap in the first version of `uimodel`, impossible once addons exist | No | `uimodel`, `uiscript` |
| 8 | Data source for lists; options as one table | Start | Every later screen uses them | No | `ui`, `client` |
| 9 | Positions of screens as data | Start; editor later | An edit mode is then only an editor | No | `ui`, `client` |
| 10 | Colours by meaning, chosen by the player | Start | Audit 10 §23; filters on top later | No | `ui` |
| 11 | Teams not tied to faction | Start | Half the queue time problem disappears | No | `game`, `server` |
| 12 | Personal rating, hidden value shown after the match | First public arena | Works for people without a fixed team; openness costs nothing | Yes, a rule | `server`, `store` |
| 13 | Leaving costs full rating; others are scored for finished rounds | First public arena | Blizzard needed two tries | Yes, a rule | `server` |
| 14 | Equal gear in arena | Start, as our loadouts | We have fixed loadouts already. Do not add gear differences before the fight is fun | No | `content` |
| 15 | Practice against bots | After the slice | Needed for teaching, and for testing with few players | No | `game`, `apps` |
| 16 | No snapshotting | Prepare; change later | One flag for each periodic effect. Today: fixed at application | Yes | `game` |
| 17 | Combo points on the rogue | Prepare; change later | One value: held by target or self. Likely the first change players would thank us for | Yes | `game`, `uimodel` |
| 18 | Interrupts always hit | Later, early on the list | Luck in the most timed action. With gear at the hit cap the gain is small | Yes | tuning |
| 19 | Immune after 2 controls; 20 s reset; fewer groups | Later | Strongest evidence of all, but first measure our own rounds (audit 11 §7) | Yes | tuning: steps, groups, reset |
| 20 | Weaker slows | Later | Same; one number for each spell | Yes | tuning |
| 21 | Hit and expertise removed | Later | Fits audit 1's question about ratings; pointless with fixed loadouts | Yes | tuning |
| 22 | Resilience replaced by one rule for all | Later | See section 2; decide together with gear | Yes | tuning |
| 23 | Dampening | Later, with healers | Useless before healing exists. Make it an aura given by the match mode | Yes | `match_modes` in tuning |
| 24 | Precognition, reward for faking a cast | Later | Good counterplay, but a new mechanic | Yes | tuning |
| 25 | Big cooldowns on the global cooldown | No, for now | Players disliked the slower feel [summary], and the 3.3.5a kits are built without it | Yes | - |
| 26 | Solo queue | Later, **without required roles** | Healer shortage decides the queue time; one population makes it worse | No | `server` |
| 27 | Small fast battleground (8v8) | Later | Fits a small population better than 40v40. Copy the size, not special rules for single maps | Yes | `match_modes` |
| 28 | Titles at fixed rating | Later | First let rating settle, or use share of players instead of fixed lines | Yes | `server` |
| 29 | Damage meter, cooldown manager, own resource bar | Later | All can be built from events we already send | No | `client` |
| 30 | Interact key, target in front of you, spoken alerts, filters | Later | Good accessibility, each stands alone | No | `client` |
| 31 | Low latency mode, drawing prepared by several threads | Later | Measure first; belongs to audit 9 | No | `gpu`, `render` |
| 32 | Content found by hash | With the patcher | Solves duplicates and repair; useless before we ship updates | No | `assets` |
| 33 | One-button rotation | No; highlight later for practice | In a PvP game it plays the game for you | No | - |
| 34 | PvP-only talents and "in PvP" numbers | No | Our game is PvP; the plain number is the PvP number. Creatures get the exception | - | - |
| 35 | Shards and cross-realm zones | No | One population, and matches are separate areas already | - | - |
| 36 | Flying with momentum, boss timeline, reforging, PvP power | No | Nothing in arenas or battlegrounds needs them | - | - |

**If only three things are done now:** 1 (with replacing), 5 and 7.

**Rule for same-tick trades (3).** With 60 ticks a second two controls rarely meet, and one will win by order. Suggestion: effects from different units in one tick are all worked out from the state at the start of the tick,
then applied. Both polymorphs then land, on purpose, and nobody wins by unit number. Audit 11 §5 asks for a fair order; this is one.

# Part D. Against our other audits

| Audit | What it says | What I found |
|---|---|---|
| 11 §4, point 6 | The queue came in 4.0.3 | The *setting* did. Blizzard discussed the queue in the beta before, and an addon author dates it to 4.0.1. Its conclusion stands: not 3.3.5a, so `queueMs` leaves `data/baseline`. The file even says "queueMs is ours" |
| 11 §4 | Says nothing about a second press while one waits | It must replace the first. This was Blizzard's own first mistake |
| 11 §5 | "We never group" | Agreed, but 3.3.5a most likely did. This is a **deliberate difference from 3.3.5a** and should be written down as one. Only the Classic change is confirmed first-hand |
| 11 §5 and 7 §17.4 | 11: numbers wait for contact, at most 200 ms. 7: up to 700 ms for white swings, ability numbers at once | **They contradict each other.** Modern sources do not settle it. Measurement 3 and 4 will |
| 7 §17.1 and 11 §13.1 | Own instant attacks start on the key press | Agree with each other. I found nothing on whether modern WoW does it |
| 7 | Nothing on newer animation | 7.0.3 redid attack animation, effects and sound as a goal of its own. The 3.3.5a clips are a floor, not a target |
| 10 §6, §27.2 | 3.3.5a casts on release; choose press | Modern default is press |
| 10 §15 | One colour-blind switch | Still exists beside the filters of 6.1.0; both are used together |
| 10 §18, §28 | Newer code not looked at | Part B. The plan holds; add data sources and options as a table |
| 8 §4.2 | `AuraChanged` carries enemies' durations as a rules setting | Modern WoW shows them to the player and hides them from addons. Suggest the same. Diminishing returns need no message if the client works them out from the same table |
| 8 §7.4 | One version check for each kind of connection | Same direction as JAM's negotiation; no conflict |

# Part E. Measuring the real 3.3.5a

**A warning first.** Blizzard no longer runs 3.3.5a. The old client can be measured against any server, but **everything the server decides would only measure an emulator**, and our numbers come from emulators already. Wrath Classic
is Blizzard's, but probably has newer rules for timing [guess]. So: client questions by playing, server questions from **arena videos of 2009 and 2010** and old combat logs. Below, **C** = client, **S** = server.

**Setup.** A person plays normally. Screen recorded at 120 frames a second or more with the pressed keys visible in the picture, sound on, `/combatlog` on (it writes milliseconds), frame rate fixed. Delay added in the network, not in the game: 0, 100, 200 ms. Same two characters, gear and place. A second
person notes times without knowing what is expected. Twenty repeats each unless stated.

| # | Question | How | Confirms or corrects |
|---|---|---|---|
| 1 C | From key down and from key up: when do the button, click sound, global cooldown, pose and cast bar change? | Fireball, at each delay | Audit 11 §4, audit 10 (release) |
| 2 C | Does the cast bar start late and end at launch? | Compare bar with the log line, at each delay | Audit 11 §4-5; our predicted bar |
| 3 C | White swing: log time, health change, contact, number, sound | 50 swings, slow and fast weapon | Audit 7 (0.30-0.67 s), the contradiction above |
| 4 C | Sinister Strike and Eviscerate: the same | Standing and running | Audit 7 §8, audit 11; whether the legs stop |
| 5 C | Missile: time from hand to target at 10, 20, 30 yards and on a running target | Frame count | Audit 11, the factor of two |
| 6 C | Speeds: run, back, sideways, turn, jump height and time, falling | Between marked points, 10 repeats | `movement` in baseline, audit 3 |
| 7 C | Press again and again at the end of the global cooldown: how much is lost? | Gap between casts, 50 each delay | No queue; what our queue gives |
| 8 S | Diminishing returns: 100, 50, 25, 0 and the real reset (15 s or 15-20?) | Old arena videos with visible timers, at least 30 chains | `diminishing_groups`. Wiki says Classic varies between 15 and 20 s; we use 15 |
| 9 S | Two controls at once: how often do both land, how far apart? | Old arena videos, frame by frame | The 400 ms groups, decision 2 |
| 10 S | Miss, dodge, critical hits and damage with known gear | Old logs, at least 2,000 swings; 5% is then known to about 1% either way | Audit 1, `combat_rules`, resilience |

Start with 1, 3 and 8. The first two cost an evening; the third can change a number we use in every fight.

# Part F. Decisions and limits

## Open decisions for the user

1. **Move `queueMs` to `data/tuning`, newest press wins?** *Suggestion: yes.*
2. **No 400 ms groups, and same-tick effects all land?** A stated difference from 3.3.5a. *Suggestion: yes.*
3. **Show diminishing returns, control banner and wasted interrupts from the first slice?** 3.3.5a shows none of them. *Suggestion: yes; no number changes.*
4. **Scripts may show secret values but not read them?** *Suggestion: yes, as a rule of `uimodel` now, even though addons are not open.*
5. **Prepare combo points and snapshotting as switches, with 3.3.5a values?** *Suggestion: yes. Change neither before the fun test.*
6. **What is the first tuning package after the fun test?** *Suggestion: interrupts that always hit, combo points on the rogue, immune after two controls; one at a time, measured.*
7. **Who plays and records measurements 1, 3 and 8?** *Suggestion: one evening, two people.*

## Not checked

- No client was run; every statement about feel is Blizzard's, a player's or mine, and marked.
- **Patch notes are mostly read through warcraft.wiki.gg,** which players edit. Patch dates are for North America. Posts on Discord are quoted from that wiki.
- **[summary] lines** were not opened: reasons for the 8.0.1 global cooldown, hunters casting while moving, polygon counts, the 25%, Reflex, chat read aloud, the healer rating gap, newer dampening values.
- **Not found:** why templates were dropped, when cast on press became the default, the modern tick rate, modern animation blending, a developer's own text on the 2014 batching change, 3v3 dampening today.
- The GDC talks on JAM and on the servers: only their descriptions. The talks were not seen.
- The interface mirror is run by a private person. I trusted it without comparing it with a client. Counts are text searches; "retail" was decided by folder names. I read structure, not every file.
- What addons cannot read changes in nearly every patch. This is 12.1.7.
- Audits 9 (rendering) and 12 (gear) were being written at the same time and were not compared. Audits 1 to 6 only by text search.
- Emulators' 15 s reset against the wiki's "15 to 20 s" for Classic is open. That sentence is about Classic, perhaps not about 3.3.5a.
- Whether any of this is fun in *our* game. Blizzard's reasons come from a game with 13 classes, healers and raids.

## Sources
- [P5.0.4](https://warcraft.wiki.gg/wiki/Patch_5.0.4) · [P5.1.0](https://warcraft.wiki.gg/wiki/Patch_5.1.0) · [P6.0.2](https://warcraft.wiki.gg/wiki/Patch_6.0.2) · [P7.0.3](https://warcraft.wiki.gg/wiki/Patch_7.0.3)
- [P9.2.5](https://warcraft.wiki.gg/wiki/Patch_9.2.5) · [P12.0.0](https://warcraft.wiki.gg/wiki/Patch_12.0.0) · [P12.1.0](https://warcraft.wiki.gg/wiki/Patch_12.1.0) · [Pushback](https://warcraft.wiki.gg/wiki/Pushback)
- [Queue2010](https://www.engadget.com/2010/10/08/global-cooldown-rework-in-cataclysm/) · [QueueAddon](https://www.wowinterface.com/downloads/info18801.html) · [QueueCVar](https://warcraft.wiki.gg/wiki/CVar_SpellQueueWindow) · [QueueOld](https://warcraft.wiki.gg/wiki/CVar_maxSpellStartRecoveryoffset)
- [KeyDown](https://warcraft.wiki.gg/wiki/CVar_ActionButtonUseKeyDown) · [HUD10](https://worldofwarcraft.blizzard.com/en-us/news/23841481) · [Access10](https://worldofwarcraft.blizzard.com/en-us/news/23876525/) · [Aspect](https://warcraft.wiki.gg/wiki/Animal_Aspects)
- [GCD8](https://us.forums.blizzard.com/en/wow/t/bfa-alpha-gcd-changes/13035) · [Assist](https://worldofwarcraft.blizzard.com/en-us/news/24205457) · [Counterspell](https://warcraft.wiki.gg/wiki/Counterspell) · [Interrupt](https://warcraft.wiki.gg/wiki/Interrupt)
- [Reforging](https://warcraft.wiki.gg/wiki/Reforging) · [Versatility](https://warcraft.wiki.gg/wiki/Versatility) · [Resilience](https://warcraft.wiki.gg/wiki/PvP_Resilience) · [Power](https://warcraft.wiki.gg/wiki/PvP_Power)
- [DR](https://warcraft.wiki.gg/wiki/Diminishing_returns) · [Precog](https://warcraft.wiki.gg/wiki/Precognition) · [PvPTalent](https://warcraft.wiki.gg/wiki/PvP_talent) · [Dampening](https://warcraft.wiki.gg/wiki/Dampening)
- [PvPGear](https://warcraft.wiki.gg/wiki/PvP_item_level) · [LegionPvP](https://worldofwarcraft.blizzard.com/en-us/news/19994381) · [Template](https://us.forums.blizzard.com/en/wow/t/why-was-stat-normalization-removed/149926) · [Combo](https://warcraft.wiki.gg/wiki/Combo_point)
- [Vanish](https://warcraft.wiki.gg/wiki/Vanish) · [PoM](https://warcraft.wiki.gg/wiki/Presence_of_Mind) · [CheapShot](https://warcraft.wiki.gg/wiki/Cheap_Shot) · [Batch](https://us.forums.blizzard.com/en/wow/t/942908/1)
- [Batch2014](https://us.forums.blizzard.com/en/wow/t/25038) · [AhnQiraj](https://worldofwarcraft.blizzard.com/en-us/news/23504702) · [Launch10](https://www.wowhead.com/news=330386) · [JAM](https://gdcvault.com/play/1017733/)
- [CRZ](https://warcraft.wiki.gg/wiki/Cross-realm_zones) · [Shard](https://warcraft.wiki.gg/wiki/Sharding_%28term%29) · [Colour](https://worldofwarcraft.blizzard.com/news/17964863) · [Speech](https://worldofwarcraft.blizzard.com/en-us/news/23691035/)
- [Cooldowns](https://warcraft.wiki.gg/wiki/Cooldown_Manager) · [UI12](https://worldofwarcraft.blizzard.com/news/24223311) · [Nameplates](https://warcraft.wiki.gg/wiki/Nameplates) · [Addons12](https://worldofwarcraft.blizzard.com/en-us/news/24244638)
- [Exile](https://warcraft.wiki.gg/wiki/Exile%27s_Reach) · [Training](https://warcraft.wiki.gg/wiki/Training_Grounds) · [Shuffle](https://warcraft.wiki.gg/wiki/Solo_Shuffle) · [ShuffleDec](https://us.forums.blizzard.com/en/wow/t/solo-shuffle-update-december-16/1450825)
- [ShuffleJan](https://eu.forums.blizzard.com/en/wow/t/solo-shuffle-update-6-january/420159/1) · [Blitz](https://warcraft.wiki.gg/wiki/Battleground_Blitz) · [RatingDec](https://us.forums.blizzard.com/en/wow/t/1743224) · [RatingOct](https://us.forums.blizzard.com/en/wow/t/1990291/1)
- [Hot12](https://worldofwarcraft.blizzard.com/en-us/news/24276957) · [Rating8](https://worldofwarcraft.blizzard.com/en-us/news/21881588) · [RBG](https://warcraft.wiki.gg/wiki/Rated_battlegrounds) · [Philosophy](https://worldofwarcraft.blizzard.com/en-us/news/24246290)
- [Secret](https://warcraft.wiki.gg/wiki/Secret_Values) · [Notes12](https://warcraft.wiki.gg/wiki/Patch_12.0.0/API_changes/notes) · [Notes1215](https://warcraft.wiki.gg/wiki/Patch_12.1.5/API_changes/notes) · [CASC](https://worldofwarcraft.blizzard.com/en-us/news/13645405)
- [Models](https://warcraft.wiki.gg/wiki/Player_character_revamp) · [Graphics](https://us.forums.blizzard.com/en/wow/t/121541) · [Skyriding](https://warcraft.wiki.gg/wiki/Skyriding) · [Mirror](https://github.com/Gethe/wow-ui-source)

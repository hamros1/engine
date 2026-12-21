# Audit 13: what WoW changed after 3.3.5a, and what we should adopt

Which rules, screens and services Blizzard changed between 2010 and patch 12.1.7 (August 2026), why, and which of it fits our game.
Used today: queueing up to 400 ms early, casting on key press, no 400 ms groups and equal gear. Part C says what is built and what is not.

**How to read this.** Labels such as [P6.0.2] are links in the list at the end; "P" is a patch page on warcraft.wiki.gg, which quotes Blizzard's notes. **Blizzard said** = their own words, read by me, sometimes
through that wiki. **[summary]** = seen only in a search summary, page not opened. **[guess]** = my conclusion. No game was started.

## Summary

1. **They cut control in PvP again and again**, in 2014 and twice in 2026, each time because players could not act. That is the strongest design signal in this report.
2. **They made the game answer sooner:** queueing after instants, shorter batching, casting on key press.
3. **They removed the numbers that only repay a penalty:** hit, expertise, resilience, PvP power.
4. **The game itself now shows what addons used to:** loss of control, diminishing returns, wasted interrupts, dangerous casts.
5. **Pushback was not removed.** The 3.0.2 rule is still described as current [Pushback].

# Part A. What changed

## 1. Casting

| Change | Patch, date | Why, and source |
|---|---|---|
| **Queue after instant abilities.** The client can submit a request before the global cooldown ends | Cataclysm beta, 2010 | Wrath already allowed early requests during longer casts. Blizzard discussed waiting for the GCD, adjusting the window and replacing a queued action [Queue2010]. See [timing evidence](spell-queue-335a.md) |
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

Blizzard tried a ceiling (5.3.0), a floor with items that become stronger in PvP (6.0.2) and fixed templates for each specialisation (7.0.3), where one item level gave 0.1% [PvPGear] [LegionPvP].
8.0.1 dropped the templates. **I found no reason in Blizzard's own words**; forum users say gear had lost its meaning [Template] [summary]. We have equal gear, so only looks and rank can be rewards.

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
- **Load.** For 1,500 players in one place Blizzard dropped facing updates, sent movement less often and sent auras in groups [AhnQiraj]. SERVER.md has this already.
- **Launch of 2022:** a hidden-data feature marked its records as changed when they were not, and the server redid the work over a hundred times a second [Launch10]. *Lesson:* count how often each recalculation runs, and alarm on it.
- **Sharing players:** cross-realm zones against empty areas (5.0.4) [CRZ]; shards against full ones (6.0.2), first built in three days during the launch [Shard]. Mixed-faction groups in rated PvP: 9.2.5, 2022-05-31 [P9.2.5].

## 7. Screens, settings and teaching

| Change | Patch, date | Why, and source |
|---|---|---|
| **Banner for loss of control:** what, and how long | 5.1.0, 2012-11-27 | [P5.1.0] |
| Colour filters for three kinds of colour blindness, with strength | 6.1.0, 2015-02-24 | [Colour] |
| Nameplates rebuilt; own resource under the character; better attack animation, effects and sound | 7.0.3 | [P7.0.3] |
| **Edit mode:** move and size nearly everything, layouts per specialisation, share as text. Interact key, automatic target in front of you, narrower field of view against motion sickness | 10.0.0 and 10.0.2, 2022 | Blizzard said: less clutter, fits each player, accessible; many never install addons [HUD10] [Access10] |
| Cooldown manager | 11.1.5, 2025-04-22; arranged freely 11.2.5 | [Cooldowns] |
| Damage meter counted on the server; nameplates that mark dangerous casts and control; own resource bar free from the nameplate | 12.0.0 and 12.0.1, 2026 | Blizzard said the game, not an addon, should tell you this [UI12] [Nameplates] |
| Spoken combat alerts (health, resource, target) | 12.0.0 | Blizzard said: accessibility addons must not lose out [Addons12] |
| **Practice battlegrounds against bots;** 3v3 arena against bots | 12.0.0; 12.1.0 | Blizzard said: learn the maps and how classes work in them without meeting veterans [Training] [P12.1.0] |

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

Blizzard said addons shall not give an advantage in combat, but may still change how everything looks [Philosophy]. A function may return a *secret*: an addon may hand it to a widget,
but not compare it, calculate with it or read it back [Secret]. Health, others' casts, auras and cooldowns in a PvP match are secret; own casts, combo points and names are open. The combat log is gone as data.

**The limit of it [guess]:** this only stops addons. A modified client still reads everything the server sent. What a player must not know may never be sent.

# Part B. The modern interface code, measured

About 855,500 lines of Lua and XML against 228,739 in 3.3.5a, counted in a public mirror [Mirror]. What it confirms for our own interface: parts reached by key and not by global name,
lists with a data source that is separate from the list widget and reuses rows, options described by one table, and smooth bars and timers done in the engine and not in script.

# Part C. What we should adopt

"Numbers" = would it change 3.3.5a numbers or rules? If yes it goes to `data/tuning`, never `data/baseline`, and the user decides.

**Built**

| # | Change | Where |
|---|---|---|
| 1 | Queue for the next ability, 400 ms, the newest eligible press wins | `queueMs` in `data/tuning`, `game/cast_.d` |
| 2 | Cast on key press | `client/input/actions.d` |
| 3 | No 400 ms groups. Within a tick another unit goes first each time | `inTurn` in `game/step.d` |
| 14 | Equal gear | Fixed loadouts for each class |
| 15 | Practice against a partner that casts and feints. No real bots yet | `apps/studio/practice.d` |

**Not built, small, and it concerns the fight now**

| # | Change | Reason | Numbers |
|---|---|---|---|
| 4 | Loss of control banner | Answers "why can I not act?" | No |
| 5 | Diminishing returns visible | A hidden rule both sides must know. Today only a fully blocked control shows "Immune" | No |
| 6 | Wasted interrupt visible | An interrupt that hits nobody casting shows nothing special today | No |

**Later**

| # | Change | When, and why | Numbers |
|---|---|---|---|
| 7 | Scripts bind values without reading them | Before any addon exists; very expensive afterwards | No |
| 8, 9 | Data source for lists, options as one table, positions of screens as data | With the interface of step 5 | No |
| 10, 30 | Colours by meaning, chosen by the player; filters, spoken alerts | Step 5 | No |
| 12 | Personal rating, hidden value shown after the match | First public arena | Yes, a rule |
| 13 | Leaving costs full rating; others are scored for finished rounds | First public arena. Blizzard needed two tries | Yes, a rule |
| 18 | Interrupts always hit | Lash is a melee ability here, so it can miss, be dodged or parried. Luck in the most timed action | Yes |
| 19 | Immune after 2 controls; 20 s reset; fewer groups | Strongest evidence of all, but first measure our own rounds ([audit 11 §7](audit-11-feel.md#7-is-the-fight-fun)) | Yes |
| 20 | Weaker slows | Same; one number for each spell | Yes |
| 23 | Dampening | Useless before healing exists | Yes |
| 24 | Precognition, a reward for faking a cast | Good counterplay, but a new mechanic | Yes |
| 26 | Solo queue **without required roles** | A shortage of healers decides the queue time | No |
| 28 | Titles at a share of players instead of fixed ratings | Fixed lines need a stable scale | Yes |
| 29 | Damage meter, cooldown manager | Built from events we already send | No |

**No:** big cooldowns on the global cooldown (25, players disliked it [summary]), a one-button rotation (33), PvP-only numbers (34, our plain number is the PvP number), shards (35), flying (36).
Snapshotting (16) and combo points on the player (17) concern only WoW's Rogue and Mage, which are not developed further, unless one of our periodic effects needs a rule.

# Part D. Against our other audits

- **Batching.** 3.3.5a most likely grouped actions in 400 ms [guess]. Not doing so is a **deliberate difference**.
- **When the number shows.** Settled: white swings wait for the marker, ability numbers show at once ([audit 7 §17](audit-7-animation.md#17-decisions)).
- **Diminishing returns** need no message of their own if the client works them out from the same table and the controls it saw [guess].

# Part E. Measuring the real 3.3.5a

**A warning first.** Blizzard no longer runs 3.3.5a. The old client can be measured against any server, but **everything the server decides would only measure an emulator**, and our numbers come from emulators already. Wrath Classic
is Blizzard's, but probably has newer rules for timing [guess]. So: client questions by playing, server questions from **arena videos of 2009 and 2010** and old combat logs. Below, **C** = client, **S** = server.

**Setup.** A person plays normally. Screen recorded at 120 frames a second or more with the pressed keys visible in the picture, sound on, `/combatlog` on (it writes milliseconds), frame rate fixed. Delay added in the network, not in the game: 0, 100, 200 ms. Same two characters, gear and place. A second
person notes times without knowing what is expected. Twenty repeats each unless stated.

| # | Question | How | Confirms or corrects |
|---|---|---|---|
| 1 C | From key down and from key up: when do the button, click sound, global cooldown, pose and cast bar change? | Fireball, at each delay | Audit 11 §4, audit 10 (release) |
| 2 C | Does the cast bar start late and end at launch? | Compare bar with the log line, at each delay | Audit 11 §4-5; our predicted bar |
| 3 C | White swing: log time, health change, contact, number, sound | 50 swings, slow and fast weapon | Audit 7 (0.30-0.67 s) |
| 4 C | Sinister Strike and Eviscerate: the same | Standing and running | Audit 7 §8, audit 11; whether the legs stop |
| 5 C | Missile: time from hand to target at 10, 20, 30 yards and on a running target | Frame count | Audit 11, the factor of two |
| 6 C | Speeds: run, back, sideways, turn, jump height and time, falling | Between marked points, 10 repeats | `movement` in baseline, audit 3 |
| 7 C | When does the client send a second action? | Try one input at a time around the GCD and cast end, after an instant and a long cast. Record send, start, refusal and cast ID | Local timing only. Use [historical evidence](spell-queue-335a.md) for the server |
| 8 S | Diminishing returns: 100, 50, 25, 0 and the real reset (15 s or 15-20?) | Old arena videos with visible timers, at least 30 chains | `diminishing_groups`. Wiki says Classic varies between 15 and 20 s; we use 15 |
| 9 S | Two controls at once: how often do both land, how far apart? | Old arena videos, frame by frame | The 400 ms groups, decision 2 |
| 10 S | Miss, dodge, critical hits and damage with known gear | Old logs, at least 2,000 swings; 5% is then known to about 1% either way | Audit 1, `combat_rules`, resilience |

Start with 1, 3 and 8. The first two cost an evening; the third can change a number we use in every fight.

# Part F. Decisions and limits

## Decisions and open questions

1. **Show diminishing returns, a control banner and wasted interrupts?** 3.3.5a shows none of them. *Suggestion: yes; no number changes.*
2. **What is the first tuning package after the fun test?** *Suggestion: interrupts that always hit, then immune after two controls; one at a time, measured.*
3. **Who plays and records measurements 1, 3 and 8?** *Suggestion: one evening, two people.*

## Not checked

- No client was run; every statement about feel is Blizzard's, a player's or mine, and marked.
- **Patch notes are mostly read through warcraft.wiki.gg,** which players edit. Patch dates are for North America. Posts on Discord are quoted from that wiki.
- **[summary] lines** were not opened: reasons for the 8.0.1 global cooldown, hunters casting while moving, the healer rating gap, newer dampening values.
- **Not found:** why templates were dropped, when cast on press became the default, the modern tick rate, a developer's own text on the 2014 batching change, 3v3 dampening today.
- The interface mirror is run by a private person. I trusted it without comparing it with a client. Counts are text searches; "retail" was decided by folder names. I read structure, not every file.
- Emulators' 15 s reset against the wiki's "15 to 20 s" for Classic is open. That sentence is about Classic, perhaps not about 3.3.5a.
- Whether any of this is fun in *our* game. Blizzard's reasons come from a game with 13 classes, healers and raids.

## Sources
- [P5.0.4](https://warcraft.wiki.gg/wiki/Patch_5.0.4) · [P5.1.0](https://warcraft.wiki.gg/wiki/Patch_5.1.0) · [P6.0.2](https://warcraft.wiki.gg/wiki/Patch_6.0.2) · [P7.0.3](https://warcraft.wiki.gg/wiki/Patch_7.0.3)
- [P9.2.5](https://warcraft.wiki.gg/wiki/Patch_9.2.5) · [P12.0.0](https://warcraft.wiki.gg/wiki/Patch_12.0.0) · [P12.1.0](https://warcraft.wiki.gg/wiki/Patch_12.1.0) · [Pushback](https://warcraft.wiki.gg/wiki/Pushback)
- [Queue2010](https://www.engadget.com/2010-10-08-global-cooldown-rework-in-cataclysm.html) · [QueueOld](https://warcraft.wiki.gg/wiki/CVar_maxSpellStartRecoveryoffset) · [KeyDown](https://warcraft.wiki.gg/wiki/CVar_ActionButtonUseKeyDown) · [HUD10](https://worldofwarcraft.blizzard.com/en-us/news/23841481)
- [Access10](https://worldofwarcraft.blizzard.com/en-us/news/23876525/) · [Aspect](https://warcraft.wiki.gg/wiki/Animal_Aspects) · [GCD8](https://us.forums.blizzard.com/en/wow/t/bfa-alpha-gcd-changes/13035) · [Assist](https://worldofwarcraft.blizzard.com/en-us/news/24205457)
- [Counterspell](https://warcraft.wiki.gg/wiki/Counterspell) · [Interrupt](https://warcraft.wiki.gg/wiki/Interrupt) · [Reforging](https://warcraft.wiki.gg/wiki/Reforging) · [Versatility](https://warcraft.wiki.gg/wiki/Versatility)
- [Resilience](https://warcraft.wiki.gg/wiki/PvP_Resilience) · [Power](https://warcraft.wiki.gg/wiki/PvP_Power) · [DR](https://warcraft.wiki.gg/wiki/Diminishing_returns) · [Precog](https://warcraft.wiki.gg/wiki/Precognition)
- [PvPTalent](https://warcraft.wiki.gg/wiki/PvP_talent) · [Dampening](https://warcraft.wiki.gg/wiki/Dampening) · [PvPGear](https://warcraft.wiki.gg/wiki/PvP_item_level) · [LegionPvP](https://worldofwarcraft.blizzard.com/en-us/news/19994381)
- [Template](https://us.forums.blizzard.com/en/wow/t/why-was-stat-normalization-removed/149926) · [Combo](https://warcraft.wiki.gg/wiki/Combo_point) · [Vanish](https://warcraft.wiki.gg/wiki/Vanish) · [PoM](https://warcraft.wiki.gg/wiki/Presence_of_Mind)
- [CheapShot](https://warcraft.wiki.gg/wiki/Cheap_Shot) · [Batch](https://us.forums.blizzard.com/en/wow/t/942908/1) · [Batch2014](https://us.forums.blizzard.com/en/wow/t/25038) · [AhnQiraj](https://worldofwarcraft.blizzard.com/en-us/news/23504702)
- [Launch10](https://www.wowhead.com/news=330386) · [CRZ](https://warcraft.wiki.gg/wiki/Cross-realm_zones) · [Shard](https://warcraft.wiki.gg/wiki/Sharding_%28term%29) · [Colour](https://worldofwarcraft.blizzard.com/news/17964863)
- [Cooldowns](https://warcraft.wiki.gg/wiki/Cooldown_Manager) · [UI12](https://worldofwarcraft.blizzard.com/news/24223311) · [Nameplates](https://warcraft.wiki.gg/wiki/Nameplates) · [Addons12](https://worldofwarcraft.blizzard.com/en-us/news/24244638)
- [Training](https://warcraft.wiki.gg/wiki/Training_Grounds) · [Shuffle](https://warcraft.wiki.gg/wiki/Solo_Shuffle) · [ShuffleDec](https://us.forums.blizzard.com/en/wow/t/solo-shuffle-update-december-16/1450825) · [ShuffleJan](https://eu.forums.blizzard.com/en/wow/t/solo-shuffle-update-6-january/420159/1)
- [Blitz](https://warcraft.wiki.gg/wiki/Battleground_Blitz) · [RatingDec](https://us.forums.blizzard.com/en/wow/t/1743224) · [RatingOct](https://us.forums.blizzard.com/en/wow/t/1990291/1) · [Hot12](https://worldofwarcraft.blizzard.com/en-us/news/24276957)
- [Rating8](https://worldofwarcraft.blizzard.com/en-us/news/21881588) · [RBG](https://warcraft.wiki.gg/wiki/Rated_battlegrounds) · [Philosophy](https://worldofwarcraft.blizzard.com/en-us/news/24246290) · [Secret](https://warcraft.wiki.gg/wiki/Secret_Values)
- [Mirror](https://github.com/Gethe/wow-ui-source)

# Audit 6: social, PvP and the client gameplay surface

Read-only source audit, December 2026. Nothing was built or run. Behaviour is described in our own words.

**Reference prefixes.** TC = trinity, AC = azeroth, both relative to `src/server/game`. CM = cmangos, VM = vmangos, both relative to `src/game`. WC = the client, `WoW/Source`. WE = the client's `Engine/Source`. DM = `/home/hampus/dmangos/docs`. ARCH, GP and SRV are our own ARCHITECTURE.md, GAMEPLAY.md and SERVER.md.
**Trust.** Client facts are strong evidence, but come from a decompilation. Emulator numbers are the emulator's, not Blizzard's. "Guess" means the emulator itself says it is unsure, or the emulators disagree.
**Form.** Every system has the same eight points: 1 how it works, 2 client and server, 3 data, 4 flaws, 5 port plan, 6 needs, 7 size, 8 priority.

## Summary
1. **The three UI contracts are the right shape but not enough.** WoW's interface has 722 script events (WC:Ui/Types.h:1448) and roughly 2,000 script functions (my rough grep count). Most of those functions are *questions with parameters*. We have no contract for a question, no events keyed by unit, no answer to an action, and no design for protected actions.
2. **PvP has no data model in our documents.** Match modes, sides, objectives, score, brackets, ratings, seasons and currencies are all missing. In the emulators each battleground is a C++ class, which is the "everything is hardcoded" failure we want to avoid. Around eight objective kinds would cover all the WoW battlegrounds.
3. **Never use faction as match side.** The emulators do, and it causes real bugs (sections 8, 9 and 10).
4. **SRV names an owner only for character data.** Guilds, ratings, match results, friends, calendar, reports and mutes have none.
5. **Tooltips are a rules feature, not a text feature.** WoW has a small formula language on the client that repeats combat maths. We should evaluate tooltips with the same D code as the rules.

# Part A. Social
## 1. Chat, languages and filters

1. **How it works.** Checks, in order: valid type; not the universal language; speaker knows the language; addon messages only on group, guild and whisper types; staff or aura language override; mute; flood; silence aura; 255-byte limit; commands; cut at newline, reject control characters, check links (TC:Handlers/ChatHandler.cpp:60-237). Say and text emotes reach 25 yards, yell 300 (TC:World/World.cpp:1217-1219). Flood: 10 messages with gaps of 1 second or less give a 10 second mute (TC:World/World.cpp:1140-1144; TC:Entities/Player/Player.cpp:20005-20045). Whispers across factions are refused (TC:Handlers/ChatHandler.cpp:310).
2. **Client and server.** The server routes and limits. The client garbles unknown languages from a word table (WC:Ui/ChatFrame.cpp:1250, 2005-2133), hides ignored senders (1534, 1551, 1628) and applies the profanity patterns (911-955).
3. **Data.** Languages, language words, chat types, emotes and profanity patterns are tables. Ranges and flood limits are settings.
4. **Flaws.** (a) The plain text of enemy speech is sent to every client, so a modified client reads it. (b) Staff commands are parsed out of chat text (TC:Handlers/ChatHandler.cpp:190-206), and an anti-cheat answer travels as a guild addon message (185-190): one input path has three meanings. (c) Raid chat sent from inside a battleground goes to the player's outside group without checking that it is a raid (388-400).
5. **Port.** Say, yell and emotes are handled by the area, as they need position. Whisper, group, guild and channel go through a `chat` service. Tables: `chat_types` (range, colour, who may speak), `languages`, `emotes`, `text_filters`. The server garbles and applies ignore *before* sending. Commands are their own packet, never text. Documents: one word in SRV's service list; routing, limits, filters and mutes are **missing**.
6. **Needs.** Presence (3), groups, accounts and roles (15), localisation.
7. **M.** 8. **Slice** for say and party; **core** for whisper, mute and flood. Languages are **later**, and only if factions stay enemies.

## 2. Channels

1. **How it works.** Built-in channels come from data; they have no owner and no join messages (TC:Chat/Channels/Channel.cpp:41-59). Custom ones have an owner, moderators, mute, ban, password and announcements (65-82, 148-831). Zone channels follow the player.
2. **Client and server.** The server holds membership. The client keeps numbered slots and colours.
3. **Data.** `ChatChannels`: flags, faction group, name pattern, shortcut (WC:DB/Rec/ChatChannelsRec.h:15-19).
4. **Flaws.** Ownership of a custom channel by the first person to arrive invites abuse. The voice functions are empty stubs (TC:Chat/Channels/Channel.cpp:811-827, 879-883). Every chat line to a city channel goes to every member, so cost is members times messages.
5. **Port.** Part of the `chat` service, not a new one. Table `channels` (scope: area, map, world; who may speak; rate limit). Documents: **missing**.
6. **Needs.** Chat, areas. 7. **S** for built-in channels, **M** with custom ones. 8. **Core** for area and world channels. Custom channels **later**: groups and guilds cover most uses.

## 3. Friends, ignore, who and presence

1. **How it works.** One row per relation, with flags for friend, ignored and muted, plus a note (TC:Entities/Player/SocialMgr.h:40-45). Limits are 50 friends and 50 ignored (98-99). Who matches words against name, guild and zone, from a cached list, returning 50 by default (TC:Handlers/MiscHandler.cpp:167-293).
2. **Client and server.** The server stores the lists and sends online, offline, area and level changes. The client applies ignore.
3. **Data.** Player data only.
4. **Flaws.** Every login, logout and status change scans all loaded friend lists (TC:Entities/Player/SocialMgr.cpp:259-284). Keep a reverse index instead. Ignore is per character, so a harasser only needs a new character.
5. **Port.** A `presence` service: character name to id, account, area, status and gate. It is the directory that whispers, invites, friends and who all need. Ignore should be per account. Documents: **missing**. SRV never says how a whisper finds its target.
6. **Needs.** Accounts, gate. 7. **M.** 8. **Core**; invites and whispers depend on it.

## 4. Parties, raids, ready check, markers and roles

1. **How it works.** Party 5, raid 40 in 8 subgroups, 8 markers (TC:Groups/Group.h:43-47). If the leader is offline for 2 minutes, lead passes to the first online assistant, else the first online member (TC:Groups/Group.cpp:102-149, 2654-2657). A marker sits on one target, and setting it clears the old place (1636-1655). Assistant, main tank and main assist are member flags (2524-2646). Tank, healer and damage roles exist only through the dungeon finder (2382). Only the leader or an assistant may start a ready check (TC:Handlers/GroupHandler.cpp:667-700).
2. **Client and server.** The server owns membership and sends members' health, power, auras and position to members outside view. The client draws frames and runs the ready-check timer.
3. **Data.** Nearly none. Sizes are constants that should be per mode.
4. **Flaws.** A ready check has **no server state**: answers are broadcast, and the finish is announced by the leader's *client* (TC:Handlers/GroupHandler.cpp:689-712). In battlegrounds a player has a group and an "original group" at once, and code everywhere must choose one (TC:Handlers/ChatHandler.cpp:338-392).
5. **Port.** `groups` service with `Group`, `Member` (subgroup, role, flags) and `ReadyCheck` (deadline, answers). Separate two ideas from the start: a **social group**, and a **match team** made by the match. Roles belong on every group member. Documents: SRV names the service and reserves places for a group; **missing** are the split above, member state across areas, and roles.
6. **Needs.** Presence, areas. 7. **L.** 8. **Core**; a fixed-size party is enough for the slice.

## 5. Guilds and charters

1. **How it works.** 5 to 10 ranks, each with a bit list of rights. 6 bank tabs of 98 slots (TC:Guilds/Guild.h:50-54, 84-106, 183-188). Each rank has a daily money limit and a daily item limit per tab (472-512). Founding: a charter for 10 silver (TC:World/World.cpp:844) with 9 signatures (1029). Arena charters cost 80, 120 or 200 gold (845-847) and need team size minus one signatures (TC:Handlers/PetitionsHandler.cpp:245).
2. **Client and server.** The server owns everything. The client fetches name, emblem and roster on demand and caches them.
3. **Data.** Costs, signatures and tab prices should be data. Rights are fixed bits.
4. **Flaws.** A guild leader cannot delete their character (TC:Handlers/CharacterHandler.cpp:633-638): a rule every character service must know about. The bank is a second inventory with its own move code.
5. **Port.** `guilds` service with `Guild`, `Rank`, `Member`, `BankTab`, `LogEntry`. Replace charters by "a group of N founds it for a price". Documents: named in SRV; **CONTRADICTION**: only `characters` may write character data, but a bank deposit moves an item from a character to a guild, and no document says who commits that one transaction.
6. **Needs.** Items, currency, presence, chat. 7. **L**, of which the bank is half. 8. **Later.** Roster and chat before bank.

## 6. Calendar

1. **How it works.** 30 events per player, 100 per guild, 100 invites each, 5 seconds between creations, deleted a month after the event (TC:Calendar/CalendarMgr.h:133-137). Invite states and event types at 64-90.
2. **Client and server.** The server stores events and invites. The client also shows holidays and raid resets.
3. **Data.** Limits and event types. 4. **Flaws.** A bespoke subsystem with many packets for a feature that external tools serve well.
5. **Port.** None now. If wanted, part of `guilds`. Documents: **missing**, which is fine. 6. **Needs.** Guilds, mail. 7. **M.** 8. **Skip** for the first release.

## 7. Dungeon finder

1. **How it works.** One tank, one healer, three damage (TC:DungeonFinding/LFG.h:32-34). Role check 45 seconds, proposal 45, vote kick 120 (TC:DungeonFinding/LFGMgr.h:48-50). Three yes votes remove a player; the victim counts as no, the proposer as yes (LFGMgr.h:55; LFGMgr.cpp:1250-1335). Each player has a list of locked dungeons with reasons (LFG.h:78-90). Cooldown, deserter and bonus are three spell ids (LFGMgr.h:52-54).
2. **Client and server.** The client shows roles, locks, the estimated wait and the proposal. The server matches and teleports.
3. **Data.** `LfgDungeons` has level range, map, difficulty, type and group (WC:DB/Rec/LfgDungeonsRec.h:15-31). Group make-up, timers and votes are C++ constants.
4. **Flaws.** Matching tries combinations recursively with a cache keyed by *strings* of ids (TC:DungeonFinding/LFGQueue.cpp:37-53, 344-519); the cost grows very fast with queue length.
5. **Port.** Same `matchmaking` service as PvP: one queue engine, two policies. Table `queues` (content, roles wanted, sizes, level range, timers, penalty). Match greedily by role, oldest ticket first. Documents: SRV's `Matchmaking.join` example has no roles, confirmation, expiry or penalties: **missing**.
6. **Needs.** Groups with roles, instances, content. 7. **L.** 8. **Later**: without dungeons there is nothing to find.

# Part B. PvP
## 8. Queues and matchmaking

1. **How it works.**
   - Four lists per queue: premade and normal, for each faction (TC:Battlegrounds/BattlegroundQueue.cpp:145-149). The wait estimate averages the last 10 players (227-274).
   - An invitation lasts 60 seconds with a reminder at 20 (TC:Battlegrounds/Battleground.h:155-156).
   - A premade waits 30 minutes for another premade, then joins the normal queue (TC:World/World.cpp:1239).
   - Normal teams may differ by 2 players (BattlegroundQueue.cpp:648-688).
   - Rated arena: opponents within 150 rating of the longest waiting team, any rating after 10 minutes, no rematch within 2 minutes, checked every 5 seconds (TC:World/World.cpp:1241-1244).
   - Deserters may not join (TC:Handlers/BattleGroundHandler.cpp:128-129).
2. **Client and server.** The client shows status, wait and the accept window. All decisions are on the server.
3. **Data.** Modes have level range, largest group, type and holiday state (WC:DB/Rec/BattlemasterListRec.h:15-23); brackets are another table (PvpDifficultyRec.h:15-20).
4. **Flaws.** (a) Faction is the side, so two teams of one faction are moved between faction lists (BattlegroundQueue.cpp:979-989). (b) The rematch rule is applied only when both teams come from the same list; with one in each it is skipped (924-957). (c) The rating window jumps from 150 to unlimited; widen it smoothly. (d) Team filling repeatedly adds and removes groups and depends on order (485-585). (e) The deserter spell id is in code (TC:Entities/Player/Player.cpp:1804, 21978).
5. **Port.** `matchmaking` service: `Ticket` (group, roles, rating, joined), `Proposal` (answers, deadline), `Match` (mode, teams). Sides are assigned after matching. Tables `queues`, `brackets`. Penalties are auras, so they must be saved while offline. Documents: only an example in SRV; **missing** everything above.
6. **Needs.** Groups, presence, area placement. 7. **L.** 8. **Core.** The slice needs only "start this match with these players".

## 9. Battlegrounds

1. **Common frame.** Announcements at 2 minutes, 1 minute and 30 seconds (TC:Battlegrounds/Battleground.cpp:401-463). Resurrection wave every 30 seconds (Battleground.h:153). An offline player is removed after 5 minutes (158). If a side is short for 5 minutes, the match ends early (TC:World/World.cpp:1238; Battleground.cpp:355-399). Buffs return after 3 minutes (Battleground.h:161). Players may report the idle; 3 reports count (World.cpp:1226).

| Mode | Rules | Source (TC:Battlegrounds/Zones) |
|---|---|---|
| Warsong Gulch | 3 flag captures or 27 minutes, then higher score, then last capture. Flag back after 23 s, dropped flag after 10 s. Carriers weaken at 10 and 15 minutes | BattlegroundWS.h:26-30, BattlegroundWS.cpp:82-189 |
| Arathi Basin | 5 nodes, 60 s to take. 10 points each 12/9/6/3 s for 1 to 4 nodes, 30 points each second for 5. First to 1600 | BattlegroundAB.h:128-134, 234-235; BattlegroundAB.cpp:68-185 |
| Eye of the Storm | 4 bases taken by standing near: bar 0-100, neutral 30-70. 1/2/5/10 points each 2 s; flag 75/85/100/500. First to 1600 | BattlegroundEY.h:28-29, 61-70, 225-226, 327-328 |
| Alterac Valley | 600 reinforcements: death 1, tower 75, captain 100. Towers take 4 min. Mine +1 each 45 s. Kill the general to win | BattlegroundAV.h:26-49; BattlegroundAV.cpp:72-137, 391-402, 585 |
| Strand of the Ancients | Attack and defend in turn, 10 min each. Round two lasts as long as the first attack took | BattlegroundSA.h:103-105; BattlegroundSA.cpp:319-420 |
| Isle of Conquest | 300 reinforcements, vehicles, nodes give +1 and honour each 45 s (guess) | BattlegroundIC.h:189-198, 906-907; BattlegroundIC.cpp:205-218 |

2. **Client and server.** The server runs all rules. The client shows score lines by a *generic* mechanism worth copying: numbered world states sent by the server, and a table saying which icon and text to show for each on which map (WC:DB/Rec/WorldStateUIRec.h:15-26).
3. **Data.** Map, size and levels are tables. Objectives, score, timers, coordinates, object ids and spell ids are all C++; the Alterac Valley header alone is about 1,600 lines.
4. **Flaws.**
   - Asymmetry: in Eye of the Storm the capture speed cap of 5 players applies only to the Alliance, so 10 Horde capture twice as fast (BattlegroundEY.cpp:250; counts are `uint8`, EY.h:456). If both sides reach 1600 in Arathi in one update, the Alliance wins because it is tested first (BattlegroundAB.cpp:184-185). An early finish also tests it first (Battleground.cpp:355-364).
   - The end of a match makes a blocking database query for the next id on the game thread (Battleground.cpp:706-714), and the scoreboard is built before the final bonus honour is added (729 against 791).
   - Alterac's captain buff timer is 2 to 6 minutes in one place and 2 minutes plus 0 to 240 *milliseconds* in another (BattlegroundAV.cpp:382, 1482).
5. **Port.** **Match modes are data, composed of objective kinds with handlers, exactly as spells are composed of effect kinds.** Tables: `match_modes` (sides, sizes, time limit, tie rule, warm-up, respawn rule), `match_objectives` (mode, kind, map marker, parameters), `match_score_rules` (source, points, interval). Kinds: `capturePoint`, `clickNode`, `flag`, `reinforcements`, `destroy`, `killBoss`, `roundSwap`, `elimination`. Points tick for all sides *before* victory is tested. Lives in `game`, deterministic and testable without a server. `world_states` feeds one generic score widget. Documents: **missing** entirely.
6. **Needs.** Spells and auras, map markers, objects. 7. **XL** for all; **M** for the frame plus `elimination` and `capturePoint`. 8. **Slice**: `elimination` with N sides. **Core**: one point or flag mode. **Later**: the rest. Large vehicle modes are last.

## 10. Arena and rating maths

1. **How it works.** Last side alive wins (TC:Battlegrounds/Arena.cpp:143-149). Leaving counts as a loss (115-137). 47 minute limit (Battleground.cpp:206-209).

| | Trinity | cmangos |
|---|---|---|
| Expected result | `1 / (1 + 10^((opponent - own) / 650))` (ArenaTeam.cpp:691-695) | Same with 400 (Arena/ArenaTeam.cpp:578-586) |
| Largest change | Win 48 under 1000, sliding to 24 at 1300; loss 24 (724-751) | 32; 48 under 1000 (612-632) |
| Hidden matchmaking rating | Yes, start 1500, largest change 24 (698-721) | None seen |

   Points each week: below 1500 a straight line, `0.22 r + 14`; above it `1511.26 / (1 + 1639.28 e^(-0.00412 r))`; 2v2 gets 76% and 3v3 88% (TC:Battlegrounds/ArenaTeam.cpp:633-659; CM:Arena/ArenaTeam.cpp:553-575). A member must play 30% of the games (CM:Arena/ArenaTeam.cpp:721-722).
2. **Client and server.** Server only. The client shows enemy frames for up to five opponents as units `arena1` to `arena5`.
3. **Data.** Start values and largest changes are settings. The formula, the 650 and the point curve are code.
4. **Flaws.** The formula is a guess: the emulators disagree on every constant. Rounding up on both sides creates rating from nothing. A draw at the time limit costs both 16 points, although the comment in the caller says ratings do not change (Battleground.cpp:206-209; Arena.cpp:211-218). Fixed teams tie rating to a roster and need charters, captains and transfer rules.
5. **Port.** Do not copy this maths. Use a published system with uncertainty (Glicko-2, for example), one rating per **player and mode**, no arena teams. Tables `ratings`, `seasons`, `rating_rewards`. `Match` emits one result with a unique id; `matchmaking` commits all players in one transaction. Documents: **missing**. SRV "a match in progress is void" must add: no rating change, no penalty, queue again.
6. **Needs.** Queue, store. 7. **M.** 8. Rating **core**, as a PvP game needs fair matches; seasons and rewards **later**.

## 11. Honour, kills and currencies

1. **How it works.** A kill at equal level is worth `level x 1.55` (TC:Miscellaneous/Formulas.h:34-44), scaled by how far the victim is above the "grey" level, divided by group size, then raised by auras (TC:Entities/Player/Player.cpp:6565-6611). Arenas give none, nor does killing your own faction (6528-6551). A bonus is worth N kills at the bracket's top level (Battleground.cpp:821-826); the first random win of a day gives 30 kills and 25 arena points, later wins 15, a loss 5 (TC:World/World.cpp:1503-1508). 1.12 was a weekly ladder in which the population is cut into shares (VM:HonorMgr.cpp:468-546).
2. **Client and server.** The server computes; the client shows totals and floating text.
3. **Data.** Caps and bonuses are settings. The formula is code.
4. **Flaws.** Two parallel totals with their own fields, caps and packets (Player.cpp:6662-6678). A racial leader is a flat 100 with a "need more info" note (6595). The weekly ladder rewarded playing without sleep.
5. **Port.** Generic `currencies` table (cap, weekly cap, icon, source). Honour is one row; a quest, kill or match all grant the same way. Documents: SRV's durability table mentions currency, but GP has no `currencies` table and no reward model: **missing**.
6. **Needs.** Vendors, match results. 7. **S.** 8. **Later**; the table itself costs little and helps quests too.

## 12. World PvP and Wintergrasp

1. **World PvP.** A capture point moves a slider by the difference in players nearby, with a speed limit the same for both sides; times and the neutral zone come from the object's data (TC:OutdoorPvP/OutdoorPvP.cpp:158-161, 314-385). This is the good version of section 9's point. Zone rewards are per zone (CM:OutdoorPvP/*.h; Terokkar's is locked 6 hours, OutdoorPvPTF.h:42).
   **Wintergrasp.** 100 players a side, level 77, 30 minutes of battle, 150 between (TC:World/World.cpp:1534-1540). Joining takes an invitation of 20 seconds. The smaller side gets a stacking buff: azeroth uses `(ratio - 1) x 4`, at most 20 (AC:Battlefield/Zones/BattlefieldWG.cpp:1243-1318); cmangos has another rule (CM:Battlefield/BattlefieldWG.cpp:1309-1347). Both are guesses.
2. **Client and server.** Server rules; the client uses world states and map icons.
3. **Data.** Points are data; everything in Wintergrasp is C++ tables (AC:Battlefield/Zones/BattlefieldWG.cpp:134-157).
4. **Flaws.** Uneven sides patched with a buff; one timed event gathers everyone in one area, the worst case for load. Wintergrasp repeats the battleground code under another base class.
5. **Port.** The section 9 objective kinds must also run in an open area, without a `Match`. Then world PvP is data. If an objective's state must reach other areas, it needs an owner: dmangos found this and used a service (DM:SERVICES.md:227-258). Documents: **missing**.
6. **Needs.** Objectives, factions. 7. **M**; Wintergrasp **XL**. 8. Points **later**. Wintergrasp **skip**.

## 13. Staff tools, tickets and moderation

1. **How it works.** Tickets are open, assigned, escalated, then completed or closed (TC:Tickets/TicketMgr.h:59-101), with a list of lag report types (74-81). Commands are grouped by subject (VM:Commands/*.cpp) and guarded by permissions. There is account mute, ban, invisible staff and mail.
2. **Client and server.** The client has a ticket window and a spam report. Staff type commands in chat.
3. **Data.** Command help and permissions can be data.
4. **Flaws.** Commands share chat parsing (section 1). Not read in full; the Trinity checkout I used has no command scripts.
5. **Port.** Commands are D functions with `@StaffCommand(Role.moderator)`, reached by their own packet and by an operator console, logged with who, what, target and reason. A `reports` record keeps the chat lines around the report, taken from the server and not from the reporter. Mute and ban belong to the account. Documents: SRV only says that staff commands are logged. Roles, mute, ban, report and evidence are **missing**.
6. **Needs.** Accounts, presence. 7. **M.** 8. Commands **slice** (developers need them first); mute, ban and report **core**, before any stranger can type; tickets **later**.

# Part C. The client
## 14. Targeting, focus, assist and tab

1. **How it works.**
   - Tab builds a list of visible, living, targetable units: within 41 yards in a cone of 30 degrees each side of the facing, or within 10 yards in any direction (WC:Ui/GameUI.cpp:185-186, 5077-5157). Those in front come first, then nearest (5056-5072).
   - The list is kept while presses are less than 3 seconds apart, so repeated tabs walk outward instead of bouncing (5185-5254). Backwards works too.
   - Kinds: enemy, enemy player, friend, friendly player, party, raid (4700-4719).
   - Assist takes another unit's target, and may start attacking (WC:Ui/GameUI_Scripts.cpp:5976-6007). Last target, enemy and friend are remembered (5949-5972).
2. **Client and server.** Selection is the client's choice; it is told to the server (GameUI.cpp:3776-3784). Focus exists only in the client (GameUI_Scripts.cpp:2108-2115).
3. **Data.** Distances and cone are constants; creature types have a "cannot be targeted" flag.
4. **Flaws.** No line of sight test: tab can choose someone behind a wall if the unit is drawn. Distances are constants, and 41 yards is also the nameplate distance (WC:Object/ObjectClient/Unit_C.cpp:156), so the two belong together as settings.
5. **Port.** A `client.targeting` submodule; pure function of position, facing and unit list, so it is tested without a window. Add a penalty for being out of sight. Documents: GP covers spell target kinds only; selection, tab, focus and assist are **missing**.
6. **Needs.** Factions, view set. 7. **M.** 8. **Slice**: 3v5 is unplayable without it.

**Built on 18 December 2026** in `client/targeting.d` and `client/input/controls.d`, after reading the client again:

| Subject | WoW 3.3.5a | Ours |
|---|---|---|
| Tab goes round | At the end of the list it starts over, sorted again if that was at least 1 s ago. After 3 s without a press the list is built anew and its first is taken | The same |
| Out of sight | Not looked at | The same for now. The penalty proposed above is not built |
| A click | Button released within 0.2 s, or within 0.8 s if the mouse moved less than 8 steps. The place is where it was pressed. A second button cancels it (WC:UIUtil/InputControl.cpp:39, 180, 857-963) | The same |
| Who was clicked | The drawn model, behind no wall, the living before the dead | An upright cylinder 1 yard wide and as tall as the body. **Ours**, because the drawn triangles are not kept in memory |
| Left click | Selects; on nothing it clears, which also ends the attack | The same |
| Right click | Selects and attacks | The same |
| Attack or ability without an enemy selected | Takes the one that tab would take | The same |

Not built: friends, assist, focus, last target.

## 15. Camera

Read again in the client on 18 December 2026, because the first version of this section was too short to build from. C = WC:UIUtil/Camera.cpp,
V = WC:UIUtil/Camera_CVar.cpp, I = WC:UIUtil/InputControl.cpp. Client only; about 40 settings, of which players change few.

| Subject | WoW 3.3.5a | Where |
|---|---|---|
| First view | 5.55 yards behind, 10° down | C:64, V:179 |
| Looks from | Attachment 17 of the model plus 0.0972 yards; 1.900 for the human male | C:535 |
| Field of view | 90° divided by √(aspect² + 1), bottom to top: 44.1° at 16:9. Near plane 0.2 | C:186, Gxu.cpp:321 |
| Mouse | 800 steps are 180° sideways, 600 are 90° up or down; the pitch ends at 89° | C:2711 |
| Wheel | 1 yard a step at 8.33 yards a second, from 0 to 15 yards. The other direction begins at once | bindings.xml, C:2248, C:2860 |
| Left button | The camera stands free: it does not turn with the unit | C:999 |
| Right button | The unit takes the camera's direction when the mouse moves, not at the press. Both buttons: at once, and it runs | I:645, I:839 |
| Moving, strafing or turning | Back behind the unit at 180° a second, and to between level and 30° down at 45° a second. Both take as long as the slower one, 0.1 to 2 s, slow at both ends. Standing still stops it where it is | C:3310, V:192 (style 4, "Smarter") |
| Something in between | Closer at once: the line from the head, then the near plane widened by 1.75. It keeps 1/9 yard. Back out over 2 s | C:3633, C:3952 |
| Ceiling | Lowers the head end, to no less than 3/4 of the body's height | C:3633 |
| Turning with the keys | 180° a second, three quarters of that while moving or falling | Object/MovementShared.cpp:930 |

**Built** in `client.camera` and `client.input.controls`. **Different:** we test the corners and the middle of the widened near plane with lines, WoW its whole volume, so something
thinner than a quarter of a yard can slip through. **Missing:** fading the body when the camera comes closer than 1.83 yards (it vanishes at 1.1), tilting up when the camera lies on the
ground (`cameraPivot`), water, the five saved views, running on by itself, other units as targets, and all settings.

## 16. Action bars, macros and keys

1. **How it works.** 144 slots: 6 pages of 12 for the player, then pages for forms; 120-131 for possession and vehicles, 132-143 for totems (WC:Ui/ActionBarFrame.cpp:34-43, 1409-1439). A form names its bar (1417-1424). 36 account macros and 18 for a character (WC:Ui/UIMacros.cpp:62). A macro line is clauses split by `;`, each with `[conditions]`; there are 32 condition names, each negated by "no" (WC:Ui/MacroConditions.cpp:16, 29-114, 238-243).
2. **Client and server.** The server only stores the 144 buttons (TC:Entities/Player/Player.h:238). Macros are text stored as client settings. The client decides which spell a macro casts at the moment of the press.
3. **Data.** Forms. Page numbers are constants.
4. **Flaws.** An unknown condition prints an error, but keeps the "no condition" type, which is always true (MacroConditions.cpp:20-22, 245-267): a typing mistake *casts*. One 144-slot array carries meanings by number range.
5. **Port.** Named bars (`main`, `form:<id>`, `vehicle`) with slots holding a spell, item or macro. Macro parser and evaluator in D in `client`, parsed when saved, so a mistake is refused then. The same evaluator drives bar paging and frame visibility (section 19). Documents: GP's `forms` gives a bar. Macros, conditions and keys are **missing**, and ARCH's example (`ui.request("cast", {slot=1})`) has no target or press time.
6. **Needs.** Spells known, forms, settings (21). 7. Bars **M**, macros **M**. 8. Bars and keys **slice**; macros **core**.

## 17. Unit frames, nameplates, cast bars, combat log and floating text

1. **How it works.**
   - Unit names ("tokens"): player, target, focus, pet, party, raid, boss, arena, mouseover, npc and vehicle; `target` can be appended repeatedly (WC:Ui/ScriptEvents.cpp:64-171). One unit can have several tokens, and an event is sent once for **each** (949-956). Signals are collected and duplicates dropped (209-221, 321-335).
   - Nameplates: within 41 yards. Level colour by difference, skull at +10 or a boss, name red for 5 seconds after damage, non-targets half transparent, cast bar optional (WC:Ui/NamePlateFrame.cpp:87-129, 260-286, 386). Enemy plates are off by default (GameUI_CVar.cpp:588-596).
     Read again and built on 18 December 2026, from the constructor and `Unit_C.cpp`: sizes are shares of the window's diagonal, so a plate is 0.1 by 0.025 of it (128 by 32 when the diagonal is 1280). The top of the plate is at attachment 18
     plus 2/3 yard. The bar is red for enemies and blue for friendly players; class colours are an option that is off. Name 0.01 and level 0.009 high, with a shadow. Levels: 5 above red, 3 orange, -2 yellow, then green for 4 to 8 levels
     by one's own level, else grey. Without a target all plates are solid; otherwise all but the target's have alpha 127/255, and the target's lies on top. Only the target's plate has a cast bar: it fades within a second when the cast is done and
     goes at once when it is stopped. There is no limit of distance in arenas, and walls hide nothing. Plates may overlap by default.
     **Ours:** enemy plates are on from the start. Not built: mouse-over glow, clicks, skull, elite and raid icons, the shield of casts that cannot be interrupted, plates that avoid each other.
   - Combat log entries have source, target, flags, spell and amounts, and *wait in a queue* while a name is unknown (WC:Object/ObjectClient/UnitCombatLog_C.cpp:388-680, 902-905). Scripts can filter or take all (866-910).
   - Floating text shows only what concerns the player (238-274).
2. **Client and server.** The server sends state and combat results. All presentation is the client's.
3. **Data.** Texts and colours. Class colours are a constant array (NamePlateFrame.cpp:43).
4. **Flaws.** One missing name holds back the whole log. Class colours are in code, and the 41 yard limit is one constant for everyone.
5. **Port.** `client` keeps a `UnitView` for each watched token. High-rate parts (cast bar, cooldown sweep, nameplate movement, floating text) are D widgets bound to a unit, styled by script. Log lines come from typed `GameEvent`s: source, target, spell, amount, overkill, absorbed, resisted, critical, result. Documents: ARCH shows `player.health` only; keyed units **missing**. `GameEvent` is used (G3) but **never defined**. SRV's crowd budget may hold back updates the log needs: say which events are never dropped.
6. **Needs.** Names (21), spells. 7. **L.** 8. Player and target frame, cast bar, plain nameplates and floating text **slice**; party and raid frames and log **core**; filters and log files **later**.

## 18. Tooltips and description formulas

1. **How it works.** Descriptions contain variables such as the amount, duration, range or period of an effect, also from another spell by number, and expressions with 12 functions (`min`, `max`, `cond`, `gt` and so on) over 140 names, including stats, weapon damage, attack power and spell power for each school (WC:Ui/MathState.cpp:20-52, 163-258). Text can depend on whether the player has an aura or knows a spell (WC:Ui/QuestTextParser.cpp:316-348). There are plural forms (129) and shared named expressions (476). The entry point is at 1099.
2. **Client and server.** Client only; the server never sees a description.
3. **Data.** Description, aura description and shared variables are in the spell data.
4. **Flaws.** The coefficient is typed by hand in the text, separate from the rule that does the damage, so text and behaviour can drift. Every locale repeats the formulas.
5. **Port.** The text says *what* (`{effect1.amount}`, `{duration}`); the value comes from the same D function that the rule uses, evaluated against the caster's current stats. `cook` rejects a text that names a missing effect. Add a small conditional (`knows`, `hasAura`). Documents: GP's `SpellDef` has a name but **no description, aura text or icon**.
6. **Needs.** Spell maths in `game`, text tables. 7. **M.** 8. **Core**, but add the fields now.

## 19. Protected actions and addon limits

1. **How it works.** Every value made by addon code is marked, and code that touches it becomes marked. A marked call to a guarded function is then tested in three tiers (WC:Ui/GameUI.cpp:1617-1678):

| Tier | Rule | Examples |
|---|---|---|
| A | Never | Movement, casting, pet commands, running macros |
| B | Only during a real key press or click | Trade, auctions, dungeon finder, battleground join |
| C | Not in combat | Raid roster, macro text, key bindings, action slots |

   The real-press flag is set around key handling (WC:Ui/UIBindings.cpp:1010, 1101). Frames that hold protected buttons cannot be moved or hidden by addons in combat (WE:Frame/CScriptRegion.cpp:115; CScriptRegion_Scripts.cpp:45). A blocked call names the addon at fault (WC:Ui/GameUI.cpp:1337-1372).
2. **Client and server.** Wholly client side, so it limits addons, not cheats.
3. **Data.** Tier numbers are in code.
4. **Flaws.** The mark spreads invisibly: an addon can break the standard interface far away, and a log exists just to find out why (WC:Ui/GameUI.cpp:7316-7558). It needs a changed Lua.
5. **Port.** Separate states instead of marks: our scripts in one Lua state, each addon in its own. Each action declares `@Needs(Gesture)`, `@Needs(OutOfCombat)` or `@TrustedOnly` on its D struct. Casting by addons works as in WoW: the addon *configures* a `SecureButton` out of combat, and D performs the action on the press. Conditions like "show in combat" are declared strings evaluated in D. Documents: **CONTRADICTION**. ARCH section 6 says addons wait for "the protected action design in 3.3", but 3.3 says only that it must be decided.
6. **Needs.** uiscript, macros. 7. **L.** 8. **Later** for addons. **Core** for the attributes, as adding them to every action afterwards is the expensive way.

## 20. Minimap, world map and tracking

1. **How it works.** Six outdoor zooms, the diameter from 14 down to 4 map chunks of 33.3 yards; six indoor radii from 150 to 25 yards (WC:Ui/MinimapFrame.cpp:227-230, 766-771). Tracking covers 15 fixed kinds, such as repair, mailbox and trivial quests, plus tracking spells (209-223). Points of interest can depend on a world state (787) and point from the edge when beyond 80% of the radius (801). The world map turns a position into continent, zone and floor (WC:Ui/WorldMap.cpp:355-458) and shows explored parts.
2. **Client and server.** The server sends group members' positions, gossip points and battleground carriers. Tiles and conversion are the client's. Tracked creatures are drawn from what the client already knows.
3. **Data.** Map areas, floors, overlays, points (WC:DB/Rec/AreaPOIRec.h:15-26). The tracking list is code.
4. **Flaws.** The client filters hidden information: anything sent can be read. Send only what may be shown.
5. **Port.** Tiles made by `cook` from our map. `MinimapWidget` in D; blips from a `MapMarker` view model. Table `map_points`, `tracking` as data. Documents: no minimap widget, marker model or map tables: **missing**.
6. **Needs.** Map cooking, groups. 7. **L.** 8. Minimap **core**, skip it in the slice (flat floor); world map **later**.

## 21. Script events, client caches and saved settings

1. **How it works.**
   - Events are text names with loosely typed values, declared in one list of 722.
   - The client asks for what it does not know (creature, object, item, name, guild, quest, page text and more) and keeps 16 caches on disk (WC:DB/DBClient/DBCacheInstances.cpp:60-90). Each entry has a list of waiting callbacks (WC:DB/DBClient/DBCache.h:29, 296-337). Files are dropped on a change of locale, build or server cache version (197-223, 490-498), and the server can invalidate one entry.
   - Settings, key bindings, macros and chat layout are 8 files, some for the account and some for the character, kept on the server and compared by checksum (WC:WowSvcs/WowSvcsClient/AccountData.cpp:17-24, 199-253; TC:Server/WorldSession.h:461-464).
2. **Client and server.** The server answers questions, and stores the files as opaque text.
3. **Data.** Which event carries which fields is only in code.
4. **Flaws.** Half the caches exist because creature, item and quest data were not shipped with the client. A script asks for an item, gets nothing, and must know to wait for an event.
5. **Port.** Our game tables are cooked and shipped, so only **player-made** data needs asking: character names, guilds, crafted or rolled items. One `@Query` packet pair with an id; one cache in `client`; a view model field can be `pending`. Settings are a versioned struct for each scope, saved by `characters` or accounts. Documents: no query contract, cache or saved settings: **missing**.
6. **Needs.** protocol, store. 7. **M.** 8. Names and settings **core**; local settings file for the slice.

## 22. Sounds and voice lines

1. **How it works.** Hit, parry, swing and miss sounds come from weapon, what it struck and critical or not (WC:SoundInterface/SoundInterface2Combat.cpp:54-192). Creatures have a sound set: attack, injury, death, footstep, idle (WC:Object/ObjectClient/UnitSound_C.cpp:103-317). Spoken errors ("not enough mana") are chosen by race and sex, and a new one is dropped while one is playing (WC:SoundInterface/SoundInterface2VocalErrorSounds.cpp:18-60). Zone music has an intro and silence between tracks (SoundInterface2ZoneSounds.cpp:147-301).
2. **Client and server.** Almost all client side, from events it already has. The server asks only for scripted sounds.
3. **Data.** Good: nearly all tables. Exceptions: a voice filter chosen by class id 6 in code (VocalErrorSounds.cpp:54).
4. **Flaws.** That class test, which our C8 forbids. 5. **Port.** `audio_cues` (event, material, weapon, variants, limit), `voice_sets` (character voice, line, sound), `area_audio`. `client` maps `GameEvent` to a cue. Documents: ARCH G3 gives the direction; tables **missing**. 6. **Needs.** GameEvent, audio. 7. **M.** 8. Hit, cast and error cues **core**; voices and music **later**.

## 23. Spell visuals and missiles

1. **How it works.** A visual names a *kit* for each moment: precast, cast, impact, state, state end, channel, area (WC:DB/Rec/SpellVisualRec.h:15-40). A kit has animations, effects on head, chest, hands, base and weapons, a sound and a camera shake (SpellVisualKitRec.h:15-35). A missile is launched from the caster at a delay and **changes its speed so that it lands on time**: remaining time is distance over speed, less the time since the cast, up to twice the speed (WC:Object/ObjectClient/Missile_C.cpp:2049-2085). It falls back to another body point if the model lacks one (1986-1998). Curved paths are small *scripts in the data* (SpellMissileMotionRec.h:15-19).
2. **Client and server.** The server decides the hit and its delay. The missile is decoration and never decides anything.
3. **Data.** Good. Chains, falling shards and an eclipse are special code (WC:Magic/MagicClient/SpellVisuals.cpp:358-925).
4. **Flaws.** 25 columns of optional numbers; special effects chosen in code.
5. **Port.** Keep the model: `spell_visuals` (moment to kit), `visual_kits` with child rows `visual_kit_effects` (attachment, effect), `missiles` (model, speed, arc as a fixed kind, sound). The "land on time" rule is the important part, as latency would otherwise show damage before the bolt arrives. Documents: GP has `spell_visuals` as one table, read by `client` only, which is right; kits, moments, missiles and landing are **missing**. State the split: travel time is a rule (in `SpellDef`), path is a visual.
6. **Needs.** Animation, effects, GameEvent. 7. **L.** 8. Coloured shapes on the same events **slice**; kits **core**.

## 24. Login, character selection and creation

1. **How it works.** Screens: login, realm list, character selection, character creation (WC:Glue/CGlueMgr.cpp:812-836), with one state for the waiting request (1230-1553) and a queue with an estimate (1293-1300). Creation checks, in order: allowed race and class, account rights, name, account limit, realm limit (10, TC:Server/WorldSession.h:466), one faction for each account if set (TC:Handlers/CharacterHandler.cpp:280-500; order partly read). Names: 2 to 12 letters, one alphabet, no letter three times in a row, not reserved (TC:Globals/ObjectMgr.cpp:8660-8686, ObjectMgr.h:872). Deletion is refused to guild leaders and arena captains (CharacterHandler.cpp:630-648).
2. **Client and server.** The client shows race, class and appearance and filters impossible pairs (WC:Glue/CharacterCreation.cpp:164-217, 709). The server repeats every test.
3. **Data.** Races, classes, allowed pairs, appearance, starting outfit.
4. **Flaws.** A second interface with its own script events, models and lighting beside the game's. Some checks are class special cases (unique class and level rules, CharacterHandler.cpp:385-392).
5. **Port.** Same `ui`, `uiscript` and contracts as in the game, with a client state `Login -> Characters -> Loading -> World`. Packets guarded by the matching `@Handles(State...)`. Name rule in `game` so that both sides use it. Documents: SRV covers login and tickets well; character list, creation, deletion, names, queue and client states are **missing**.
6. **Needs.** auth, characters, ui. 7. **M** without a 3D preview, **L** with it. 8. A plain name and class choice **slice**; full screens **core**.

# Part D. Are view models, events and actions enough?
**For a status bar, yes. For the WoW interface, no.** Keep the three and add the following. None breaks the rule that scripts never touch entities or packets.

| Need in WoW | Why the current contract fails | Proposed addition |
|---|---|---|
| 40 raid frames, target of target, nameplates | Event names are fixed (`player.health`) | **Keyed views**: `ui.watch("unit.health", "party2", fn)`. Same struct, unit as a key, duplicates collected once a frame |
| Tooltip for item 1234, who, roster | No way to ask anything | **Query**: name, argument struct, result view model, with states pending, ready and failed |
| "Not enough mana", "invite failed" | Actions are queued and then silent | **Action result**: each action ends in accepted or a typed error |
| Cooldown sweep, cast bar, minimap, 3D portrait | S4 forbids per-frame scripts; "D animations" are named but not specified | **Live widgets in D**, given a start and end time or a unit |
| Grey and red buttons | U4 says the interface may not decide | Per slot view: usable, no power, out of range, cooldown, charges |
| Show in combat, change page by form | A script reacting late in combat is also what addons must not do | **Declared conditions**, evaluated in D |
| Drag a spell to a bar | No cursor state | Cursor view model and drop actions |
| Localised text, saved layout | Not mentioned | Text ids resolved in D; settings as a typed struct |
| Cost | Copying a whole raid on each change is wasteful | Send changed fields, and only for what is watched |

**Where the structs live.** `uiscript` may not import `client`, and `client` fills the view models. ARCH does not say where they are declared. Put them in a small shared module (`uimodel`, importing only `core`).

# Part E. Mistakes and gaps in our documents
**Contradictions**
1. ARCH 3.3 and 6 refer to each other for the protected action design. It does not exist.
2. SRV: `characters` is the only writer of character data, yet a guild bank move, market sale and match result touch several owners at once. Name the transaction owner for each.
3. SRV says to keep services few, but lists six and needs presence as well. Suggest: `presence` with chat, `groups`, `matchmaking`, `guilds`, `market` with mail.
4. GP C3 forbids assuming two teams, but the only notion of a side is `factions`. A 3v5 match between players of one faction cannot be expressed. Add a match side that overrides faction hostility.
5. ARCH build step 9 wants cast bars in Lua, and S4 forbids per-frame scripts. S4 points to "D animations", but no contract says how a script starts one or binds it to a cast.

**Missing from GAMEPLAY.md**
6. `SpellDef`: icon, description, aura text, and its link to a visual.
7. Match modes, objectives, score rules, sides, world states, currencies, ratings, seasons, rewards.
8. Definition of `GameEvent`: the base of the log, floating text, sounds and visuals.
9. Player selection, tab, assist and focus.

**Missing from ARCHITECTURE.md**
10. Keyed views, queries, action results, live widgets, text and localisation, saved settings, key bindings.
11. Client state machine, camera, and client cache. `client` is one row in the module table but holds prediction, targeting, camera, macros, views, visuals and cues: plan submodules now, or it becomes the new `GameUI.cpp` (8,247 lines).

**Missing from SERVER.md**
12. How a message finds a player in another area (presence), and which path each chat type takes.
13. Owner and durability of ratings, match results, guilds, friends, penalties and reports.
14. What a void match means for rating and penalty.
15. Staff roles, mute, ban, reports.
16. Which messages the crowd budget may drop, and which never.

**Already right.** Visuals known only to the client; deterministic `game`; calls by service name; typed packets with length limits; a class id never tested in rules. These avoid the main faults seen above.

# Part F. Order of work
| Priority | Systems |
|---|---|
| Slice | Targeting and tab, camera, action bar and keys, player and target frame, cast bar, plain nameplates, floating text, say and party chat, staff commands, `elimination` mode, placeholder visuals, name and class choice |
| Core | Presence, whisper, mute and report, groups with roles, ready check, matchmaking with rating, one objective mode, tooltips, macros, queries, settings, combat log, kits and missiles, main sounds, minimap, login screens, action permissions |
| Later | Guilds, dungeon finder, seasons, currencies, languages, custom channels, world map, world PvP points, addons, tickets, music and voices |
| Skip | Wintergrasp, weekly honour ladder, arena charters, calendar, voice chat |

# Part G. Decisions for the user
1. **Two enemy factions, or one population?** This decides languages, whispers, groups, queue time and world PvP. A small game splits its players in half with two. Suggested: one population, sides made for each match.
2. **Player addons ever?** If yes, the permission attributes and separate Lua states must come now. Suggested: design now, open later.
3. **Rating for a player or for a fixed team?** Suggested: player and mode.
4. **Which first modes?** Suggested: elimination 3v3, then one with capture points.
5. **How much may macros decide?** WoW's conditions, or fewer. Suggested: WoW's list, less what we have no system for.
6. **Is the 5-player group fixed**, or a number for each mode? Suggested: for each mode.
7. **Who moderates, and what evidence is kept for how long?** This has privacy consequences; needed before a public test.

# Part H. What I did not check
- No game or emulator was run; numbers are from reading only. I did not compare with patch notes or videos.
- The constant for how many battleground queues a player may hold: I found its uses, not its definition.
- Trinity's command scripts and zone scripts for world PvP are not in the checkout; command files in vmangos were listed, not read. Antrix was not used for any claim here.
- Ryzom, WildStar and other games beyond what our own documents say.
- Not read in depth: guild bank log, calendar packets, vehicle interface, quest tracking on the map, barber and appearance, voice chat, commentator mode, petition screens, realm list sorting, 3D character preview.
- The Isle of Conquest, Strand and Alterac numbers were read in Trinity only.
- The script function count is a text search, not an exact figure.

## Picking from the displayed view

Rechecked UIUtil/InputControl.cpp (SetControlBit and UnsetControlBit) and Camera.cpp
(GetCameraDistance). Our choice for a server-corrected view is to keep the rendered camera after
obstruction and shake, with its viewport and the visible bodies at their rendered feet.
Button-down picks the winner from that view once. Only its identity survives the press.
If it disappears before the command step, the click hits nothing, even with another unit
behind it or in its old slot. Button-up distinguishes clicking from dragging. Selection and right-click
attack still enter the normal command step. Picking tests the ray against the map, without another
camera placement or smoothing step. Renumbering carries surviving identities through both waits.

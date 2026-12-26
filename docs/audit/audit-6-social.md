# Audit 6: social, PvP and the client gameplay surface

What it answers: how WoW's client and the emulators do chat, groups, queues, battlegrounds, rating, targeting, camera, frames and nameplates, and what to take from them.
**Used today:** targeting (14), camera (15), frames, plates and numbers (17), tooltips (18), sounds (22) and visuals (23) are built in `client`. Of part B only elimination exists, as a row in `match_modes`. Nothing of part A is built.

**Prefixes.** TC = trinity, AC = azeroth, both relative to `src/server/game`. CM = cmangos, VM = vmangos, both relative to `src/game`. WC = the client, `WoW/Source`. WE = the client's `Engine/Source`. DM = the dmangos documents.
**Trust.** Everything comes from reading; nothing was run. Client facts come from a decompilation. Emulator numbers are the emulator's, not Blizzard's. "Guess" means that the emulator says it is unsure, or that emulators disagree.

**Our services** (presence, groups, matchmaking, chat) and who writes what are in [SERVER.md](../../SERVER.md#services). There is one population, and a match makes its own sides: the emulators use faction as match side, which causes the faults in 8, 9 and 10.

# Part A. Social

## 1. Chat, languages and filters

- **Checks, in order:** valid type; not the universal language; speaker knows the language; addon messages only on group, guild and whisper types; staff or aura language override; mute; flood; silence aura; 255-byte limit; commands; cut at newline, reject control characters, check links (TC:Handlers/ChatHandler.cpp:60-237).
- **Numbers.** Say and text emotes reach 25 yards, yell 300 (TC:World/World.cpp:1217-1219). Flood: 10 messages with gaps of 1 second or less give a 10 second mute (TC:World/World.cpp:1140-1144; TC:Entities/Player/Player.cpp:20005-20045).
- **The client** garbles unknown languages from a word table (WC:Ui/ChatFrame.cpp:1250, 2005-2133), hides ignored senders (1534, 1551, 1628) and applies the profanity patterns (911-955).
- **Flaws.** The plain text of enemy speech reaches every client. Staff commands are parsed out of chat text (TC:Handlers/ChatHandler.cpp:190-206). Raid chat from inside a battleground goes to the player's outside group without checking that it is a raid (388-400).
- **Ours.** The area handles say and yell, since they need position; the rest goes through `presence`. Ignore, mute and filters are applied on the server *before* sending. Commands are their own message, never text.

## 2. Channels

- Built-in channels come from `ChatChannels` (WC:DB/Rec/ChatChannelsRec.h:15-19), without owner or join messages (TC:Chat/Channels/Channel.cpp:41-59). Custom ones have owner, moderators, mute, ban, password and announcements (65-82, 148-831). Voice functions are empty (811-827, 879-883).
- **Flaws.** Whoever arrives first owns a custom channel. Cost is members times messages.
- **Ours.** At most one channel for a place; groups cover the rest.

## 3. Friends, ignore, who and presence

- One row per relation: friend, ignored, muted, and a note (TC:Entities/Player/SocialMgr.h:40-45). At most 50 friends and 50 ignored (98-99). Who searches name, guild and zone in a cached list, 50 answers by default (TC:Handlers/MiscHandler.cpp:167-293).
- **Flaws.** Every login and status change scans all loaded friend lists (SocialMgr.cpp:259-284): keep a reverse index. Ignore is per character, so a harasser only needs a new one: ours is per account.

## 4. Parties, raids, ready check, markers and roles

- Party 5, raid 40 in 8 subgroups, 8 markers (TC:Groups/Group.h:43-47). If the leader is offline for 2 minutes, lead passes to the first online assistant, else the first online member (TC:Groups/Group.cpp:102-149, 2654-2657). A marker sits on one target (1636-1655).
  Assistant, main tank and main assist are member flags (2524-2646). Only the leader or an assistant may start a ready check (TC:Handlers/GroupHandler.cpp:667-700).
- The server sends members' health, power, auras and position to members outside view.
- **Flaws.** A ready check has **no server state**: the leader's *client* announces its end (GroupHandler.cpp:689-712). In battlegrounds a player has a group and an "original group" at once, and code everywhere must choose one (TC:Handlers/ChatHandler.cpp:338-392).
- **Ours.** Separate from the start: a **party** that players form, and a **match team** made by the match. A ready check has a deadline and answers on the server. Sizes belong to the mode.

## 5. Guilds and charters

- 5 to 10 ranks, each with a bit list of rights; 6 bank tabs of 98 slots (TC:Guilds/Guild.h:50-54, 84-106, 183-188); daily limits of money and items per rank (472-512). A charter costs 10 silver and 9 signatures (TC:World/World.cpp:844, 1029); arena charters 80, 120 or 200 gold (845-847) and team size minus one signatures (TC:Handlers/PetitionsHandler.cpp:245).
- A guild leader cannot delete their character (TC:Handlers/CharacterHandler.cpp:633-638).
- **Ours.** Later: roster and chat only. With equal gear there is no bank to build.

## 6. Calendar

30 events per player, 100 per guild, 100 invites each, 5 seconds between creations, deleted a month after the event (TC:Calendar/CalendarMgr.h:133-137). Not planned.

## 7. Dungeon finder

One tank, one healer, three damage (TC:DungeonFinding/LFG.h:32-34). Role check 45 seconds, proposal 45, vote kick 120 (LFGMgr.h:48-50). Three yes votes remove a player; the victim counts as no, the proposer as yes (LFGMgr.h:55; LFGMgr.cpp:1250-1335). Data: WC:DB/Rec/LfgDungeonsRec.h:15-31.
Matching tries combinations recursively with a cache keyed by strings (LFGQueue.cpp:37-53, 344-519), so its cost grows very fast. **For a 6v6 queue with roles:** match greedily by role, oldest ticket first.

# Part B. PvP

## 8. Queues and matchmaking

- Four lists per queue: premade and normal, for each faction (TC:Battlegrounds/BattlegroundQueue.cpp:145-149). The wait estimate averages the last 10 players (227-274).
- An invitation lasts 60 seconds with a reminder at 20 (TC:Battlegrounds/Battleground.h:155-156). A premade waits 30 minutes for another premade, then joins the normal queue (TC:World/World.cpp:1239). Normal teams may differ by 2 players (BattlegroundQueue.cpp:648-688).
- Rated arena: opponents within 150 rating of the longest waiting team, any rating after 10 minutes, no rematch within 2 minutes, checked every 5 seconds (World.cpp:1241-1244). Deserters may not join (TC:Handlers/BattleGroundHandler.cpp:128-129).
- Data: WC:DB/Rec/BattlemasterListRec.h:15-23, PvpDifficultyRec.h:15-20.
- **Flaws.** Two teams of one faction are moved between faction lists (979-989). The rematch rule is skipped when the teams come from different lists (924-957). The rating window jumps from 150 to unlimited: widen it smoothly. Filling teams depends on order (485-585).
- **Ours.** A ticket (party, roles, rating, joined), a proposal (answers, deadline), then a match. Sides are given after matching.

## 9. Battlegrounds

**Common frame.** Announcements at 2 minutes, 1 minute and 30 seconds (TC:Battlegrounds/Battleground.cpp:401-463). Resurrection wave every 30 seconds (Battleground.h:153). An offline player is removed after 5 minutes (158). If a side is short for 5 minutes, the match ends early (World.cpp:1238; Battleground.cpp:355-399). Buffs return after 3 minutes (Battleground.h:161). 3 reports mark an idle player (World.cpp:1226).

| Mode | Rules | Source (TC:Battlegrounds/Zones) |
|---|---|---|
| Warsong Gulch | 3 flag captures or 27 minutes, then higher score, then last capture. Flag back after 23 s, dropped flag after 10 s. Carriers weaken at 10 and 15 minutes | BattlegroundWS.h:26-30, BattlegroundWS.cpp:82-189 |
| Arathi Basin | 5 nodes, 60 s to take. 10 points each 12/9/6/3 s for 1 to 4 nodes, 30 points each second for 5. First to 1600 | BattlegroundAB.h:128-134, 234-235; BattlegroundAB.cpp:68-185 |
| Eye of the Storm | 4 bases taken by standing near: bar 0-100, neutral 30-70. 1/2/5/10 points each 2 s; flag 75/85/100/500. First to 1600 | BattlegroundEY.h:28-29, 61-70, 225-226, 327-328 |
| Alterac Valley | 600 reinforcements: death 1, tower 75, captain 100. Towers take 4 min. Mine +1 each 45 s. Kill the general to win | BattlegroundAV.h:26-49; BattlegroundAV.cpp:72-137, 391-402, 585 |
| Strand of the Ancients | Attack and defend in turn, 10 min each. Round two lasts as long as the first attack took | BattlegroundSA.h:103-105; BattlegroundSA.cpp:319-420 |
| Isle of Conquest | 300 reinforcements, vehicles, nodes give +1 and honour each 45 s (guess) | BattlegroundIC.h:189-198, 906-907; BattlegroundIC.cpp:205-218 |

- **Worth copying:** numbered world states sent by the server, and a table that says which icon and text shows each on which map (WC:DB/Rec/WorldStateUIRec.h:15-26). One score widget then serves every mode.
- **Flaws.** In Eye of the Storm the cap of 5 players on capture speed holds only for the Alliance (BattlegroundEY.cpp:250; EY.h:456). If both sides reach 1600 in one update in Arathi, the Alliance wins, because it is tested first (BattlegroundAB.cpp:184-185; also Battleground.cpp:355-364).
  The end of a match makes a blocking database query on the game thread (Battleground.cpp:706-714), and the scoreboard is built before the last honour is added (729 against 791). Alterac's captain buff has two different timers (BattlegroundAV.cpp:382, 1482).
- **Ours.** Modes are rows made of objective kinds ([GAMEPLAY §6](../../GAMEPLAY.md#6-the-tables-around-spells)). For one control point: **points tick for all sides before victory is tested**, and a rule for a tie is written down. Read section 12 for the fair version of a capture point.
  Built: `elimination` with any number of sides and a limit of 25 minutes (ours). Not built: `match_objectives`, `match_score_rules`, respawn.

## 10. Arena and rating maths

Last side alive wins (TC:Battlegrounds/Arena.cpp:143-149). Leaving counts as a loss (115-137). 47 minute limit (Battleground.cpp:206-209).

| | Trinity | cmangos |
|---|---|---|
| Expected result | `1 / (1 + 10^((opponent - own) / 650))` (ArenaTeam.cpp:691-695) | Same with 400 (Arena/ArenaTeam.cpp:578-586) |
| Largest change | Win 48 under 1000, sliding to 24 at 1300; loss 24 (724-751) | 32; 48 under 1000 (612-632) |
| Hidden matchmaking rating | Yes, start 1500, largest change 24 (698-721) | None seen |

- Points each week: below 1500 `0.22 r + 14`; above it `1511.26 / (1 + 1639.28 e^(-0.00412 r))`; 2v2 gets 76% and 3v3 88% (TC:Battlegrounds/ArenaTeam.cpp:633-659; CM:Arena/ArenaTeam.cpp:553-575). A member must play 30% of the games (CM:721-722).
- **Flaws.** The emulators disagree on every constant. Rounding up on both sides creates rating from nothing. A draw at the time limit costs both 16 points, although a comment says that ratings do not change (Battleground.cpp:206-209; Arena.cpp:211-218).
- **Ours.** Do not copy this. Use a published system with uncertainty, such as Glicko-2, one rating for each player and mode, no fixed teams. A match gives one result with a unique id, committed in one transaction. A void match changes no rating.

## 11. Honour, kills and currencies

A kill at equal level is worth `level x 1.55` (TC:Miscellaneous/Formulas.h:34-44), scaled by how far the victim is above the "grey" level, divided by group size, then raised by auras (TC:Entities/Player/Player.cpp:6565-6611). None in arenas or for one's own faction (6528-6551). A bonus is worth N kills at the bracket's top level (Battleground.cpp:821-826).
The first random win of a day gives 30 kills and 25 arena points, later wins 15, a loss 5 (World.cpp:1503-1508). 1.12 had a weekly ladder in shares of the population (VM:HonorMgr.cpp:468-546), which rewarded playing without sleep. We have no use for it: rewards are looks and rank.

## 12. World PvP and Wintergrasp

- **A capture point** moves a slider by the difference in players nearby, with a speed limit that is the same for both sides; times and the neutral zone come from the object's data (TC:OutdoorPvP/OutdoorPvP.cpp:158-161, 314-385). **This is the version to read for our control point.** Rewards are per zone (CM:OutdoorPvP; Terokkar's is locked 6 hours, OutdoorPvPTF.h:42).
- **Wintergrasp.** 100 players a side, 30 minutes of battle, 150 between (TC:World/World.cpp:1534-1540). The smaller side gets a stacking buff: azeroth `(ratio - 1) x 4`, at most 20 (AC:Battlefield/Zones/BattlefieldWG.cpp:1243-1318); cmangos has another rule (CM:Battlefield/BattlefieldWG.cpp:1309-1347). Both are guesses. Not planned.

## 13. Staff tools, tickets and moderation

- Tickets are open, assigned, escalated, then completed or closed (TC:Tickets/TicketMgr.h:59-101). Commands are grouped by subject (VM:Commands/*.cpp) and guarded by permissions. There is account mute, ban, invisible staff and mail.
- **Ours** is in [SERVER §3](../../SERVER.md#3-security): own messages, a role for each command, a log, mute and ban on the account, and reports that keep the chat lines from the server. Needed before any stranger can type.

# Part C. The client

## 14. Targeting, focus, assist and tab

- **Tab** lists visible, living, targetable units within 41 yards in a cone of 30 degrees each side of the facing, or within 10 yards in any direction (WC:Ui/GameUI.cpp:185-186, 5077-5157). Those in front come first, then nearest (5056-5072).
- **Kinds:** enemy, enemy player, friend, friendly player, party, raid (4700-4719).
- **Assist** takes another unit's target, and may start attacking (WC:Ui/GameUI_Scripts.cpp:5976-6007). Last target, enemy and friend are remembered (5949-5972).
- **Selection** is the client's choice and is told to the server (GameUI.cpp:3776-3784). **Focus** exists only in the client (GameUI.cpp:4003 `SetFocusTarget`; GameUI_Scripts.cpp:2108-2115).

Built in `client/targeting.d` and `client/input/controls.d`:

| Subject | WoW 3.3.5a | Ours |
|---|---|---|
| Tab goes round | At the end of the list it starts over, sorted again if that was at least 1 s ago. After 3 s without a press the list is built anew (5185-5254) | The same |
| Out of sight | Walls are not looked at: tab can choose somebody behind one. It draws no line to them. It asks only whether the last picture left them out: outside the view of the camera, or whole behind what hides (`QueryObjectVisible`, GameUI.cpp:5151; World.cpp:4226; `CullEntitys`, World.cpp:2327-2351) | Only whom a spell would reach past walls and smoke, asked at each press. **Ours**, the user on 25 December 2026. Whoever is hidden keeps a place in the order, and backwards one passes them backwards. **Ours** too: backwards a list that is a second old is sorted anew when it comes round, and before the key gives up it sorts once more, so somebody who has just come into reach is found |
| A click | Button released within 0.2 s, or within 0.8 s if the mouse moved less than 8 steps. The place is where it was pressed. A second button cancels it (WC:UIUtil/InputControl.cpp:39, 180, 857-963) | The same |
| Who was clicked | The drawn model, behind no wall, the living before the dead | An upright cylinder 1 yard wide and as tall as the body, half a yard for the dead. **Ours** |
| Left click | Selects; on nothing it clears, which also ends the attack | The same |
| Right click | Selects and attacks | The same |
| Attack or ability without an enemy selected | Takes the one that tab would take | The same |

Not built: tab through friends, assist, focus, last target. A click on an ally's body does select them.

### Picking from the displayed view

Ours, since the server can correct the view. The press picks the winner once, from the last picture drawn: its camera, window and bodies. Only that identity survives. If it leaves before the release, the click hits nothing, even with another unit behind it. The release only tells a click from a drag. A change of unit numbers carries the identity along.

**A fault to know:** the interface takes no clicks (section 17), so a left click on a button or frame goes through to the world, and on empty ground it **clears the target** (`client/play.d`, `handle` and `click`).

## 15. Camera

C = WC:UIUtil/Camera.cpp, V = WC:UIUtil/Camera_CVar.cpp, I = WC:UIUtil/InputControl.cpp.

| Subject | WoW 3.3.5a | Where |
|---|---|---|
| First view | 5.55 yards behind, 10° down. Ours starts at 20 | C:64, V:179 |
| Looks from | Attachment 17 of the model plus 0.0972 yards; 1.900 for the human male | C:535 |
| Field of view | 90° divided by √(aspect² + 1), bottom to top: 44.1° at 16:9. Near plane 0.2 | C:186, Gxu.cpp:321 |
| Mouse | 800 steps are 180° sideways, 600 are 90° up or down; the pitch ends at 89° | C:2711 |
| Wheel | 1 yard a step at 8.33 yards a second, from 0 to 15 yards. The option goes to 50 (V:355, C:2878). The other direction begins at once. Ours: 3 yards a step at 30 a second, to 50 | bindings.xml, C:2248, C:2860 |
| Left button | The camera stands free: it does not turn with the unit | C:999 |
| Right button | The unit takes the camera's direction when the mouse moves, not at the press. Both buttons: at once, and it runs | I:645, I:839 |
| Moving, strafing or turning | Back behind the unit at 180° a second, and to between level and 30° down at 45° a second. Both take as long as the slower one, 0.1 to 2 s, slow at both ends. Standing still stops it where it is | C:3310, V:192 (style 4, "Smarter") |
| Something in between | Closer at once: the line from the head, then the near plane widened by 1.75. It keeps 1/9 yard. Back out over 2 s. Ours goes back at no more than 7 yards a second on average, and passes what is small: at most one side longer than 5 yards. Behind a low outer wall it stands over the ground of the picture | C:3633, C:3952 |
| Ceiling | Lowers the head end, to no less than 3/4 of the body's height | C:3633 |
| Turning with the keys | 180° a second, three quarters of that while moving or falling | Object/MovementShared.cpp:930 |

**Built** in `client.camera` and `client.input.controls`. **Different:** we test the corners and the middle of the widened near plane with lines, WoW its whole volume, so something thinner than a quarter of a yard can slip through. The body vanishes at 1.1 yards; WoW fades it from 1.83. Nothing brings ours nearer than 5 yards, decided by the user on 25 December 2026 for a wall at one's back, and by our reading for ledges and stairs too; WoW's goes on to the head.
**Missing:** tilting up when the camera lies on the ground (`cameraPivot`), water, the five saved views, running on by itself, other units as targets, and all settings.

## 16. Action bars, macros and keys

- 144 slots: 6 pages of 12, then pages for forms; 120-131 for possession and vehicles, 132-143 for totems (WC:Ui/ActionBarFrame.cpp:34-43, 1409-1439). A form names its bar (1417-1424). The server only stores the buttons (TC:Entities/Player/Player.h:238).
- 36 account macros and 18 for a character (WC:Ui/UIMacros.cpp:62). A line is clauses split by `;`, each with `[conditions]`; there are 32 condition names, each negated by "no" (WC:Ui/MacroConditions.cpp:16, 29-114, 238-243).
- **Flaws.** An unknown condition prints an error but counts as true, so a typing mistake *casts* (MacroConditions.cpp:20-22, 245-267).
- **Ours.** One bar of 12, filled from the rows of `bars`, on fixed keys (`client/input/actions.d`). Keys and slots a player can change are the next step ([audit 28](audit-28-ui-and-social-hub.md)). If macros come, they are parsed when saved and refused then.

## 17. Unit frames, nameplates, cast bars, combat log and floating text

- **Unit names ("tokens"):** player, target, focus, pet, party, raid, boss, arena, mouseover, npc, vehicle; `target` can be appended repeatedly (WC:Ui/ScriptEvents.cpp:64-171). One unit can have several, and an event is sent once for **each** (949-956), with duplicates dropped (209-221, 321-335).
- **Nameplates** (WC:Ui/NamePlateFrame.cpp:87-129, 260-286, 386, and `Unit_C.cpp`). Sizes are shares of the window's diagonal: a plate is 0.1 by 0.025 of it, name 0.01 and level 0.009 high. The top is at attachment 18 plus 2/3 yard. Red for enemies, blue for friendly players; class colours are an option that is off.
  Levels: 5 above red, 3 orange, -2 yellow, then green for 4 to 8 levels by one's own level, else grey. The name is red for 5 seconds after damage. With a target, all other plates have alpha 127/255, and the target's lies on top. Only the target's plate has a cast bar: it fades within a second when done and goes at once when stopped.
  Plates may overlap by default (`nameplateAllowOverlap` 1); without it each takes the next free place, up first (Unit_C.cpp, `UnitNameplatesReposition`; UIUtil/SmartScreenRect.cpp). Ours go up only, from 24 yards on. They end at 41 yards (Unit_C.cpp:156), except in arenas. Walls hide nothing. Enemy plates are off by default (GameUI_CVar.cpp:588-596).
- **Clicks on plates.** A plate under the pointer beats the bodies behind it, and only if no other frame has the mouse (WC:Ui/WorldFrame.cpp, `CGWorldFrame::OnLayerUpdate`). It then selects or attacks exactly as a click on the body does (`PerformDefaultAction`), and glows while pointed at (NamePlateFrame.cpp `OnGainFocus`).
- **Combat log** entries wait in a queue while a name is unknown, so one missing name holds back all (WC:Object/ObjectClient/UnitCombatLog_C.cpp:388-680, 902-905). Floating text shows only what concerns the player (238-274).

- **Words instead of a number** (Miss, Dodge, Immune, Absorb). They fly over the target for whoever did it and their pet only, never over oneself (WC:Object/ObjectClient/Unit_C.cpp, `CGUnit_C::AddWorldText`). Whoever is hit reads the word on the frames that show them (WC:Ui/GameUI.cpp, `ShowSpellMissFeedback`). Those who look on read nothing but the combat log.
  An ability without damage says it too, and so does each target of an area: the server lists all whom a spell missed (`HandleSpellLogMiss`, UnitCombatLog_C.cpp; TrinityCore `Unit::SendSpellMiss`). WoW says it again for each missile and for each tick, the ticks behind an option.
  **Ours, agreed on 25 December 2026:** the missiles of one press say one word over the same enemy, a number comes before a word of the same moment, a tick that is stopped says nothing, and a blow that comes later belongs to its press: it says a word after numbers, but not after a word (`client/view/presses.d`). A hold that is refused says Immune if the ability did nothing else.

**Built** in `client/hud.d` and `models.d`: player and target frames, cast bars, plates by the rules above (**ours:** enemy plates are on from the start), floating numbers. **Not built:** clicks on frames, buttons and plates, the glow, focus, party frames, a mark for casts that cannot be interrupted, a combat log on screen.

## 18. Tooltips and description formulas

- WoW's descriptions hold variables and expressions with 12 functions over 140 names (WC:Ui/MathState.cpp:20-52, 163-258), text that depends on an aura or known spell (WC:Ui/QuestTextParser.cpp:316-348), plural forms (129) and shared expressions (476). Entry point: 1099.
- **Flaw.** The coefficient is typed by hand in the text, apart from the rule that does the damage, so the two can drift.
- **Built** the other way: a text names an effect, and the value comes from the function that the rule uses. See [tooltips](tooltips.md).

## 19. Protected actions and addon limits

Every value made by addon code is marked, and code that touches it becomes marked. A marked call to a guarded function is tested in three tiers (WC:Ui/GameUI.cpp:1617-1678):

| Tier | Rule | Examples |
|---|---|---|
| A | Never | Movement, casting, pet commands, running macros |
| B | Only during a real key press or click | Trade, auctions, dungeon finder, battleground join |
| C | Not in combat | Raid roster, macro text, key bindings, action slots |

The real-press flag is set around key handling (WC:Ui/UIBindings.cpp:1010, 1101). Addons cannot move or hide frames with protected buttons in combat (WE:Frame/CScriptRegion.cpp:115; CScriptRegion_Scripts.cpp:45). It limits addons, not cheats, and the mark spreads invisibly (GameUI.cpp:7316-7558).
Our design, separate Lua states and declared actions, is in [ARCHITECTURE 3.3](../../ARCHITECTURE.md#33-ui-scripts). Not built.

## 20. Minimap, world map and tracking

Six outdoor zooms, the diameter from 14 down to 4 map chunks of 33.3 yards; six indoor radii from 150 to 25 yards (WC:Ui/MinimapFrame.cpp:227-230, 766-771). 15 fixed kinds of tracking (209-223). Points of interest can depend on a world state (787) and point from the edge beyond 80% of the radius (801).
The world map turns a position into continent, zone and floor (WC:Ui/WorldMap.cpp:355-458). Points: WC:DB/Rec/AreaPOIRec.h:15-26. **Send only what may be shown**: whatever the client gets can be read.

## 21. Script events, client caches and saved settings

- 722 event slots with loosely typed values. The client asks for what it does not know and keeps 16 caches on disk (WC:DB/DBClient/DBCacheInstances.cpp:60-90; DBCache.h:29, 296-337), dropped on a change of locale, build or server cache version (197-223, 490-498).
- Settings, key bindings, macros and chat layout are 8 files, some for the account and some for the character, kept on the server and compared by checksum (WC:WowSvcs/WowSvcsClient/AccountData.cpp:17-24, 199-253; TC:Server/WorldSession.h:461-464).
- **Ours.** Rows ship with the client, and `SpawnUnit` carries the name, so nothing needs asking yet. Settings start as a typed local file with a version. Today there are only single text files in `local/`.

## 22. Sounds and voice lines

Hit, parry, swing and miss sounds come from weapon, what it struck and critical or not (WC:SoundInterface/SoundInterface2Combat.cpp:54-192). Creatures have a set (WC:Object/ObjectClient/UnitSound_C.cpp:103-317). Spoken errors are chosen by race and sex; a new one is dropped while one plays (SoundInterface2VocalErrorSounds.cpp:18-60). Zone music has silence between tracks (SoundInterface2ZoneSounds.cpp:147-301). Built: [audit 11](audit-11-feel.md) §10.

## 23. Spell visuals and missiles

A visual names a *kit* for each moment: precast, cast, impact, state, state end, channel, area (WC:DB/Rec/SpellVisualRec.h:15-40; SpellVisualKitRec.h:15-35). A missile **changes its speed so that it lands on time**: remaining time is distance over speed, less the time since the cast, up to twice the speed (WC:Object/ObjectClient/Missile_C.cpp:2049-2085). It falls back to another body point if the model lacks one (1986-1998).
Curved paths are small scripts in the data (SpellMissileMotionRec.h:15-19). The server decides the hit and its delay. Ours is described in [LOOK, Effects](../../LOOK.md#effects).

## 24. Login, character selection and creation

- Screens: login, realm list, character selection, creation (WC:Glue/CGlueMgr.cpp:812-836), one state for the waiting request (1230-1553), a queue with an estimate (1293-1300).
- Creation checks: allowed race and class, account rights, name, account limit, realm limit of 10, one faction for each account if set (TC:Handlers/CharacterHandler.cpp:280-500, partly read; TC:Server/WorldSession.h:466).
- **Names:** 2 to 12 letters, one alphabet, no letter three times in a row, not reserved (TC:Globals/ObjectMgr.cpp:8660-8686, ObjectMgr.h:872).
- Ours needs name, class and spec, no race or gear. The rule for names belongs in `game`, so that both sides use it. Today: 2 to 12 letters A to Z, given on the command line.

# Parts D to G

Removed: the contracts for scripts are in ARCHITECTURE 3.3, services and security in SERVER.md, the order of work in the [roadmap](../ROADMAP.md#then-in-this-order).

# Part H. What I did not check

- Numbers were not compared with patch notes or videos. How many battleground queues a player may hold: uses found, not the definition.
- Trinity's command scripts and zone scripts for world PvP are not in the checkout. Command files in vmangos were listed, not read.
- Not read in depth: guild bank log, calendar packets, vehicle interface, barber, voice chat, commentator mode, petitions, realm list sorting, 3D character preview.
- The Isle of Conquest, Strand and Alterac numbers were read in Trinity only.

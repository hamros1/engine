# Plan A: server areas, travel, parties, duels and load (23 December 2026)

**One of four detailed plans behind [PLANS §27](../PLANS.md). Where they disagree, §27 decides. Nothing here is agreed until §27 is.**

Planning only. Nothing is built, run or measured. **Every new name and number is a proposal and ours, unless it says WoW.**
Short paths: `S/` = server/source/engine/server/, `G/` = game/source/engine/game/, `P/` = protocol/source/engine/protocol/ in the frozen copy. TC = TrinityCore, AC = AzerothCore, both src/server/game/ in the emulators on the developer's machine. WC = the client source on the developer's machine.

## 1. What is there, and what is missing

**There, and reused as it is**

| What | Where |
|---|---|
| One class for every place. It steps the rules, and people come and go while it runs | S/area.d:34, join :70, remove :95, enter :102, leave :116, advance |
| Kinds and areas as rows | S/arearows.d:18 and :34, data/server/area_kinds.txt, areas.txt |
| Making areas, another copy when one is full, computers for empty seats | S/areamaker.d: open, join, close, isSpare |
| Who is where, never in two places, back to the last lasting place | S/whereabouts.d:20-31, settle :150, tidy :208 |
| Coming back to the waiting unit after a lost line | S/whereabouts.d:105-118 |
| Old keys do not reach a new area (`AreaReady` with the area's number) | S/area.d:131-140 |
| Seeing: appears at one distance, is lost at a larger one, told again on return | S/observing.d |
| Solid things that stop bodies but not sight (`letsSightThrough`) | G/mapdata.d:27, :101 |

**Wrong or missing for this plan**

| # | Fault | Where | Why it matters |
|---|---|---|---|
| 1 | The next place is "the first row that ends" or "the first that does not". There is no second kind of either | S/areamaker.d `first(bool)`; S/whereabouts.d:152, :180 | A mission row could be opened as a match |
| 2 | "Ends" means "has a mode", and only a place without an end may have people in it | S/arearows.d `problem`, :65; S/area.d:108, :139, :238, :278 | A mission ends, has people, and is not won by `elimination` |
| 3 | Every empty seat of a kind that ends gets a computer player | S/areamaker.d:82 | Whoever goes alone on a mission would get computer friends |
| 4 | Sides are counted out in the order of coming, and people without a player are always on side 0 | S/areamaker.d:134-135; S/area.d:82-84 | Robbers need another side (B) |
| 5 | You come back to one of four starting places, not to where you stood | S/areamaker.d:134 | WoW brings you back to where you were (section 2) |
| 6 | A village counts only who is there now, not who will come back | S/areamaker.d:99 | Your village can be full when you return, and friends are divided |
| 7 | The rest after a match is a number in code | S/whereabouts.d:15 | Must be a row: a duel needs less |
| 8 | Party, invitation, asking each other: nothing. The queue holds single people | S/whereabouts.d:36, :169-205 | |
| 9 | Whoever watches must be a unit of the same world, since the unit is also the list index | S/observing.d:145-195 (`tell(UnitId who, ...)`) | A watcher outside the fight is impossible |
| 10 | Positions are counted from the first seat's place, so two areas on one map differ | S/area.d:59-61 | Two worlds on one map must agree |
| 11 | Sessions and people are looked up by going through lists, several times each step | S/whereabouts.d:96-102, :232-235; S/gate.d:265 | Grows with the square of the people |
| 12 | One thread for all. It prints the slowest step only when the number of people or matches changes | apps/server main.d:72 | Load cannot be judged |
| 13 | SERVER.md says a match ends when everybody is disconnected ("When something fails"), and so does STATUS. It now goes on for 30 s (`waitMs`) | area_kinds.txt | Correct the documents in step 1 |

## 2. What WoW and the emulators do

| Subject | What they do | Read in | For us |
|---|---|---|---|
| Leaving through a gate | The client says "I am in trigger N"; the server checks the distance and then acts | TC Handlers/MiscHandler.cpp:548-572 | Our server has every position itself, so it notices alone. No message to it |
| Which copy | Permanent bind, copy at login, the **group's** copy, one's own, else a new one | TC Maps/MapInstanced.cpp:151-200 | The party's copy, else a new one. No binds |
| Refused | Full, or a fight is going on, but not for somebody who logs in again | TC Maps/Map.cpp:3851-3883 | The same two reasons |
| Way back | The place where one stood is kept when one goes in; the home place if there is none | TC Entities/Player/Player.cpp:1782, :21902-21943 | The same |
| Not in the group any more | 60 s, then out | TC Player.cpp:21598-21628 | The same |
| Party | 5. The leader or an assistant invites. Nobody can be invited twice at once. Two or fewer: it ends when one leaves | TC Groups/Group.h:43, Group.cpp:545, Handlers/GroupHandler.cpp (invite, accept) | The same, without assistants |
| Offline members | Stay in the group. A leader who is away for 2 minutes is replaced by the first who is online | TC Server/WorldSession.cpp:587, Group.cpp:102-146; [audit 6 §4] | The same |
| Party and battleground team | One player has two groups at once, and all code must choose one | audit 6 §4 | **A match team is never a party.** The party knows nothing of sides |
| Duel | Challenge, accept, 3 s. A flag between both; 50 yards away is a warning, back within 40, 10 s later it is lost. It ends at 1 health instead of death. The effects of the fight are removed | TC Handlers/DuelHandler.cpp, Player.cpp:6899-7040, Entities/Unit/Unit.cpp:837-849 | Challenge, accept, 3 s. The rest is not needed (section 3.5) |
| Who may touch a duelist | Special cases inside "who is hostile" and "who may help" | TC Entities/Object/Object.cpp:2702, :2976, :3075 | What we avoid |
| An ignored challenger | Refused by the *client* | WC/Ui/DuelInfo.cpp, Packet_SMSG_DUEL_REQUESTED | On the server, once ignoring exists |
| Watching an arena | AC lets a player into the arena as a spectator, may not be in a group or queue, and then asks `IsSpectator()` in spells, chat, groups, pets, sight and more | AC ArenaSpectator/ArenaSpectator.cpp; Spells/Spell.cpp:5942; Entities/Object/Object.cpp:1852, :1945 | Watchers must be outside the rules, not an exception in them |
| Threads | Each map is one job; all wait for the slowest | TC Maps/MapUpdater.cpp, MapManager.cpp:218-239 | Later the same, if measured |

## 3. The design

### 3.1 Kinds of area

One new column says how one comes in, and replaces `first(bool)`. **Every kind goes through the same functions: open, join, enter, leave, back.**

| Kind | `entry` | Ends | Who is in it | When it is over |
|---|---|---|---|---|
| `yard` (Tomoshibi) | `login` | no | everybody, 40 | never |
| `match` | `queue` | yes | sides from the queue, computers for empty seats | 10 s, then back |
| `mission` | `gate` | yes | one party, all on one side | when B says so, then back |
| `duel` | `challenge` | yes | two, **within** a yard | 4 s, then back |

- "Ends" and "has a mode" become two things: a place that ends has a mode **or** a mission. `Area` asks its kind whether there is a start and a countdown, and no longer `world.mode`.
- Computers fill seats only where the entry is `queue`. People may live in every kind.
- `restMs` replaces the number in whereabouts.d:15.

### 3.2 Moving from one area to another

One operation for all kinds, in a new file `travel.d`; `Whereabouts` keeps only who is where.

1. **Reserve** a place in the target: an open copy, or a new area. If it fails, nobody has moved.
2. **Remember the way back:** area, position and facing (`Person.home` gets a `Body`). Only when leaving a place that does not end.
3. **Let go:** out of the old area for good (`Area.remove`). `characters` checks the person out with a new number (C). Its answer comes as an input of a later step; until then the person is *on the way*, in no area, and nothing they send counts.
4. **Enter** the new area. A line lost on the way only frees the reservation after the kind's `waitMs`.

- **Back:** to the same village copy, where one stood. Through the gate: to the marker `gate`, not on the road, or the map would open again at once.
- **A village keeps the places of those who are away.** `most` counts who is there and who will come back. Six more places (`spare`) are only for somebody whose party is already there. After WoW's layers: caps must leave room for friends (SERVER.md, section 1).
- **Leaving early** (`LeaveArea`): out of a mission you go home and the others go on. In a duel it means you give up. Out of a match nobody leaves, as today.

### 3.3 The gate and the map of places

- `gates` says which marker of which map is a gate, and how near. The server compares positions 4 times a second. Whoever **steps into** it gets `PlaceList`; stepping out closes it.
- `places` says what can be chosen there. Each names an area. The answer says for each one: open, "your party is there", party too large, or not yet (condition, B).
- `ChoosePlace` is checked again: still at the gate, still open.
- Tomoshibi's ground ends at x = -56, the red gate stands at -34 and people arrive at -42. A new marker `road` at -52 with 4 yards leaves 6 yards between. Nobody opens the map by arriving.
- The client hides the picture and loads the next place, as for a match.

### 3.4 Parties

A new file `parties.d`. It knows accounts and never an area, a unit, a side or a rule. That is the service `groups` of SERVER.md, and it is called with plain values so that it can move out later.

- **Up to 5** (WoW). A place may allow fewer: `perSide` of its area. The scroll exam says 3.
- **Invited** by clicking somebody in the same area, or by a member's number; there is no typing of names yet. The leader invites. Accept, decline, or 60 s.
- **It outlives everything:** areas, matches, a lost line. Only leaving, being removed, or a second-to-last member going ends it. Nothing is saved: after a server restart parties are gone, as nothing else runs then either.
- **Away:** shown as away. The leader's place passes on after 2 minutes (WoW). Who has been away for 10 minutes is out (ours; WoW keeps them, but writes parties to the database).
- **Going together:** the leader chooses the place; the others are asked, wherever they stand in a village. When all have answered, or after 20 s, those who said yes go. Nobody is pulled along. Whoever is in a match or duel is not asked, but can follow later: at the gate the place says "your party is there" and leads into the same copy.
- **Removed from the party during a mission:** 60 s, then home (WoW).
- **Match queue:** the queue holds tickets, each a list of people. Today every match is one against one, so each ticket has one person and the party stays as it is. Later a ticket is a whole party, and is never divided without asking.
- **What members see of each other:** once a second, or at once at death: which area, health in 255 parts, dead, away. In sight the usual messages say it better. **No clans here** (C).

### 3.5 One way to ask

Joining a party, a duel and a trip are the same thing: somebody asks, one or more answer, and time runs out. One file `asking.d` and three messages serve all: `Question`, `Answer`, `QuestionGone`. A kind is an enum value with one function for "all answered". B can use it for the choice halfway: ask everybody, 30 s, and B decides how the answers count.
Rules: one question of each kind at a time for each person; nobody can ask the same person again for 10 s after a no; a question goes when the asker leaves the line or the area it is about.

### 3.6 Duels: in the village's area, but in a world of their own

This is the main choice. Three ways were compared:

| Way | Good | Bad |
|---|---|---|
| **A.** Both fight in the village's own world | Nothing moves | Who may touch whom is asked in about 20 places in `game` (space.d:15-21, auras.d, cast_.d, launch.d, powers.d, wards.d, wounds.d, zones.d). Talents open, healing weakens and time runs by the world's clock, which in the village is hours old. Old burns go on after the end. WoW and AC pay with special cases everywhere |
| **B.** A separate area, watchers travel there | Nothing new in the rules | The duel vanishes from the village. Watchers must leave, and be units that nothing can touch: the same 20 places |
| **C.** The duel is a small area **within** the village: same map, own world, and both show their units to each other | A duel is a match in every respect: countdown, talents, score, clean end. **No line of `game` changes, and no watcher can touch it, because they are not in it.** Watching is simply standing near | `Observing` must learn to show units of a second world. That is the work |

**C is proposed.** How it works:

- `areas` gets `within`: this area lies inside a copy of that one. Its two seats are markers in the ring. It is stepped right after its village by the same thread, so an area is still the unit of work. ARCHITECTURE and SERVER.md must say so first.
- **The ring** is a part of the map with a fence of light: solids with `letsSightThrough`, higher than any jump. It keeps the crowd out and the fighters in, for throws, Dash and Lunge too, so nobody runs away or falls over an edge and WoW's 50 yards are not needed. Same map for both, so the client loads nothing.
- **Challenge** somebody within 10 yards. If accepted, both leave the village's world and stand in the ring; 3 s, then they fight to the end. After 4 s both stand at the ring's edge in the village, as new units: full health, no effects, cooldowns gone.
- **One ring at first.** A second one is a second row. If it is taken, the challenge is refused with that word. No waiting line.
- **Seeking a match goes on during a duel**, but a ticket whose people are in a duel is passed over and keeps its place. So no duel is broken off by a match (the danger in audit 28).
- **Lost line in a duel:** the body stands and can be struck down. Nothing new.
- **Giving up** is `LeaveArea`: the unit leaves, and the last side standing wins (match.d:11).

**Watching.** An observer today is a unit. It becomes a *viewer*: the outgoing messages, what was told, and a place to look from. A **guest** is a viewer who looks in from the neighbouring world:

- Sees units within the village's sight, and never one that is stealthed: a watcher could tell a fighter.
- Gets the public messages only: spawn, positions, health, casts, hits, effects, zones. Never `MatchState`, since the client stops its own player when a match is over; instead `RingState`.
- Numbers of units, zones and sides are moved by a fixed amount, so that they cannot meet the village's own: ring 1 is units 1001 and 1002, sides 1 and 2. The tick in a message is that of the receiver's own area. This happens in **one place**, when a message is given to a guest, by marks on the message's fields (`@OfUnit`, `@OfZone`, `@OfSide`, `@OfTick`) that the compiler checks.
- Positions of both worlds go in the same `Snapshot`. The origin must come from the map and not from the first seat (fault 10).
- What a watcher sends against a fighter names a number that the village's world does not have, and so nobody (area.d, `world.at`).
- **The fighters see the crowd** by the same code the other way round. A step of its own, last.

The scroll exam and later cups can use the same: stands are a yard, the fight lies within it.

### 3.7 Lost connections, everything together

| Where | What happens | Number |
|---|---|---|
| Village | The body stands, then goes | 60 s, as today |
| Match, duel | The body stands to the end. With nobody left it goes on for a while | 30 s, as today |
| Mission | The body stands and can be hit. The area waits for the last one | 300 s, TC's MAX_OFFLINE_TIME for battlegrounds. TC keeps an empty dungeon for 30 minutes |
| Over while away | On return: the village, and what B and C have kept for them | |
| Party | Away, later out | 2 and 10 minutes |
| Queue | Place lost at once, as today | |
| Question | Counts as no | |
| Server stops | All areas and parties are gone. Login leads to the village | |

A person is forgotten only when no area **and no party** holds them (today whereabouts.d:235 looks at areas only).

## 4. Messages and tables (all proposals)

Numbers from 39 on are given while building, so that the four plans do not meet. All reliable, all `inArea`.

| Message | To | Fields | Rate |
|---|---|---|---|
| `PartyAsk` | server | `act` (invite, leave, remove, lead), `unit` for an invitation, `member` for the others | 4 |
| `Challenge` | server | `unit` | 2 |
| `Answer` | server | `question`, `yes` | 4 |
| `ChoosePlace` | server | `place` | 2 |
| `LeaveArea` | server | `area`, its number, so that a late press does not leave the next one | 2 |
| `Question` | client | `question`, `kind` (party, duel, trip; B may add), `from` (name), `subject` (place or 0), `seconds` | |
| `QuestionGone` | client | `question`, `why` (answered, late, withdrawn) | |
| `Denied` | client | `why` (full, taken, busy, tooFar, notLeader, inParty, tooMany, ringTaken, closed) | |
| `PartyState` | client | `you`, `leader`, up to 5 members: `number`, `name`, `class`, `away` | on change |
| `PartyNews` | client | for each member: `number`, `map`, `sameArea`, `unit` (0 out of sight), `health` in 255 parts, `dead` | 1 a second |
| `PlaceList` | client | up to 16: `place`, `state` (open, partyThere, partyTooLarge, notYet). Empty: close it | |
| `RingState` | client | `tick`, `ring`, `phase`, `startsInMs`, the units with side, `winner` | on change |

| Table | Change |
|---|---|
| `area_kinds` | `entry` (login, queue, gate, challenge), `restMs`, `spare`. New rows `mission` (sight 100/110, sendEvery 3, waitMs 300,000, loadMs 10,000, startMs 0, restMs by B) and `duel` (startMs 3,000, waitMs 30,000, restMs 4,000). `match`: restMs 10,000. `yard`: spare 6 |
| `areas` | `within`, `back` (markers where one returns; without it, where one stood), `mission` (B). For a `gate` area `perSide` is the largest party |
| `gates`, new | `map`, `marker`, `reach`. One row: tomoshibi, road, 4 |
| `places`, new | `area`, `order`, `condition` (B). Name and spot on the picture are the client's rows (D) |
| `party_rules`, new, one row | `most` 5, `inviteMs` 60,000, `tripMs` 20,000, `leaderAwayMs` 120,000, `awayMs` 600,000, `askAgainMs` 10,000, `challengeReach` 10 |
| `map_markers` | `road`; `ringBlue`, `ringRed`, `ringsideWest`, `ringsideEast` |

**Files in `server`:** new `travel.d`, `parties.d`, `asking.d`, `queue.d` (from whereabouts.d:169-205), `rings.d`, `roads.d` (the gate one walks through; `gate.d` is the network's). `observing.d` has 350 lines: the viewer gets a file of its own, `viewer.d`.
**Options, settings, programs:** none new, except that measuring (step 9) needs a small program `apps/crowd`. It must be approved, or live in the tests of `apps/rehearse`.

## 5. How many, and how it is measured

**Worked out, not measured.** Audit 8 §4.4: a snapshot is 58 + 12 for each other unit + 4 bytes, 20 a second. In a full village (39 others and 4 residents) that is 578 × 20 = **11,560 bytes a second** for each person, 462 kB for one village, 2.3 MB (about 18 Mbit) for five. Watching a duel adds 480 and some hundred for its events. One village compares 40 × 44 pairs in a step, 105,600 a second.
So the network and the garbage collector are more likely limits than the rules: each viewer gets a new list in every step (observing.d:270), and each message is copied (player.d:156).

**Goal for the first public evening (ours): 200 people in one process,** as five full villages, or 100 duels and matches. A step has 16.7 ms. Asked for: 99 of 100 steps under 8 ms, the worst under 16.7 ms.

- **What the server counts itself,** always: time of a step split into gate, rules, telling and sending; median, 99th, worst, over the last 10 s; people and areas; bytes for each person; steps skipped (main.d jumps ahead after 0.25 s without a word). One line every 10 s instead of only on a change.
- **The crowd:** clients without a picture, over the real messages. They walk, turn, talk, seek a match, duel. First in one process over memory links, for the rules alone; then over TLS from a second process. The recipe: 40, 80, 200, 400, then until it breaks. **Write the breaking point into SERVER.md.** Release build, 10 minutes each.
- **The bad case:** 40 people in one spot while two duel, and all village people log in within 5 s.
- **If it is too slow, in this order:** remove the repeated lists; send distant people less often (SERVER.md, "Crowds"); step areas on several threads, since they share only rules and maps that never change. Nothing of this before it is measured.
- **When full:** a village refuses at `most`, the gate at 1,000 connections (gate.d:24). If the 99th percentile stays over 12 ms for 10 s, no new area is opened and login says `full`.

## 6. The steps

Each passes `tools/check.sh` alone. Steps 1 to 5 carry the user's first point (the cart), 6 to 8 the second (training ground).

| # | What | Test, worked out by hand | Done when |
|---|---|---|---|
| 1 | **Kinds by `entry`,** `restMs`, ends without a mode, people in every kind, computers only from the queue. Documents of fault 13 | An area that ends without a mode gives no computer for 1 person and no `MatchState`. All existing server tests unchanged | The village and the match play as before |
| 2 | **People by account and session in tables, not lists.** `travel.d` with reserve, let go, enter. Back to where one stood. A village counts who is away | 40 in the village, one goes to a match, a 41st logs in: gets another copy; the first comes back to the same number, within 0.1 yard of the old place | Going and coming back feels like one place |
| 3 | **Asking and parties** | Invite at 0 s, yes at 59 s: party; at 61 s: gone. Leader away 119 s: still leader, 121 s: the next. Party of 2, one leaves: none. Members in two areas and after a match: same party | Two clients see each other as a party before, during and after a match |
| 4 | **The road and the list of places,** `LeaveArea` | From marker `gate` 10 yards west: list after at most 0.25 s, once. A choice sent from the bridge: `Denied`. Arriving opens nothing | One person walks out into an empty road and back |
| 5 | **Going together** | 3 members, one yes, one no, one silent: after 20 s two are in one area on one side. The third goes to the gate later and lands in the same area number. A lost line for 299 s: same unit | Two people do B's cart mission together, also with 100 ms and 2% loss |
| 6 | **Duel within the village,** not yet seen by others: `within`, ring, challenge | A duel gives the same events as a match with the same seed and keys. Two duelists return with full health at the ring. A match found during a duel waits | Two people duel without any loading |
| 7 | **Viewers and guests:** first the split without a change of behaviour, then watching | A watcher at 99 yards sees two units more, at 111 none. A stealthed fighter: `RemoveUnit`. A healing spell at 1001: no target. **The duel with 0 and with 38 watchers gives the same events, byte for byte** | A third person stands at the fence and follows the duel |
| 8 | **The fighters see the crowd** | 38 more in the snapshot, 9,120 bytes a second more | The user likes it. Otherwise it is left out |
| 9 | **Measuring,** can begin after step 2 | Section 5 | The breaking point stands in SERVER.md |

## 7. Dangers

- **Step 7 is the largest.** If it takes too long, watching can start with the names, health bars and the result from `RingState` alone.
- **The client believes in sides** (client sides.d, models.d:42): a watched fighter would look like an enemy one could attack. D must take the units in `RingState` out of targeting by Tab and out of attacks.
- **`EnterArea` for a map already loaded** must not blacken the picture (D), or the ring loses its point.
- **More than 40 people open a second village.** That is a copy of a lasting place. SERVER.md's patent note asks for legal advice before such copies ship. A larger `most` is the alternative, after measuring.
- **Two owners.** Steps 2 and 3 of a move are one step today. With storage they are not. The state "on the way" is built now so that this does not change later.
- **A question as a nuisance:** 10 s after a no, one at a time. Ignoring somebody comes with chat.
- **A place too full of messages:** `PartyNews` is for 5 people at most, never for a clan.
- **The server still listens on this machine only.** Nothing here changes that.

## 8. Questions for the user

1. **Should the training ground lie inside Tomoshibi or be a place outside the gate?** Suggested: inside, on new ground north of the street, about 40 by 40 yards. Everybody passes it, and few players are not divided over two places. (The same code does both.)
2. **When the leader chooses a mission, do those who say yes go at once, or only if everybody agrees?** Suggested: whoever says yes goes after 20 s at most, and the others can follow later through the gate.
3. **May a party be five, as in WoW, though the scroll exam needs three?** Suggested: yes. Each mission says how many it allows.

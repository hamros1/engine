# Plan B: missions

**One of four detailed plans behind [PLANS §27](../PLANS.md). Where they disagree, §27 decides. Nothing here is agreed until §27 is.**

Only a plan. Nothing was built or run. Paths are in this repository at commit e16e33d. G = game/source/engine/game, S = server/source/engine/server, H = apps/server/source/engine/apps/server.
Emulators are in the emulators on the developer's machine (TC = TrinityCore 3.3.5, CM = CMaNGOS). Everything new is a proposal until the user has said yes (tables in part 3).

## 1. What is there, and what is missing

There, and used as it is:
- People who live in a place: `PersonDef` G/people.d:20, what they say and when `TalkDef` :36 and `talkFor` :45, the distance `mayTalk` :55, their walk `Stroll` :62.
- Two computer minds: `Practice` plays a class like a player (G/practice.d:148), `Encounter` plays a boss from rows with phases, moves and rage (G/encounter.d:121).
- `Partner` (G/partner.d:34) chooses whom to fight and keeps to them. `Computers` (S/computers.d) gives empty seats a mind.
- Units can come, leave and be restored between two steps (G/presence.d:28, 80, 98), on any side. `SpawnUnit` already tells the health and the highest health of each.
- Areas opened from rows (S/arearows.d:16, 30; S/areamaker.d:72), and thrown away when they end (S/whereabouts.d).

Wrong or missing, and the plan stands on it:
| Where | What | Step |
|---|---|---|
| G/match.d:12 `updateMatch` | Asks only whether there is a mode, not which. Any mode ends when one side is left, so a road without robbers yet would be won in its first step | 1 |
| G/step.d:63, S/area.d:269 | Nothing runs once `world.ended` is set, so an end that is set between steps would never be told. The verdict must be handed in before a step | 1 |
| `MatchEnded`, `MatchState.winner` | One winner. In the exam several teams pass or fail, each for itself | 1 |
| apps/studio minds.d:14 `mindOf` | The only place that gives a creature its boss mind. The server cannot run Narai | 2 |
| H/house.d:41, 53, 127 | Loads no boss rows, makes every practice row an arena opponent, refuses creature classes | 2 |
| S/computers.d:42 | Chooses the nearest enemy anew in every step, not by `Partner`: two answers to one question | 2 |
| S/arearows.d:65, H/house.d:35 | No people where the area ends. The cart needs its carrier there | 2 |
| S/area.d:79 | People are always side 0 | 2 |
| G/people.d:33 `TalkWhen` | Only "always" and "newcomer". No answers to choose | 3 |
| S/whereabouts.d:122, 217 `played` | Counts every area that ends: a mission would make a newcomer an experienced fighter | A |
| S/whereabouts.d:178 `first(true)` | The arena is "the first area that ends". With a road in the rows it could be the road | A |
| G/people.d:135 `Stroll` | Walks in a circle for ever, and is put at its next stop when stuck. A carrier walks once, and must not jump | 5 |
| S/auraplaces.d:38 | Passive auras are not told, so Narai's ring is invisible to other players | 9 |
| client view/matchview.d:45, 83 | Always takes the first match mode | D |
| class_stats | Our classes have numbers at level 80 only, so "weaker" cannot be a lower level | 6 |

### What WoW and the emulators do, and which faults we avoid
- **Escort.** The carrier walks only while not fighting (TC ScriptedEscortAI.cpp:163). Known fault: when nobody is within 100 yards the carrier vanishes, but the quest does **not** fail
  (:217-246), and the player is left with a quest that cannot be finished. If the carrier dies while the player who began it is offline, nobody's quest fails (:54-73). CM fails it for the
  group (escort_ai.cpp:135-165). *Ours: the carrier waits when nobody is near. The mission belongs to the side, not to the player who began it.*
- **Credit.** TC's SmartAI gives a dead member with a corpse no credit for an escort (Player.cpp:16044). *Ours: the whole side wins, standing or fallen.*
- **Talk options.** TC filters options by their conditions when it shows them (Player.cpp:13886), and at the choice tests menu and item, but not the conditions again (:14087-14122).
  The distance is tested (MiscHandler.cpp:88-107). *Ours: all three are tested again at the choice.* The client takes at most 32 options (Ui/GossipInfo.cpp:204). Ours 8.
- **Conditions.** CM's rows with their own number, combined by and, or, not (audit 4, section 7), are the better form. GAMEPLAY.md section 6 already asks for them.
- **State of a fight.** TC's instances keep it in one place and never leave "done" again (InstanceScript.cpp:340). We do the same with the verdict.
- **Number of players.** WoW 3.3.5 does not scale. It has a full copy of the creature for each size, and a fix in one copy stays wrong in the others (audit 4, section 2). *Ours: one row and an aura.*
- **Handing in.** WoW pays when the quest is handed in. *Ours pays when the mission is won*, so that "won but not paid" does not exist. The giver only says thanks.

## 2. The design

### One mission is a small machine in `game`
`G/mission.d` holds `Mission`: one for each side that is on a mission. It is deterministic, imports only `core` and `game`, and asks no clock.
- **before(world)**, ahead of a step: spawns the units of the stage whose time has come, stands the fallen up, hands in the verdict. **after(world, events)**: ticks off goals and goes on to the next stage.
- The server calls both from `Area.advance`, Studio and the tests call the same two. The server's own part (`S/missions.d`) only turns its state into messages.
- A **stage** is a row and is over when all its goals are met. Stages go in order. A goal without a stage holds for the whole mission.

**Kinds of goal** (each is code with a handler, everything else is rows):
| Kind | Met when |
|---|---|
| talkTo | a living player of the side has talked to this person |
| reach | the named person, or all living players of the side, are within so many yards of a marker |
| defeat | so many of the units of this stage are dead |
| protect | never "met": the mission is lost when this person dies |
| carry (exam, step 11) | a living member of the side bears each of the named auras |

### How an area ends
`match_modes` gets `ends`: `lastSide` (today's rule, unchanged for the arena) or `goals`. With `goals`, `updateMatch` does not count the living. It ends the match when every side with a mission has
a verdict, or when the time is up, which loses for whoever has none. A verdict is `won`, `home` or `lost`, is set once and never changes. The area is then thrown away as today.

### Who is in it
- `people` says **who** somebody is: name, class, level. Robbers and wanted enemies are rows there too. `map` and `stops` become optional: only those who live somewhere have them.
- `mission_units` says **when, where and on which side** they come: stage, marker, delay, task, and whom they go for.
- The mind follows from the class as in Studio: a creature gets `Encounter`, everybody else `Practice`. `mindOf` moves to `G/minds.d`, and Studio and server use that one.
- `aim`, in `Partner`, for every computer unit: **nearest** (today's rule), **ward** (goes for the protected person, and for whoever is nearest once that person cannot be seen),
  **fixed** (stays with one person for some time, then takes another; PLANS section 15). No unit is named in code.

### The carrier
Task `escort`: she walks to the marker of the open `reach` goal that names her, in a straight line at walking speed (2.5 yards a second, so 80 yards are 32 s), using `Stroll` without its circle.
She stands still while a living enemy is within 15 yards (agreed on the first-mission page) or while no living player is within 30 (ours). She never vanishes. Pushed off the way, she walks back to it.
In a stage without such a goal, as in the ambush, she stands.

### How enemies fit the number of players
Counted once, when the area opens, and not changed when somebody leaves. Two tools, both rows:
1. `mission_units.fromPlayers` and `toPlayers`: an enemy that comes only for some numbers of players. The cart does not use it: it has two robbers for everybody, as agreed.
2. `mission_scales`: mission, players, a passive aura that enemies are born with. It changes health and damage through effects that exist (`modStatPercent`, `modDamageDonePercent`).
   `spawn` must take the aura **before** it fills the health (G/presence.d:61-72). Today it cannot, so step 6 adds that.
The full numbers are for two players. Alone gets a weakening aura, three a strengthening one. The sizes must be measured, see step 7. The enemy's moves are the same for everybody.

### Falling, losing, leaving
- Whoever falls stands up beside the protected person, with full health (`World.restore`), once no enemy of the stage is alive. `missions.fallen` says `stand` or `stay` (the exam).
- All players of a side down at once, or the protected person dead: `lost`. It costs nothing, and the mission can be taken again at once.
- A lost connection: the unit stands as in every area (A's rule). If nobody is left when A's waiting time is over, the area closes and nothing is recorded.

### The choice halfway
A stage may carry a `choice` and its time. The person who speaks opens the bubble for the **whole side, at any distance**, on the same path as every other talk. No goal is open and no enemy comes meanwhile.
- "Home" from anybody means home at once: verdict `home`, no failure, may be taken again. "On" needs everybody who is connected and has not fallen for good.
- When the time is up without everybody's "on", it is home. So nobody is dragged into a harder fight by silence.
- Going on may raise the rank (`mission_stages.rank`). The offer never says that there is a choice: that is the lie.

### Talk options, and taking a mission
- A page shows up to 8 options whose condition holds. The server remembers for each player which page and which options it showed, forgets it at the next page or on leaving, and tests page, distance
  and condition again at the choice.
- An option **does** one of: `close`, `say` (another page), `take` (a mission), `goHome`, `goOn`.
- `take` alone: taken. In a party: each member gets the offer in the same bubble, wherever they are, and it is taken when all have said yes within 30 s. One no, or too many players, and nothing happens.
- A party has at most one taken mission. It is kept in memory only: if the server stops, it is simply not taken. It begins when the party chooses its place at the gate (A).
- Conditions are asked through a small interface with facts (missions done, matches played, players in the party), so that `game` knows neither the store nor the network.

### The cart mission, completely as rows
```
[missions]      cart_of_oil: rank C, area old_road, giver akari, order 1, leastPlayers 1, mostPlayers 3, fallen stand
[mission_stages]                                        [mission_goals]
 1 ready     says cart_ready                             ready:     talkTo  hotaru
 2 out                                                   out:       reach   hotaru, marker bend (25 yards), within 2
 3 ambush    says cart_ambush                            ambush:    defeat  1
 4 truth     says cart_truth, choice, choiceMs 30000     truth:     none: over by the choice
 5 onwards   rank B                                      onwards:   reach   hotaru, marker ford (55 yards), within 2
 6 behind    says cart_behind                            behind:    defeat  1
 7 lamps                                                 lamps:     reach   hotaru, marker post (80 yards), within 2
                                                         (no stage): protect hotaru
[mission_units]
 hotaru         stage ready    side 0  at cart    task escort
 robber_left    stage ambush   side 1  at thicket task fight  aim nearest
 robber_behind  stage behind   side 1  at rocks   task fight  aim ward
[mission_scales]  1 player: robbers_few     3 players: robbers_many
[mission_rewards] won: look paper_lantern
[talk_options]    akari_cart: "I will go" take cart_of_oil, "Not now" close.   cart_truth: "We go on" goOn, "We go home" goHome
[conditions]      cart_new: not missionDone cart_of_oil       (Akari's thanks have cart_done: missionDone cart_of_oil)
```
What it plays like: the first robber comes from the left and takes the players on. Hotaru then admits that the jars are not all oil and that somebody knows it. Whoever goes on meets the second robber, who
comes from **behind and runs for Hotaru**. He starts about 25 yards away, in the open, so that he is seen for over three seconds: a team that has all run ahead sees its mistake in time.
No line above needs code of its own. Hotaru also goes on walking in the village: the two are different areas. The cart itself is a look on the carrier and no unit (D).

### Check: one black book enemy (Narai)
```
[missions]      black_book_narai: rank A, area court_wanted, giver genta, mostPlayers 3, fallen stay
[mission_stages] 1 hunt      [mission_goals] hunt: defeat 1      [mission_rewards] won: title
[mission_units]  narai  stage hunt  side 1  at centre  task fight  aim fixed     [mission_scales] 1, 2, 3 players
```
It fits. Phases, moves and rage stay in the encounter rows. It needs three things that the cart does not: boss rows on the server (step 2), `fixed` and a message that says whom he is after and what phase
he is in (step 9), and his ring shown to everybody (step 9). His rage is at 5 minutes, and he has 1,800,000 health: whether one player can do that is to be measured.
`Encounter.think` takes one enemy, so moves that hit several people must find them through their spells, as today. A move that *chooses* a second person would be a new kind, and is not planned.

### Check: the scroll exam
```
[missions]      scroll_exam: rank B, area exam_wood, fallen stay, leastPlayers 3, mostPlayers 3
[mission_stages] 1 wood, 2 tower   [mission_goals] wood: carry scroll_heaven, scroll_earth    tower: reach all living players, marker tower
[mission_auras]  scroll_heaven for sides 0, 2; scroll_earth for sides 1, 3; passesOn when the bearer falls
```
It fits: one `Mission` for each side, and a verdict for each, so two of four teams pass. New: the goal `carry`, a scroll that is an aura on its bearer and passes to whoever brought them down, and one table.
A pair that is lost again after stage 1 must count: `carry` therefore holds until the end, and `tower` is met only with both. Computers fill empty seats as in the arena.
Not solved by rows: **waiting outside the tower for whoever has won a pair is the safest way to play.** Proposal: four ways in, and a side that holds both is not marked for others. To be settled on its own page
before step 11, together with a second way to pass for a team that fought well.

## 3. Messages and tables

All names and numbers here are **proposals**. "Ours" = there is no WoW number for it.

| Table (file) | Columns |
|---|---|
| match_modes (is there) | + ends (lastSide, goals); new row `mission` id 2, limitMs 1,200,000 (ours) |
| people (is there) | map and stops optional; new rows robber_left, robber_behind (names and classes: user) |
| conditions | id, test (missionDone, playedMatches, partySize), mission, least, not, all[], any[] |
| talks (is there) | `when` becomes `condition`; its rows change with it, and TalkWhen goes |
| talk_options | talk, order, condition, does (close, say, take, goHome, goOn), next, mission. The words are in the client's `talk_option_texts` |
| missions | id, rank (D, C, B, A, S), area, giver, order, condition, leastPlayers, mostPlayers, fallen (stand, stay). The words are in the client's `mission_texts` |
| mission_stages | id, mission, order, rank, says, choice, choiceMs |
| mission_goals | mission, stage, order, kind, person, place, within, count, spell |
| mission_units | mission, stage, person, side, place, afterMs, task (fight, escort, stand), aim (nearest, ward, fixed), fromPlayers, toPlayers |
| mission_scales | mission, players, spell |
| mission_rewards | mission, verdict, look or title (C's names) |
| mission_auras (step 11) | mission, side, spell, passesOn |
| spells | robbers_few, robbers_many, narai_few, narai_many (passive), scroll_heaven, scroll_earth |

| Message | Way | Fields |
|---|---|---|
| TalkPage 38 (grows) | to client | + options[8] (numbers), secondsLeft. With secondsLeft it stays open at any distance |
| ChooseOption | to server, 4 a second | unit, talk, option |
| MissionOffer | to client | mission, by (name), secondsLeft; mission 0 takes it back |
| AnswerOffer | to server, 4 a second | mission, yes |
| MissionState | to client | tick, mission, stage, rank, goals[8] of (goal, have, need). Whole, on each change and on coming back |
| MissionResult | to client | mission, verdict, rank, rewards[4] |
| EncounterState (step 9) | to client | tick, unit, phase, after whom, rageInMs. PLANS section 15 |

The numbers of the messages are given out when the four plans are put together, so that no two take the same. Other numbers, all ours: 8 options, 30 s for a choice and for an offer, carrier waits beyond 30 yards.
New files: G/mission.d, G/missionrows.d (G/defs.d has 484 lines and takes no more), G/minds.d, G/conditions.d, S/missions.d. S/area.d (294 lines) gets only the calls.

## 4. The steps

Each is one change with its own tests, on the real rows, with numbers worked out by hand.
1. **An area ends for its own reason.** `match_modes.ends`, verdicts for each side, `updateMatch` by kind.
   Test: one living side in `goals` does not end after 1,000 steps; two sides, one won and one open, goes on; both settled ends in the next step and says so once; the time limit ends it.
   Done when the arena's tests pass unchanged.
2. **One mind for Studio and server.** `G/minds.d`, boss rows in house.d, `Computers` through `Partner` with `aim`, people on any side and in areas that end. Arena opponents only from classes that may be chosen.
   Test: with two enemies at 10 and 8 yards a unit keeps the first, and changes at under 5; `ward` goes past a nearer player; Narai on the server makes the same moves as in Studio from the same seed.
   Done when Studio has no mind choice of its own left.
3. **Conditions and options.** `conditions`, `talk_options`, ChooseOption, today's talks moved to them.
   Test: not/all/any by a truth table; refused are an option that was not shown, one from an older page, one from 6 yards away (reach is 4 + 1.5), and one whose condition has stopped being true.
   Done when Akari has two answers in the village and the old talks say the same as before.
4. **The machine.** `Mission` with talkTo, reach, defeat, protect, stages, units by rows. No escort, no server.
   Test: a mission in rows of the tests' own set runs from beginning to end; the protected one dies in the same step as the last enemy: lost; two runs from one seed are equal.
   Done when it runs in `game` alone.
5. **The carrier.** Task `escort`.
   Test: 25 yards take 10 s, 600 steps; she stands at an enemy 14 yards away and walks at 16; she waits when the player is 31 yards away; knocked away she comes back and arrives.
   Done when she cannot be brought to a standstill for good by any push in the tests.
6. **On the server.** `S/missions.d`, MissionState and MissionResult, spawn with an aura, falling and standing up, taking alone. Needs A's area kind and C's receipt (a stand-in in memory until then).
   Test with two connections: both see the same goals; one leaves and comes back and gets the whole state; the number of players is counted once; a weakened robber is **born** with full, lower health.
   Done when a mission is played on an existing map by two test clients.
7. **The cart.** The road (A and the map's maker), the rows, texts, the two scaling auras.
   Measure: 200 fights each with computer players for 1, 2 and 3 players, for every class. Proposal to start from: alone 40% less health and 30% less damage, three 40% more health. Aim: about 8 of 10 won.
   Computer players are not people, so the user's play decides. Done when the user has played it alone and with a second player.
8. **The choice, and the offer to a party.** Test: on+on goes on, on+home is home, on+silence is home after 30 s, whoever has no connection is not asked; home gives no reward and can be taken again at once.
   Done when the whole cart mission works for two. *This is the end of the first batch.*
9. **Black book, after the training ground.** `fixed`, EncounterState, the ring visible, Narai's rows. Test: the one he is after is told before his next move; when they fall he takes another at once.
   Done when two players beat him on the server.
10. **More pages for the book**, one enemy at a time, as rows. Done when the second one needed no code.
11. **The exam.** After its own page: `carry`, scrolls, four sides, computers in empty seats. Test: the scroll passes on once and is never doubled or lost, also when its bearer leaves; two teams pass, two fail.

## 5. Dangers
- **Too much at once.** Steps 1 to 8 touch areas, talk and minds. Steps 1 to 3 are useful alone, and can be merged and played before there is any mission.
- **The arena changes unnoticed.** Step 2 changes how computer opponents choose. With one enemy the result must be the same as before, and a test must say so.
- **Weak auras are numbers of ours.** Each needs the user's yes, and must be measured again when the stats are redesigned.
- **Practice players are poor bodyguards.** They fight, but guard nobody. With one, "alone" is not the same as "two".
- **A healer can outlast everything.** Dampening does not run in missions. The time limit is the only end; rage does it for bosses.
- **Players hold the mission up** by not talking to Hotaru, or by standing far away. The time limit ends it. It costs nobody anything.
- **Rows that do not fit together.** At the start it must be refused: a stage without goals and without choice, a goal for a person who never comes, a marker that the map lacks, `ward` without somebody to protect.
- **The lie wears off.** The second time everybody knows it. That is why Akari has a different talk once it is done, and why later missions should not all lie.

## What I need from the others
- **A:** an area kind that ends and is not chosen by matchmaking; opening the area of a mission for one party, with the number of players; `played` counts matches only; the party and who is connected; coming back.
- **C:** one receipt for each account, mission and run, which writes "done" and the reward together or not at all, and may arrive twice; the facts for `missionDone`, loaded at login; names of looks and titles.
- **D:** options in the bubble, a bubble that stays open at any distance, offer, goal line and result, the mode from the area and not the first row, the cart and the lantern as looks, the mark on whom a boss is after.

## 6. Questions for the user
1. **Is there already a lie in the first mission?** After the first robber Hotaru admits that the jars are not all oil, and you choose: home, or on to the second robber. My suggestion: yes. It is the scene that
   makes it a ninja story, and it can be taken out again as rows.
2. **What do you get if you go home there?** My suggestion: no lantern, but no failure either, and you can take it again at once.
3. **What if two friends choose differently?** My suggestion: then both go home. Nobody is forced into the harder fight.
4. **May a fallen friend stand up again when the robbers of that fight are beaten?** My suggestion: yes on the road, no against the black book and in the exam.
5. **May Hotaru be the one who pulls the cart, and may up to three go along?** She already goes round with the oil. My suggestion: yes to both. The robbers' names and classes I would send with the page for the batch.

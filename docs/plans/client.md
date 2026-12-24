# Plan D: the client (23 December 2026)

**One of four detailed plans behind [PLANS §27](../PLANS.md). Where they disagree, §27 decides. Nothing here is agreed until §27 is.**

Planning only. Nothing was written in the code, built or tested. Files are in this repository at commit e16e33d; "client/" is client/source/engine/client/, "studio/" is apps/studio/source/engine/apps/studio/.
Every new name and number here is a **proposal** and stands in the table in section 3. WC: is the client source in the client source on the developer's machine, TC: is TrinityCore. WoW's FrameXML was not available here and was not read.

## 1. What is there and what is missing

**There, and reused**
- The talk bubble (client/talkwindow.d:22, rows talk_root and talk_words in data/ui/widgets.txt). The server sends only a number and the client has the words (online.d:221). It closes by distance or death.
- Names over heads, red paper for those who live there (client/nametags.d). The torn paper button "FIND A MATCH" (client/seekbutton.d). Banners (client/banner.d). Small frames (client/members.d). A text field (ui/source/engine/ui/textfield.d). Ink shapes and our own letters (client/ink.d, client/lettering.d).
- The screen goes dark, the place is loaded, the server hears it (studio/atlas.d:63). WoW also answers only after loading (WC:Client.cpp, LoadNewWorld).
- Models made from rows of simple shapes (studio/shapes.d:314, raise; the lantern post in data/look/thing_pieces.txt has a paper lantern already).

**Wrong or missing, and this plan stands on it**

| Where | What |
|---|---|
| client/state.d:161, :167 | Picture is thrown away on every EnterArea. A party, a mission's progress, a clan or worn looks kept there would be gone after each journey |
| client/state.d:27 | One TalkPage, with no answers. client/hud.d:49: Spot has no number for which answer was clicked |
| client/play.d:160-164 | F1 to F5 count everybody on the own side. In the village that is strangers and Akari |
| client/models.d:197 | Friends and enemies are shown only when the world has a mode, and by side. A party is not a side |
| client/members.d:13-14 | No picture of a member who is far away, in another place or offline |
| client/online.d:102 | maySeek is "no match here". Names also hang on it (:493), so an area with a mission would show the match button |
| client/online.d:426, client/ending.d:32 | FIGHT!, VICTORY, DEFEAT are fixed words for everything that has a MatchState. A mission and somebody who only watches need others, or none |
| client/online.d:309, :462 | One body for each class. Two players of one class share one Fighter, so nobody can wear anything of their own |
| client/view/fighter.d:57, :77 | Things can be fastened to hands and forearms only. The waist bone is known (client/view/attachments.d:72) |
| client/view/matchview.d, arrange | Takes matchModes[0] for whatever has a match. Wrong as soon as there are two modes. A must send which |
| studio/fight.d:363-366 | Between two places nothing is drawn at all, so there is no loading picture |
| client/hud.d:355 | A clickable thing that spotAt does not know becomes the focus frame. A forgotten window would set the focus when clicked |
| client/lettering.d | Our ink letters are A to Z, digits and , + - ! only. No question mark, colon or slash, and no å, ä, ö. Longer text uses the text font |
| ui/source/engine/ui/defs.d | No model inside a window, no scrolling, text in a widget row at most 64 signs |

**Files near 500 lines** (tools/checkdeps refuses more)

| File | Lines | Divided first into |
|---|---|---|
| client/state.d | 500 | Messages about the player and not the place go to a new client/standing.d. state.d only forwards |
| client/online.d | 497 | speak, talkOf, namesOf, seek (:102-116, :209-248) go to client/social.d. countDown (:412) goes to client/ending.d |
| client/play.d | 495 | ofInterface and what it calls (from :206) go to client/clicking.d |
| client/models.d | 488 | The two lists at :197 go to client/partyframes.d |
| client/hud.d | 459 | A new client/windows.d holds all new windows, with one find, press, show, draw and close. hud.d calls it in five places |
| studio/fight.d | 498 | Its long test (from :432) moves to the test folder, as the others are |
| client/view/stage.d 499, visuals.d 496, matter.d 488, animator.d 490, input/controls.d 493 | | Not touched. view/presentation.d (475) gets at most ten lines |
| protocol/messages.d | 441 | About 15 messages from four planners do not fit. New messages go to protocol/social.d and join the same list (:439) |

## 2. The design

**The client never counts.** It shows numbers, times and answers that the server sent. A button is pressed once, turns grey, and waits for the server's answer. If the answer is no, the server's reason stands in the red line for errors that is there today (hud.error).
**Windows stay in D for now.** ARCHITECTURE.md wants new screens as Lua scripts one day, but the module uiscript does not exist. ARCHITECTURE.md gets rows for the new files, before the code.
**No new key.** Everything is clicked, or opened from the Escape menu.

### 2.1 Answers in the talk bubble (the mission offer)
*What you see:* Akari's bubble as today. When her words are all there, two torn strips of ink lie under it: "I will go" and "Not now". For a mission a red seal with the rank (D) hangs at the corner of the bubble, and one line says what one gets: "A paper lantern for your belt". Pointing at a strip fills it with red.
- One to four answers. The server sends the numbers of the answers that are allowed; the words are rows in the client. As in WoW, where the server sends the options and checks the chosen one again (WC:Ui/GossipInfo.cpp:204, :366).
- "Not now" closes the bubble and costs nothing.
- **The friend beside you** sees a strip at the top of the screen: "Erna starts The oil cart. Will you come?" with Yes and No. WoW asks the same way (WC:Ui/QuestFrame.cpp:906).
- Not keys 1 to 4: they are abilities, and somebody would answer by mistake.

### 2.2 The map at the gate
*What you see:* you walk into the gate and a sheet of old paper unrolls over the middle of the screen: hills, a river and roads in black brush strokes, a small red lantern for the village. Each place is a drawing with its name and a rank seal. Open places are inked. Closed ones are pale and say why when you point at them ("Nobody has asked you to go there yet"). Click a place, and a strip appears below: "Go to the old road" and who comes along. Click it and you leave.
- The server opens it, because it alone knows that you stand in the gate and what is open. Walking away or Escape closes it. The same as WoW's flight map (WC:Ui/TaxiMapFrame.cpp:485: the server sends what is known, rows say where the dots are).
- If the party travels together, the others see "Erna has opened the map" and later a yes or no strip. Who may choose is A's decision.
- The map is one sheet with strokes from rows. No scrolling, no zoom.

### 2.3 The goal line and the choice halfway
*Goal line:* one narrow strip of ink at the right edge: the rank seal, "The oil cart", and under it one line, "Bring the cart to the bridge" or "Robbers 1 of 2". When a goal is done, a red brush stroke goes through it and the next one slides in. There is never a list of ten. It can be moved as other parts can (client/hud.d:137).
- The server sends the goal's number and both counts. WoW's client counts items in its own bags (WC:Ui/QuestLog.cpp:1328-1480); that is what we do not copy.

*The choice halfway:* a short black flash, then two large strips side by side in the lower third: "Go home" (paper white) and "Go on" (red, with the new rank seal, C or B). Under each are the names of those who chose it, and a thin line that gets shorter with the time left. "Go home" says underneath: "The mission is done. You get your lantern."
- You can still move and fight. The strips lie above the action bar and not over the fight.
- What happens when nobody answers, or when two disagree, is B's rule. The client shows votes and time only.

*The end:* the banner says "MISSION DONE" or "HOME AGAIN", never DEFEAT, since failing costs nothing. The words belong to the kind of area, in rows.

### 2.4 Marks over people
*What you see:* over Akari's name stands a big red brush "!" when she has something for you, and a small lit lantern when she waits for you to come back. So the two differ in shape and not only in colour.
- The server sends a list of (person, mark) on arrival and when it changes. WoW asks for all marks at once and swaps one only when it changes (WC:Object/ObjectClient/Player_C.cpp:1887, :2677; Object_C.cpp:1151).
- Drawn in client/nametags.d from a new field in NameView. People beyond 30 yards have no name today; a marked one is shown up to 60.

### 2.5 Party: menu, invitation, frames
*Menu:* right click on another player where nobody fights opens a small strip beside them: "Invite", "Challenge", "Watch", "Invite to clan". Only what is possible is there; the server sends no list, it refuses what is wrong. An enemy is attacked by the right click as today (play.d, click).
*Invitation:* a strip at the top: "Erna invites you", Yes, No, and a line for the time. Only one at a time; the server holds the rest back or refuses.
*Frames:* the small friend frames that exist, on the left. Three more states: **far** (paler, and the name of the place under it), **offline** (grey, "away"), **dead** (as today). At most four others, as in WoW (WC:Ui/PartyFrame.cpp:689); teams are three.
- Whoever is in sight is shown from the unit itself. For the others the server sends health and place now and then, as TrinityCore does (TC:Groups/Group.h:100-120).
- F1 to F5 follow the party. In a match without a party they follow the own side, as today.
- "Leave the party" is in the Escape menu, only while there is one.

### 2.6 Duels and watching
*Challenge:* the same strip: "Erna challenges you", Yes, No. Then 3, 2, 1, FIGHT! as in a match (WoW also counts 3 s, TC:Handlers/DuelHandler.cpp:39-46). Leaving the ring shows "Go back" with the seconds the server sends (TC:Entities/Player/Player.cpp:6898: 10 s). The end is a banner with the winner's name.
*Watching:* you stand at the edge and look with your own camera. At the top are two wide health bars that face each other, as in a fighting game, with names and both ultimates. Your action bar is hidden, because you can do nothing. No sound or flash that tells the fighters anything about you.
- The two bars are the target frame used twice. The free camera on a string and betting are left out.
- Fighting on one side is refused today by game/source/engine/game/space.d:13 (sides must differ). How two people in the training ground become enemies is A's.

### 2.7 The clan window
*What you see:* a tall paper scroll. At the top the crest on a banner, the name beside it. Below the members with their place or "away". At the bottom: "Invite" (the one you have as target), "Leave". Without a clan: a field for the name, the crest and "Found a clan".
*The crest:* four rows with arrows left and right: ground (round, square, banner, torn), sign, colour of the ground, colour of the sign, and a button "Another" that rolls all of them. All shapes are drawn by code from rows, so they are sharp at any size: large in the window, small beside a name. To begin with 24 signs, 4 grounds, 8 colours. WoW has the same with 170 signs and 51 backgrounds (WC:Ui/TabardModelFrame.cpp:125) and also starts at random.
- Stored as four small numbers. Nobody can upload a picture.
- The name is typed with TextField. While it is open, no key casts (as in the macro window). Letters A to Z and space, so that the crest and name can also be drawn in ink.

### 2.8 The wardrobe
*What you see:* opened from the Escape menu. The camera glides to the front of your own body, and the world behind goes dim. On the left a strip for each part of the body that has looks (first only "belt"). Beside it the looks of that part: owned ones inked, missing ones as a dark outline with where to get them ("The oil cart"). Click one and your body wears it at once, only for you. "Wear" keeps it, Escape puts the old one back. "Nothing" is always the first choice. Drag to turn yourself.
- Your body in the world is used, because a window cannot hold a model (ui/defs.d) and a second picture of it would need a new pass in the renderer. WoW uses a copy of the character (WC:Ui/DressUpModelFrame.cpp:182).
- By slot, owned and missing, preview first and then confirm: as in WoW's later wardrobe (warcraft.wiki.gg, Transmogrification and Appearances, version 7.0.3).
- Closed at once when a match is found, or when somebody hits you.

### 2.9 The black book
*What you see:* a small black book. Each page is one wanted person: a face in black ink with only the eyes in colour, the name, the rank seal, where they were last seen, and three lines "What is known". A line that nobody has found out is a black bar. Two arrows turn the pages. At the bottom "Hunt them". Someone you have beaten has a red stroke across the page.
- The server says which pages exist for you, which lines are open and what is done. Words are rows. "Hunt them" is the same answer as in the bubble.
- The face is strokes from rows, as the crest, and not a picture file.

### 2.10 Worn looks on the body
- A look is a row: which part of the body, which thing hangs there, where and how large. A thing is built from thing_pieces, so the lantern needs no model file.
- client/view/fighter.d gets a grip at the waist beside gripOf (:77). The body is still shared between players; only the list of things handed to instances (:128) belongs to the unit. Then ten lanterns cost ten small draws and not ten bodies.
- A look must not hide what a fight is read from: weapons, tendrils, growths, colours of power. Belt: at most 0.35 yards, at the left hip. The living weapon's tendrils begin at the waist, so its row can move it.
- Whoever is hidden or half seen (unseen, veiled) hides their looks too, or a lantern would betray them. The lantern glows by itself but is no lamp.
- An unknown number draws nothing and is written once in the log. It must never stop the game.

### 2.11 Loading between places
*What you see:* the dark screen gets a card: the name of the place in large ink letters, its rank seal, a brush stroke below. No bar that pretends to know how long it takes. All keys but Escape are ignored (WC:Ui/FadingScreen.cpp:50), and held keys count again when you arrive.
- The card is drawn in the one picture that atlas.follow already waits for (studio/atlas.d:68). fight.over draws the card instead of nothing (:365). Loading stays on the main thread, about a third of a second for the village. Loading beside the game is later, if a place takes more than a second.
- If the server falls silent, the existing limit of 10 s for a lost connection ends it (client/statetest.d). A server that is alive but refuses the journey must say so with Refusal, or the player waits for nothing.

### Who carries what

| Part | Existing | New file |
|---|---|---|
| Answers, strips with yes and no | talkwindow.d, ink.d | client/choices.d (used by 2.1, 2.3, 2.5, 2.6, 2.9) |
| Map, crest, faces | ink.d | client/papermap.d, client/crest.d |
| Goal line | places.d | client/goalline.d |
| Party | members.d | client/partyframes.d, client/personmenu.d |
| Watching | the target frame in otherframe.d | client/spectating.d (client/watched.d is there already and is something else) |
| Clan, wardrobe, book | textfield.d, menu.d | client/clanwindow.d, client/wardrobe.d, client/blackbook.d |
| Loading card | banner.d, atlas.d | client/card.d |

## 3. Messages and tables (all proposals)

The next free opcode is 39. **The coordinator hands out the numbers**, since four plans need some. "Whose" says who decides the contents; I say what the client must be able to show.

| Name | Direction | What is in it | Whose |
|---|---|---|---|
| TalkPage, longer | to client | also: up to 4 answer numbers, a mission number or 0 | B |
| ChooseAnswer | to server | unit, talk, answer | B |
| Ask | to client | number of the question, kind (party, mission, duel, clan), name of who asks, mission or 0, seconds left. Seconds 0 takes it back | A |
| Reply | to server | number of the question, yes or no | A |
| MapOpen | to client | up to 16 of (place, open or reason why not), who chooses. Empty closes it | A |
| ChoosePlace | to server | place | A |
| Marks | to client | up to 16 of (unit, mark: something new, waits for you) | B |
| Goal | to client | mission, rank, goal, count, of how many, state (new, done, failed) | B |
| Crossroads | to client | mission, new rank, seconds left, up to 5 of (name, vote) | B |
| Vote | to server | home or on | B |
| Ending | to client | kind of ending, name of the winner or empty, looks gained | A, B |
| PartyState | to client | up to 5 of (name, class, unit here or 0, state, health in percent, place) | A |
| PersonAction | to server | request, unit, action (invite, challenge, watch, invite to clan, leave) | A, C |
| DuelState | to client | both units, phase, seconds, do I only watch | A |
| Refusal | to client | request, reason number. Words are rows | A, B, C |
| ClanState, FoundClan | both | name, four crest numbers, up to 30 members (name, place or away) | C |
| Looks, WearLook | both | owned looks; worn look for each part of the body; request | C |
| UnitLooks | to client | unit, up to 8 worn looks. Sent on each change. On arrival they stand in SpawnUnit | C |
| BookPages | to client | up to 16 of (wanted, lines open, beaten) | B |

**Overturned on 24 December 2026:** UnitLooks was to be the only way, also on arrival. But looks say whose body somebody has now, and a body must not be shown wrong for a moment. So SpawnUnit carries them (up to 8), and UnitLooks only a change.
Goal, PartyState, ClanState and Looks are sent again after every EnterArea and after a lost connection, so the client has no way of remembering something wrong.

| Table or list | Key and fields |
|---|---|
| answer_texts | answer, text (at most 40 signs) |
| mission_texts | mission, title (24), reward (60), words for "go home" (60) |
| goal_texts | goal, text (48) |
| map_places | place, title (24), position on the paper, drawing |
| paper_strokes | drawing, points, thickness, colour. Used by map, crest signs and faces |
| crest_parts | kind (ground, sign, colour), number, drawing or colour |
| look_shapes | look, part of the body (belt first), thing, position, turn, scale, title (24), where to get it (40) |
| class_look_places | class, part of the body, moved by. Only where a class needs it |
| wanted_texts | wanted, name, drawing, up to 5 lines (80) |
| refusal_texts, ending_texts | number, text; ending, banner text, mood |
| Entries in the Escape menu | "Wardrobe", "Clan", "Black book", "Leave the party" |
| Movable parts (hud.d:137) | "goal", "party" |
| Numbers, all ours | marks seen to 60 yards; crest 24 signs, 4 grounds, 8 colours; belt things to 0.35 yards; at most 4 answers |

## 4. Steps

Each ends with tools/check.sh and one review. Windows are tested as in apps/studio/test/engine/apps/studio/test/talking.d: two clients, a real click, and what stands on the screen.

1. **Divide the files, change nothing.** The table in section 1, up to and including fight.d. Try first whether handlers can sit in another file: the dispatcher finds them by name on one struct (protocol/dispatch.d), so state.d may need short forwarding methods. *Done when* all tests pass unchanged and state, online, play and models are each under 450.
2. **What survives a journey.** client/standing.d, and the ending's words from rows. *Test:* EnterArea twice, the goal is still there; a match still says VICTORY. *Done when* no word for an ending is left in the code.
3. **Answers in the bubble and marks.** *Test:* click the second answer, the server receives that number once although it is clicked twice; an answer cannot be clicked before the words are complete; a mark changes when the server says so. *Done when* Akari can be answered with 0 and with 100 ms delay. Needs B's talk options.
4. **Map at the gate and loading card.** *Test:* a closed place cannot be chosen; walking away closes the map; keys during loading do nothing. *Done when* one can walk to the old road and back twenty times. Needs A's places.
5. **Party: menu, question, frames, F keys.** *Test:* three clients; one goes to another place and their frame says where; F2 chooses the second of the party and never a stranger. *Done when* a lost connection shows "away" and coming back repairs it. Needs A.
6. **Goal line, choice, end of a mission.** *Test:* counts are the server's even if the client saw more deaths; the votes of both are shown; the time runs out. *Done when* the cart mission can be played alone and with two. Needs B.
7. **The lantern at the belt and the wardrobe.** *Test:* two players of one class, only one wears it; a hidden player shows none; Escape puts the old look back; an unknown number draws nothing. *Done when* the user has seen it on all ten specs' bodies, standing and running. Needs C.
   **Here the first mission is finished.**
8. **Duels and watching.** *Test:* a third client sees both bars and cannot cast; the ring's seconds are the server's; whoever watches gets no VICTORY. Needs A.
9. **The clan window and the crest.** *Test:* the same four numbers give the same triangles in both clients; the smallest crest is still legible at 24 pixels; typing "2" casts nothing. Needs C.
10. **The black book.** *Test:* a closed line's words never leave the client's rows for the screen; beaten is struck through. Needs B and the boss system.

The scroll exam needs no window of its own: party frames, goal line and banners carry it. How a carried scroll is shown is looked at when B's rules are agreed.

## 5. Dangers

- **Too many strips.** A question, a goal, a choice and a banner at once would cover a fight. Rule: one question at a time, none during a fight except the choice halfway.
- **Questions as a weapon.** Somebody invites you forty times. The server must limit and remember a No. There is no way to ignore people yet.
- **Names that players make up** (clans) before there is any way to report them. See question 3.
- **Hidden words are in the client's files.** Whoever opens the rows can read the black book and that a client lied. Harmless for looks; if B wants a real secret, the server must send the words.
- **The first division of files** touches what every other plan changes. It must be merged before anybody else begins in client or protocol.
- **Looks in a fight.** Every further part of the body makes it harder to see which spec somebody plays. That is why only the belt comes first.
- **Drawing in ink costs triangles.** All triangles are sent anew for every picture (render/renderer.d, drawOver). The map and a crest for each of 40 names must be measured; if it costs too much, crests are shown only within 15 yards.
- **MatchView takes the first mode** for everything. Missions and duels would get the arena's rules on the client if A does not send the mode.

## 6. Questions for the user

1. **Is the lantern also seen in arena matches?** My suggestion: yes, since showing it off is the point, but hidden with whoever is hidden. *No* would mean looks only in the village and on missions.
2. **May the lantern, the map, the crests and the faces in the black book be drawn from simple shapes in code, like the village?** My suggestion: yes for all. Then you look at the first face before the others are made.
3. **May players type a clan's name before there is a way to report bad names?** My suggestion: only among friends for now; before strangers play, reporting must exist.
4. **Say yes or no to each window in section 2** (2.1 to 2.9). The two that differ most from WoW: the wardrobe uses your real body in the world, and only one goal is shown and never a list.

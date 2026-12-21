# Audit 28: interface work, in order

What it answers: which interface work comes next, what each piece needs, and what goes wrong if it is done carelessly.
**Used today:** nothing here is built. The mouse can only pick bodies in the world, keys and bars are fixed, talents are fixed for each class, and there are no settings. Written 21 December 2026.
Every item needs the user's approval before code. When each is due is in the [roadmap](../ROADMAP.md#batch-4-the-interface-you-can-click); how WoW does it is in [audit 6](audit-6-social.md) §14, 16, 17 and [audit 10](audit-10-interface.md) §5, 6, 12.

## 1. Clickable target, focus and ally frames

**Built 22 December 2026,** except frames for allies and faster news about the focus. Ours beside WoW: the clickable part of a frame is its portrait and bars, not WoW's rectangle with insets.

**Before that.** Every mouse press went straight to the world (`client/play.d`, `handle`). A left click on a frame or a button therefore hits whatever lies behind it, and on empty ground it clears the target and stops the attack.

**Needs**

- One path for the mouse: interface first, then nameplates, then bodies. The frontmost one owns the press until the release.
- Rows that say which widgets take clicks. `ui.contains` already tests a rectangle.
- Focus as a second remembered unit in the client. WoW keeps it only there too (`GameUI.cpp:4003`, `SetFocusTarget`). **No new message to cast at it:** `CastSpell.target` is already independent of the selected target.
- A team list for ally frames. Allies are always visible, so the client knows them.
- Faster news in the server. Only one's own unit and the selected target get health and power at once; others wait up to a quarter of a second ([audit 8, 4.6](audit-8-connection.md#46-who-is-told-what)). A healer and somebody who interrupts a focus need better.

**What would go wrong**

- Frames move between press and release, and the click selects another player. Keep the unit from the press; if it is gone, the click does nothing.
- A frame goes on showing the health, cast or place of an enemy who has vanished.
- After a respawn or a change of class the frame points at the wrong unit.
- A cast at the focus changes the main target.

## 2. Clickable nameplates

**Needs** item 1, and the drawn rectangle of each plate. In WoW a plate under the pointer beats every body behind it, but only when no other frame has the mouse, and then acts exactly like a click on the body (`WorldFrame.cpp`, `OnLayerUpdate` and `PerformDefaultAction`). It glows while pointed at.

**What would go wrong**

- Plates overlap in 6v6 and the click takes the one behind. Use the order in which they are drawn, the target's on top.
- Plates catch the drag that turns the camera. Decide at the release, by the click rule that exists.
- A plate moves away under the pointer: the same rule as in item 1.

## 3. Rebinding keys

**Today** the keys stand in code (`client/input/actions.d`): 1 to =, F, Tab, T, Escape, V. Shift and Ctrl are handled one by one.

**Needs**

- A table from physical key, with modifiers and mouse buttons, to a **command** such as "slot 3". A key belongs to the slot, not to the ability in it, as in WoW (`UIBindings_Scripts.cpp:274`). Moving abilities on the bar is separate (`SpellBookFrame_Scripts.cpp:604`, `ActionBarFrame.cpp:1070`).
- Two keys for a command, a message that says which command lost its key, a reset, and a local file with a version.
- The key's name on the button, from the player's own keyboard layout. `platform` gives only the physical key.

**What would go wrong**

- The key pressed while binding also casts.
- A key held during a change stays down for ever.
- Shift with 1 does nothing because only 1 is bound. WoW falls back to the shorter combination.
- Moving an ability casts it or resets its cooldown.

## 4. Talents screen

**Decided:** three rows for each spec, one of two in each, changed only while dead or at the spawn, and seen by the opponent before the round ([DESIGN](../DESIGN.md#decided)). **Today** every unit of a class has the same talents, and the class comes from the ticket.

**Needs**

- A message with the choice, checked by the server, and the accepted choice for everybody in the match.
- A unit in `game` that has its own talents instead of its class's.
- Tooltips worked out from the accepted build.

**What would go wrong**

- The screen shows what the player asked for, not what the server accepted.
- A tooltip on somebody else's aura uses one's own build. Where the amount is not known, show none ([tooltips](tooltips.md)).
- A swap leaves old auras, stored uses or cooldowns behind.
- Showing the opponent's build also reveals cooldowns.

## 5. Settings

**Needs** typed settings with a default, range and version in a local file, and the widgets for them: check box, slider, scrolling. First: interface scale, sound volumes, mouse speed, camera distance, which plates show, colours for friend and enemy. Audit 10 §22 and §23 have the shape and the minimum for accessibility.

**What would go wrong**

- A broken or old file stops the client, or loses every key.
- A scale puts the settings screen itself off the picture. Offer a reset that needs no mouse.
- Movable frames before the standard layout is good. Leave them out at first.

## A hangout that survives an empty server

**6. Later, after the fight has passed its playtest:** one training yard with duels, party and chat.

**Today.** The server puts waiting players into a match by itself and back on the waiting list 10 s after it ends (`server/matches.d`). There is no place to be without a match. Studio has an offline practice partner that casts Beam and sometimes fakes it (`data/classes/practice.txt`).

**Needs, in this order**

1. **A place.** An area that people enter, stay in and leave without a match. Being online, being in a place, being in a party and waiting in a queue are four separate things.
2. **Practice alone.** The practice partner, on the server. If the yard is empty, it must still be worth a visit.
3. **Duels.** Challenge, accept, count down, fight, reset. WoW's messages are in `DuelInfo.cpp`. There an ignored challenger is refused by the *client* (`:107`); ours must do it in the server.
4. **Party.** Invite, accept, leave. It lasts longer than a match team ([audit 6 §4](audit-6-social.md)).
5. **Chat.** Nearby, party, whisper. Needs text input, which `ui` and `platform` do not have, and ignore, mute and reports before any stranger can type ([SERVER §3](../../SERVER.md#3-security)).

**What would go wrong**

- A spectator is hit, heals, blocks a shot, or catches an Infest that passes on at a death. A duel needs its own rule for who may affect whom, also for later ticks.
- Impale throws somebody over the edge of the duel. Decide first whether leaving the ring loses.
- A match is found during a duel. The duel must end without a winner, and only when the move is certain.
- The party is split because the yard is full or one member lost the connection.
- Typing in chat casts spells: keys must go to the text field first.

**For comparison.** Guild Wars 2 separates its [PvP lobby](https://wiki.guildwars2.com/wiki/Heart_of_the_Mists) from the [queue panel](https://wiki.guildwars2.com/wiki/PvP_panel), and Final Fantasy XIV has a [ring for duels](https://na.finalfantasyxiv.com/lodestone/topics/detail/3e346198c51cd42590ae680297f30908c0bd0c4d) with spectators.

**Not planned:** bags. With equal gear and no loot there is nothing to manage.

## Not checked

Nobody has tried these with players. In the client the functions named here were read, not every caller. Which duel rules, map, capacity and layouts we use is for the user.

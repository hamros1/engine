# Combat UI and a place between matches

21 December 2026 · Audit 28 · Design research. The [roadmap](../ROADMAP.md#combat-ui-and-the-social-zone) records the recommended order. New features and prototypes still require the user’s approval.

**The experience to aim for.** A player can join alone, arrange the bar, practice against an interruptible opponent, inspect a stranger’s build, accept a duel, form a party and stay indefinitely without entering matchmaking. Each step should also work with the keyboard. A friend coming online should be able to join that same place.

## What we have

The [step list](../ROADMAP.md#4-the-steps) originally put most interface work in step 5, after the healer and the first 6v6. That would leave us judging a healer before players can comfortably select allies. Bring targeting and team frames forward. Keep storage in step 6, accounts in 7 and public matchmaking in 8.

| Feature | Evidence today | Next design decision or test |
|---|---|---|
| Target and plates | [Body clicks and Tab](../../client/source/engine/client/targeting.d#L53) work. [Plates](../../client/source/engine/client/hud.d#L209) draw. | Make the plate and portrait select the same unit. Test overlapping enemies and disappearing targets. |
| Focus and assist | [Researched](audit-6-social.md#L163). No independent playable focus yet. | A second pinned unit with cast, health and relevant effects. Test interrupting focus while keeping the main target. |
| Group members | [Party and team lifetimes](../../SERVER.md#2-design) are designed separately. | One readable team roster with party markers, health, control, cast, death and range. Click to target before trying direct click-to-cast. |
| Spellbook and bars | Slot keys, real spell and aura tooltips and casting work. [Bars and keys](audit-6-social.md#L213) were researched. | A compact ability library with current talent effects, drag, swap, remove, reset and keyboard assignment. |
| Talents and inspection | [Three pairs per spec and public choices](../DESIGN.md#L28) are decided. Builds are fixed today. | Compare changes before committing. Reuse the public opponent preview for inspection. No private cooldowns, inventory or input data. |
| Settings and keybindings | [The interface audit](audit-10-interface.md#6-keyboard-focus-and-key-bindings) covers interaction. Step 5 calls for rebinding. | Rebind every game action, identify conflicts, restore defaults. Start with scale, legibility, sound, camera and plate visibility. Add movable frames when the default layout works. |
| Chat, friends and invitations | [Chat](audit-6-social.md#L17), [presence and ignore](audit-6-social.md#L36), [groups](audit-6-social.md#L45) and [moderation](../../SERVER.md#3-security) have prior research. | Nearby, party and whisper first. Friends show availability and support join or invite with permission. Ignore must cover chat, invites and duel requests. |
| Bags | [Inventory mechanics were studied](audit-5-items.md#L56). [Equal gear and no loot](../DESIGN.md#L37) leave no current item-management problem. | Offer a cosmetic collection with previews when there are looks to collect. Revisit bags if acquiring, consuming or organizing items becomes gameplay. |
| Social zone and challenge duels | [The server](../../server/source/engine/server/matches.d#L64) starts matches automatically and returns connected players to the waiting list. A practice match does not provide free residence. | Separate being online, being in an area, being in a party and being queued. A shared place and a challenge lifecycle still need product decisions. |

Before implementation, review the [input and UI architecture](../../ARCHITECTURE.md), the [service boundaries](../../SERVER.md#2-design) and [the social audit](audit-6-social.md). Decide who can inspect whom, how to handle a full instance, how the duel boundary works with forced movement and what state a duel restores. Screen layouts, map, player capacity, settings and new controls are open.

## Recommended sequence

1. **During Living Weapon testing** build one input path for frames, buttons, plates and the world. The frontmost eligible element owns the press. Remember its stable identity until release. If it disappears, cancel. An overlapping plate or player behind it never inherits the click. Add independent focus, conflict-aware keybindings and the spellbook. No cast may use a hidden unit or bypass server checks.
2. **Alongside selectable talents** build one loadout screen. Show the effective ability beside each choice. Let the server validate and return the committed build. Recompute descriptions from the accepted state. The [existing tooltip assumptions](tooltips.md) about fixed caster builds need revisiting for auras from other players, especially after swaps or when the caster is absent. If the original amount is unknown, avoid promising an exact tick value.
3. **After the Living Weapon playtest** use the real area simulation. Allow entry, idling and departure independently of a match. Give one person useful practice and two people an opt-in duel. Add a third player as a spectator and test a busy ring. Keep accounts, cross-session persistence and public access separate from this local test.
4. **Before the healer test** make friendly targeting work from group frames. Use one team roster in 6v6 and distinguish invited party members from teammates assigned for that match. Test respawn, reconnect and spec changes. The roster must work even when nobody has formed a persistent party.
5. **Before opening to strangers** finish identity, reconnect, groups, friends, privacy, moderation, chat limits and reports. Test a group entering a match and returning together. Keep the local-only restriction and the public play requirements in the roadmap.

## Client and server boundaries

- Bind a physical key to a command such as an action slot. Store the assigned ability per spec. Moving an ability should leave the slot’s key intact. Provide a bar lock and cancel uncommitted changes if combat starts. A rearrangement must never cast the spell or reset a cooldown.
- The target, focus, party row, nameplate and inspection panel reference the same stable participant where applicable. A respawn or class change can replace the combat body. Refresh the binding only from authoritative identity and visibility. Do not retain a hidden enemy’s live cast or position.
- Store preferences locally with versioning and defaults. Keep actionable build choices, eligibility, public inspect data, group membership and match transitions under server authority. Prevent chat, binding capture and drag operations from leaking keys into combat.
- Keep the party independent of the temporary match team. Matchmaking should reserve the whole party and return it to the same instance when feasible. Explicitly handle a full destination or a disconnected member. Never silently split the party.

## A hangout that survives an empty server

I would test a compact training courtyard overlooking the city. Place arrivals and social interactions along a safe overlook. Put a sparring floor in view below, with target practice and a route around pillars to one side. Make it possible to see a clever move, inspect the player, challenge them and then group up. Avoid forcing everyone to walk to a queue NPC. Keep direct access to practice and queueing from the UI.

**Borrow the separation of place and queue.** [Guild Wars 2’s Heart of the Mists](https://wiki.guildwars2.com/wiki/Heart_of_the_Mists) offers practice targets and training opponents. Its [PvP panel](https://wiki.guildwars2.com/wiki/PvP_panel) separates lobby travel from entering a queue. [Final Fantasy XIV’s Dueling Circle](https://na.finalfantasyxiv.com/lodestone/topics/detail/3e346198c51cd42590ae680297f30908c0bd0c4d) gives spectators and challengers a recognizable place. Test a boundary that survives knockback before adopting any ring-out rule.

**Solo test.** A stationary dummy can teach spacing and damage. It cannot teach when to hold an interrupt. Add a practice opponent using the ordinary cast and movement rules that can finish a wind-up or cancel it. A player should be able to practice a read, see what happened, and retry without a human partner. This is a proposed training scenario.

**Duel test.** Challenge, accept, prepare, fight, finish and reset. No challenge on mere targeting. Spectators can watch but cannot heal, hit, block, trigger procs or receive spread effects. Filter participants when resolving targets, projectiles, area damage and subsequent ticks. Handle the specific case of Infest spreading on death. Clear duel-owned state and restore the agreed practice state exactly once. No ranked rewards. Start with one isolated bout to prove the rules, then test simultaneous duels before scaling the space.

**Queue test.** A player can practice indefinitely without a queue. If already queued, a ready check should leave a duel intact until match travel is confirmed. On confirmed transfer, end the practice bout without awarding a win, release both players and preserve the party. Verify cancellation, accept timeout, disconnect and repeated messages.

## What to learn from the WoW client

Source references are relative to the developer’s WoW 3.3.5a `Source/Ui` directory. These are client behaviours. Our server must independently check each request.

| Source | Useful distinction |
|---|---|
| `GameUI.cpp:4003`, `SetFocusTarget` | Track a separate focus identity and notify the interface when it changes. |
| `GameUI_Scripts.cpp:5610` | Check inspection eligibility and address the request to a specific unit. Discard a delayed reply if the player is now inspecting someone else. |
| `SpellBookFrame_Scripts.cpp:604`, `PickupSpell` and `ActionBarFrame.cpp:1070`, `PutActionInSlot` | Knowing a spell and placing it on the bar are separate operations. |
| `UIBindings_Scripts.cpp:274` | Bind a key to a command independently of the spell occupying a slot. |
| `DuelInfo.cpp:107` | Ignored challengers are considered during duel handling. Our server should enforce that choice before delivering an invitation. |

## Reasons to stop or revise

Reject the first version if a click selects a different player after reordering, a typed message fires an ability, moving a spell changes its cooldown, or an inspector leaks a hidden opponent. Rework the hub if a solo player needs another person to practice, a spectator can influence a duel, a party breaks on match return, or logging in forces anyone into a queue. Cut travel chores, bag sorting and extra menus before cutting access to practice.

# Audit 21: buttons that light up

How later WoW lights up a button when an ability gets a bonus, and what ours does. Built: `client/buttons.d` draws it and `Models.glows` in `client/models.d` decides it.
It shows for Impale and Beam at three stacks. [LOOK](../../LOOK.md#effects) describes the picture.

Read in the user's own Midnight client (12.1.5.70961): `Ui/SpellActivationOverlay.cpp` in the decompilation, the table
`SpellActivationOverlay`, and the interface files `Blizzard_ActionBar/Shared/ActionButtonSpellAlerts` (Lua and XML),
`Shared/ActionButton.lua` and `Blizzard_FrameXML/SpellActivationOverlay` (Lua and XML).

## 3.3.5a has none

`ActionButton.lua` in 3.3.5a flashes red every 0.4 s for auto attack, and nothing else. The client's source holds no
overlay or glow event. The events came with patch 4.0.1 in October 2010, according to the Warcraft Wiki.

## When a button lights up

The server sends nothing for it. The client looks at the player's own auras and a table of 923 rows. A row names an aura,
which spells light up, and optionally a picture on the screen and a sound.

| Type | Rows | The button glows while |
|---|---:|---|
| 0 | 748 | the aura is on you |
| 2 | 21 | the aura has at least a given number of stacks |
| 1 | 64 | a spell can be used now, like Execute on a wounded target |
| -1 | 90 | Not found out |

- Hot Streak 48108 lights Pyroblast and Flamestrike. Brain Freeze 190446 lights Flurry.
- Type 2 is our case. Maelstrom Weapon 344179 lights Tempest and Primordial Storm at 10 stacks, Collateral Damage 334783
  lights Cleave and Whirlwind at 3. Below that number nothing shows on the button.
- For types 0 and 2 the code asks only about the aura. The button glows on cooldown and without a target too.
- Several auras can light one button. It goes dark when the last one ends.

## What it looks like

| Part | WoW |
|---|---|
| Start | 0.7 s, 30 pictures: a pale ring closes in on the button, sparks, then the golden edge |
| While it lasts | 1 s, 30 pictures, repeated: a golden edge with bright spots that run around it |
| End | Gone at once, no fade |
| Size | 1.4 times the button. The start is drawn larger |
| Sound | None of its own for the button. 17 rows name one |

The icon stays readable in the middle. All buttons have the same colour and the same glow.

## The pictures beside the character

134 of the 923 rows also show a picture around the middle of the screen, with a sound. It fades in over 0.2 s, pulses by
8% once a second and fades out over 0.1 s. The player can turn it off or make it fainter. Most procs use the button alone.

## Ours

- No table of its own. A button glows while the player has an aura at its maximum whose `atMaxStacks` effect names one of the spell's tags in `affects`.
- As WoW, it glows on cooldown and without a target, starts in 0.7 s, repeats each second and ends at once. A refresh keeps its phase.
- Nothing at one or two stacks: the lights on the hands show those. The opponent reads the hands, and only the owner sees the button.
- Our own drawing, a gold edge with two lights that run around it.
- No picture in the middle of the screen, where the opponent has to be seen. A Shard that comes back does not glow, because that would be most of the fight.

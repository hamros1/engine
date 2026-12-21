# Ability tooltips: what WoW does, and our texts

How WoW 3.3.5a builds a tooltip, and what ours does differently. Built: `client/tooltips.d` (texts and values) and `client/tooltipbox.d` (layout), with rows in `data/classes/spell_texts.txt`,
`data/ui/tooltip_texts.txt` and `data/ui/dispel_types.txt`. Descriptions and names were approved by the user on 20 December 2026. The rules for amounts are in [GAMEPLAY §6](../../GAMEPLAY.md#button-and-aura-descriptions).

## 1. What WoW 3.3.5a does

Read in the client, `UIUtil/Tooltip.cpp` (`CGTooltip::SetSpell`, `SetBuff`, `CalculateSize`) and `Ui/QuestTextParser.cpp` (`SpellParserParseText`), in the interface's own
`gametooltip.lua`, `gametooltiptemplate.xml` and `globalstrings.lua`, and in the texts of Spell.dbc.

| Line | Left | Right | Colour |
|---|---|---|---|
| 1 | Name | Rank, only if asked for | White, rank grey |
| 2 | Cost: "35 Energy" | Range: "Melee Range" or "30 yd range" | White |
| 3 | "1.5 sec cast", "Instant", or "Instant cast" for a spell that costs mana | "6 sec cooldown" | White |
| 4 | "Cooldown remaining: 5 sec", only while it recharges | | White |
| 5 | Description, wrapped | | Yellow, `FFD200` |

- A missing cost moves the range to the left. An empty line is left out.
- The box is as wide as its widest fixed line, at least as wide as the description up to 230.4 units. Text starts 10 units in, lines are 2 apart, and the two columns at least 40.
- **Place:** beside the button, or in the bottom right corner with "Enhanced Tooltips".
- **Buffs and debuffs** show the name in yellow, the kind of dispel on the right, and the *aura description* in white. That is a second text: Rake 48574 has "Bleeding for … damage every … seconds."
  SetBuff only adds a description if the aura text is present. The parser itself can fall back to the ordinary description.
- `UIUtil/Tooltip.cpp:SetTooltipUnitAura` adds a yellow line for a timed aura. `CGTooltip::GetDurationString` truncates seconds below a minute and rounds minutes up.
  `AuraButton_OnUpdate` in BuffFrame.lua refreshes the tooltip under the pointer. The XML anchors use 10 and 40, the C++ sizing constants 10.24 and 38.4.
- `SetBuff` uses Spell.dbc and SpellDispelType.dbc, showing the name only when immunity is possible.
  Ice Barrier, Icy Veins, Ice Block and Fingers of Frost are Magic. Stealth has no visible label, and Fireball 42833 has no dispel type.
- **Numbers.** The text holds variables and whole formulas. Rake's second number is `${$m2*3+$AP*0.18}`: the share of attack power is typed into the text, apart from the rule that deals the damage.
- Melee texts name the bonus and not the total: Sinister Strike 48638 and Slam 47475 say weapon damage *plus* a number.

## 2. What we do differently

- The text names an effect and what to show, never a formula or a number. The value comes from the function that the rule itself uses.
- Damage is shown before anything on the target's side, as in WoW: armour, resistance, critical hits and absorbs are not in it.
- A text that names an effect or a value that its spell does not have fails when the content is loaded.
- The box sits at the bottom right, or just above the bar if it would cover it.
- The button rounds a fraction of a second up. The tooltip cuts it off, as WoW does.

## 3. The rows

- A spell has `text`, `readyText`, `auraText` and `readyAuraText`. The "ready" ones are used under the same condition as the [button glow](audit-21-button-glow.md).
- An aura text works for either player's effects. Rogue and Mage have fixed lines only.
- Values of an effect, by its position: `damage`, `bonus`, `amount`, `total`, `period`, `radius`, `percent`, `travelDistance`. Values of the spell: `duration`, `maxStacks`, `stackDuration`, `castReduction`,
  `maxUses`, `recharge`, `restoreChance`, `spreadRadius`.
- `dispel_types` gives a label and a border for harmful effects, and `spell_looks.dispel` names the type. Infest, Burst and Pin show Magic by agreement. This is display only.
- The remaining time follows the actual aura, including refreshes and diminishing returns. For a button it includes a school lock or the next stored use, and leaves out the global cooldown.

## 4. Amounts of somebody else's effect

The caster can be hidden or dead, so never use the viewer's stats, the unscaled minimum of the effect or damage after the target's defences.

- Without a live aura the text shows the base amount, 638 for a tick of Rend and 1,165 for one of Infest. That needs exactly one build for the class and level. Loading refuses a roll, combo scaling
  or a stack amount that could change it.
- **A live aura shows its recorded tick amount** from the reliable aura message, because Overgrowth can change it at launch.
- A spell with a minimum range shows both ends, from the same `inRange` as the button and the server.

## 5. What to check by hand

- Two windows: change focus without moving the pointer, and leave and re-enter without changing focus. Leaving or losing focus hides the box; it returns only if the pointer is inside.
- At 960×1080 (above the bar) and 1920×1080 (bottom right), in both sets: Stealth with the Rogue, Slash and Shard with the living weapon in `free`.
- Automatic tests: [tooltips.d](../../apps/studio/test/engine/apps/studio/test/tooltips.d) and [rhythm.d](../../apps/studio/test/engine/apps/studio/test/rhythm.d).

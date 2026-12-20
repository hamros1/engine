# Ability tooltips: what WoW does, and our texts

20 December 2026. Agreed by the user: ability tooltips are built after the rhythm (procs, stored Shards, Infest after a death) and before the test of whether the living weapon is fun.
WoW's layout, colours and wording for the fixed lines; the box in the bottom right corner; numbers from our rules; a short text of its own for each effect that stays.
The revised descriptions and names were approved on 20 December 2026.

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
  Ice Barrier 43039, Icy Veins 12472, Ice Block 45438 and Fingers of Frost 44544 are Magic. Stealth 1784 has no visible label.
  Fireball 42833 has no dispel type. Keep its existing blue border independently.
- **Numbers.** The text holds variables and whole formulas. Rake's second number is `${$m2*3+$AP*0.18}`: the share of attack power is typed into the text, apart from the rule that deals the damage.
- Melee texts name the bonus and not the total: Sinister Strike 48638 and Slam 47475 say weapon damage *plus* a number.

## 2. What we do differently

- The text names an effect and what to show, never a formula or a number. The value comes from the function that the rule itself uses.
- Damage is shown before anything on the target's side: armour, resistance, critical hits and absorbs are not in it. WoW does the same.
- A text that names an effect or a value that its spell does not have fails when the content is loaded.

## 3. Shared rows

The complete wording lives in [spell_texts](../../data/classes/spell_texts.txt), with separate
`text`, `readyText`, `auraText` and `readyAuraText` for the spell. At maximum stacks the same condition
as the button glow selects the active wording. Aura descriptions work for either player's effects.
Rogue and Mage have fixed lines only. The remaining time follows the actual aura, including refreshes
and diminishing returns. For a button the remaining time includes lockout and excludes global cooldown.

The two sets share `tooltip_texts` and `dispel_types`. The latter supplies a label and a default
harmful border. `spell_looks.dispel` names the type. Explicit border overrides remain possible.
Infest, Burst and Pin show Magic by agreement. This is display information only.

## 4. Checking amounts

See [GAMEPLAY §6](../../GAMEPLAY.md#button-and-aura-descriptions). The current fixed builds give
638 per Rend tick and 1165 per Infest tick. The observed caster may be hidden or dead. Never use
the viewer's stats, the unscaled effect minimum or damage after a target's defences as the amount.

## 5. What to check

- `GameTooltip_SetDefaultAnchor` in `gametooltip.lua` places the default tooltip at bottom right.
  `GameTooltip_Hide` is the handler for leaving the widget. Our window also clears hover on exit
  or focus loss. Regaining focus restores it only if the pointer is inside. Check with two windows,
  changing focus without moving the pointer and crossing without changing focus.
- Our placement rule compares the tooltip and outer button borders in screen pixels. Check Stealth, Slash and Shard
  in both sets at 960×1080 (above the bar) and 1920×1080 (bottom right).
- A button reads the current cost, range and modified cast and cooldown times. The remaining
  line follows the same `freeFrom` as the owner timers, including a school lock or the next
  stored use when empty. The later global cooldown overlay on the button is independent.
  The existing button rounds a fraction up, while the tooltip truncates it as WoW does.
- `class_spells` supplies the class and minimum level. Distinct eligible levels come from
  `class_stats`. Require exactly one build. The rules add its passives and calculate the stats
  from its equipment. Reject a roll, combo scaling, variable stack amount or temporary modifier
  that could change the snapshot. No level, class, spell or target is assumed by the query.
- Shared [fixed wording](../../data/ui/tooltip_texts.txt) and [dispel labels](../../data/ui/dispel_types.txt)
  work in both sets. The numeric references are `damage`, `bonus`, `amount`, `total`, `period`,
  `radius` and `percent` on an effect, and `duration`, `maxStacks`, `stackDuration`, `castReduction`,
  `maxUses`, `recharge`, `restoreChance` and `spreadRadius` on the spell or its linked rows.
- [Studio tests](../../apps/studio/test/engine/apps/studio/test/tooltips.d) exercise the real data, both
  views through the server with and without delay and loss, damaged input rows, resizing and
  the random stream. The [rhythm tests](../../apps/studio/test/engine/apps/studio/test/rhythm.d)
  also inspect a transferred effect and corrections to an incorrectly predicted cast.

A spell with a minimum displays both ends in the range line. The same inRange check drives
the button and admission. An away displacement reads {1.travelDistance} from its effect row.

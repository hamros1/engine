# Ability tooltips: what WoW does, and our texts

20 December 2026. Agreed by the user: ability tooltips are built after the rhythm (procs, stored Shards, Infest after a death) and before the test of whether the living weapon is fun.
WoW's layout, colours and wording for the fixed lines; the box in the bottom right corner; numbers from our rules; a short text of its own for each effect that stays.
**The texts in section 3 and the names in section 4 wait for the user's approval.**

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
  Without one, the parser uses the ordinary description.
- **Numbers.** The text holds variables and whole formulas. Rake's second number is `${$m2*3+$AP*0.18}`: the share of attack power is typed into the text, apart from the rule that deals the damage.
- Melee texts name the bonus and not the total: Sinister Strike 48638 and Slam 47475 say weapon damage *plus* a number.

## 2. What we do differently

- The text names an effect and what to show, never a formula or a number. The value comes from the function that the rule itself uses.
- Damage is shown before anything on the target's side: armour, resistance, critical hits and absorbs are not in it. WoW does the same.
- A text that names an effect or a value that its spell does not have fails when the content is loaded.

## 3. The texts

Our own words. `{1.damage}` is effect 1 of the spell. A range prints as "X to Y", equal ends as one number.

| Ability | On the button | On the effect that stays |
|---|---|---|
| Slash | Cuts the target for your weapon damage plus {1.bonus}. | |
| Rend | Tears the target open for {1.damage} damage and makes it bleed for another {2.total} over {duration}. Ignores armor. | Bleeding for {2.damage} damage every {2.period}. |
| Impale | Draws back the blade, then drives it through the target for your weapon damage plus {1.bonus}. Moving cancels it. | |
| Bind | Tendrils hold the target in place for {duration}. | Cannot move. |
| Lash | Interrupts the target's spell and prevents it from casting spells of that school for {duration}. | |
| Shard | Fires a shard that deals {1.damage} damage. | |
| Infest | Shards grow inside the target and deal {1.total} damage over {duration}. | Taking {1.damage} damage every {1.period}. |
| Beam | Gathers light, then fires a beam that hits at once for {1.damage} damage. Moving cancels it, and taking damage delays it. | |
| Burst | Spikes break out of the ground around you. Enemies within {1.radius} take {1.damage} damage and move {2.percent} slower for {duration}. | Moving {2.percent} slower. |
| Pin | A crystal spike pins the target and stuns it for {duration}. | Stunned. |
| Harden | Hard plates absorb {1.amount} damage for up to {duration}. Can be used while stunned. | Absorbs damage. |

**Added once the rhythm is built.** The plan for the rhythm names the values behind these, so that no number is typed here either.

| Ability | Added sentence |
|---|---|
| Slash | Three Slashes on a bleeding target make your next Impale instant. |
| Impale | Instant after three Slashes on a bleeding target. |
| Shard | Stores up to 3 uses. Three Shards on an infested target make Beam ready again, and it charges twice as fast. |
| Infest | If the target dies, the shards pass to its nearest ally within 10 yards. |

The Rogue and the Mage get the fixed lines and no description, since they are not developed further and WoW's texts are not copied.

## 4. New names

| Name | What |
|---|---|
| Table `spell_texts`: `spell`, `text`, `auraText` | Section 3, shared by both sets. Not in `spell_looks`, because `free` has its own rows there and would need a copy |
| Table `tooltip_texts`: `line`, `text` | The fixed lines of section 1, such as "Instant" and "{seconds} sec cooldown" |
| Values `damage`, `total`, `bonus`, `amount`, `percent`, `period`, `radius`, `duration` | What a text may ask for |
| Screen `tooltip` in `widgets` | The box, its edge and its lines, on the strata `tooltip` that exists already |
| Field `wraps` of `widgets` | A text that breaks between words at its width |

## 5. What is in the way today

- `launch.d`, `amountOf` and `weaponDamage`, rolls the dice inside the calculation. A tooltip needs the lowest and highest amount without touching the random numbers, from the same formula.
- The interface has no wrapped text, and `hud.d` may only shrink.
- Nothing on the action bar or among the auras reacts to the pointer.

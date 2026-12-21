# WildStar telegraphs and movement in our game

> [Research guide](../guide.md) · Historical study. See [current rules](../../STATUS.md) before using any example. Proposals need a separate decision.

20 December 2026 · Research notes only · WildStar client build 16042 · engine main 62c131e

## Finding

Keep the distinction between choosing a fighter, warning a fighter and threatening a place. A player should be able to tell from the warning whether to stop a cast, take cover or leave a location. A line aimed through the selected player also raises a gameplay question. Can it hit a second person? A drawing cannot settle that.

[Carbine’s combat designers](https://www.mmorpg.com/wildstar/interviews/carbine-speaks-on-combat-and-targeting-2000094691) describe moving from monster area warnings to player skills that reward lining up enemies. They also discuss the height of those attacks. That is a different design objective from selecting an individual with Tab and keeping an eye on an interrupt.

## What I checked locally

I used the open Ghidra project for WildStar64.exe and the client’s ClientData tables. I checked the table build and reread the rows using the local table reader. These are observations from static analysis. I did not run WildStar or observe its original server. Function labels below are addresses in this local build. They are useful for revisiting the evidence, not official names.

| Client address | Observation |
| --- | --- |
| 14055e180 | The table setup reads Spell4Telegraph links, looks up TelegraphDamage and associates resolved rows with a spell. |
| 1405458e0 | One path that attaches visuals checks the row’s phase mask against the current phase before continuing. Multiple rows can represent alternatives or stages. |
| 14054b1b0 | The update path checks start and end ordering, calls the display filter, handles ramp timing and calls the shape builder. |
| 14054abc0, 1403e9720, 1403e9870 | Display checks use the source category and finer settings. The enemy-player path includes a separate setting for detrimental effects that can damage the viewer. This does not establish a geometric test that the viewer is standing inside the shape. |
| 14054d170 | Nine shape branches read different parameters. Shape 7 uses three dimensions. |
| 14034dc80 | Graphics setup references the telegraph colour shader and a grey ramp texture. |

### A count of abilities, not of warnings

I took the distinct base spells represented in SpellLevel, then one Spell4 tier-one variant per base. I counted distinct, resolved TelegraphDamage links per spell. The sample is 192 families. It does not measure frequency of use.

| Query | Result |
| --- | ---: |
| At least one linked shape | 190 / 192 |
| Multiple distinct linked shapes | 107 / 190 |
| Listed cast time zero among linked spells | 154 / 190 |
| Listed cast time positive among linked spells | 36 / 190 |
| All linked start and end fields zero among those 36 | 32 / 36 |
| At least one nonzero start or end among the 154 with zero cast time | 51 / 154 |

The [earlier audit](../../../docs/audit/audit-19-wildstar.md) counts 156 with zero cast time across all 192. Two of those have no linked shape. The counts agree. A zero cast time alone cannot establish what the defender saw before damage. Charge, phases, follow-up effects and presentation all matter.

Two concrete examples from the local spell catalogue and client tables

* **Fissure, 41843.** Zero listed cast time. The three shape-7 rows cover 0–250, 250–500 and 500–750 ms. The first dimension shrinks from 10 to 6 to 2 while the other two stay at 15 and 14. It would be a mistake to call this a 750 ms warning before the first hit.
* **Collider, 70953.** Two shape-2 rows both cover 0–500 ms, at opposite 45-degree rotations. The same row count could describe overlapping pieces of one effect or different moments. These records alone do not tell us how many hits the server awarded.

## Where the proposal conflicts with our rules

* [Cast checks](../../../game/source/engine/game/cast_.d#L33) check the chosen target again at completion. Moving out of reach, breaking sight and crossing the facing boundary are meaningful. Crossing an imaginary line while still satisfying those checks does nothing.
* [Effect selection and flight](../../../game/source/engine/game/launch.d#L129) distinguish the selected person from an area. Once Shard has launched, moving sideways cannot change its recipient. Burst checks distance and clear sight. Its radius alone does not establish that somebody behind cover will be hit.
* [Movement and sight](../../../game/source/engine/game/space.d#L24) use three-dimensional distance, horizontal facing and a head-height sight line. A circle painted on two floors can mislead players. Standing on a roof and standing beneath it are different situations.
* [Airborne movement](../../../game/source/engine/game/space.d#L76) counts as moving. Longer jumps benefit a player throwing instant attacks while delaying the next stationary cast. [Current movement](../../../game/source/engine/game/movement.d#L137) gives very little steering once launched.

## Why a one-second lock is a hypothesis

Take the proposed final second of Open Core. Assume the server sends the lock immediately, the player starts still, and there is 100 ms delay each way. Ignore jitter, loss, input sampling, collision and rendering. At [7 yards per second](../../../data/baseline/movement.txt), a player responding solely to that cue could travel at most 5.6 yards sideways before the server decides. Under [Burst’s 50% slow](../../../data/classes/spell_effects.txt) the corresponding upper bound is 2.8 yards. Reaction eats into both. A player already moving can do better. Dash changes the comparison.

What matters is the distance from the player to safety, including any body allowance, divided by available lateral speed. The unapproved line has no settled width, height or hit policy. No conclusion about a fair warning time follows yet.

## What would change my recommendation

1. **Movement.** Compare an ordinary jump with a version that allows a modest arc correction and one deliberate push away from a wall. Keep flat-ground speed and attacks identical. Run the same pillar chase from each side. Check casts lost to landing, time in melee reach and whether a ranged player can repeat a route without ever risking contact. If the route is mandatory or the skill is mostly repeated jumping, drop it.
2. **Warnings.** Only if Open Core is being considered, compare the targeted version against a version that fixes its direction. Hold the intended victim count constant first. Resolve what happens at cover, on different floors, on interruption and when a non-target crosses. A change to who can be hit needs its own decision.
3. **Judge the defender’s view.** Record the moment the direction becomes reliable on screen, when the defender moves and where the server places them at impact. Switch sides, test under the usual delay and loss, then repeat with overlapping casts in 6v6. Ask players to explain why they were hit. If the line repeatedly promises safety that the hit rules deny, remove it.

# Audit 19: WildStar's telegraphs and abilities

19 December 2026. The user asked whether telegraphs, shapes on the ground that show where an attack hits, suit our game.
**These are ideas and not decisions. Nothing here may be built before the user has put it into [DESIGN.md](../DESIGN.md).** WoW 3.3.5a stays the base for rules and numbers.

**Sources.** The game tables and English texts of client build 16042 on the developer's machine, read with a script of our own. The same client in Ghidra, for the function that builds the shapes.
NexusForever, a server emulator, for when a hit is decided. All were read, and nothing was copied. The 192 class abilities are those in the table `SpellLevel`, at their first tier. Lengths are WildStar's metres.

## 1. Answer

**Yes for a few heavy attacks and for areas. No as the way of aiming.** Tab targeting stays as decided.

- In WildStar the shape *is* the aiming: 190 of the 192 class abilities have one. Taking that over would be another game, and would undo a decision.
- As a *warning* it fits us well. It gives a strong attack an answer that the opponent can see, which is the first proposal in DESIGN.md, and it is dramatic.
- [LOOK.md](../../LOOK.md) already says that area attacks get a thin outline on the ground at their true size. This is the next step from there.

## 2. What WildStar does

| Question | Found |
|---|---|
| How much warning do players get? | Little. 156 of the 192 abilities have no cast time, and only 30 have 1 s or more. Their shapes help the attacker to aim. A few of the 156 warn in other ways, by charging or with a delay |
| And elsewhere in the game? | More. The 4,340 other abilities with a shape and a cast time have a median of 2 s. The tables do not say who uses them, but most must be creatures |
| Which shapes? | Nine codes. Class abilities use circles, rectangles, cones of two kinds, squares and two rings |
| Does the shape follow? | In the emulator a creature's shape stays where the cast began, and a player's is placed where they stand when it goes off |
| Who decides the hit? | The emulator tests it on the server, once, when the cast ends |
| Does body size count? | Yes. The emulator adds part of the target's radius. The client appears to draw cones wider by the viewer's own size, so that paint and hit agree |
| Colours | Own, allies' and enemies', harmful and helpful, each with a setting, and ramps for three kinds of colour blindness |

One ability often has several shape rows: 107 of the 192. What is drawn and what hits can then drift apart when somebody edits one of them.

**Clutter is the known weakness.** A search summary of PC Gamer's article of 2016 says that in fights of ten against ten the shapes covered each other until nobody could read them.
The article itself could only be read in part, so this is not confirmed. WildStar has separate display settings for nineteen groups of shapes, which points the same way.

## 3. How it could work for us

1. **Only two uses:** an attack with at least 1 s of warning, and an area that stays on the ground. Everything else keeps its target, cast bar and animation.
2. **One source.** The outline is drawn from the row that decides who is hit (`targets.shape` and its size). No second table, so they cannot disagree.
3. **The server decides at the moment of impact,** as now. With 100 ms delay each way the opponent sees the shape late and is seen late, so less than 1 s would be unfair.
4. **A field says whether the shape stays or follows.** Only one that stays can be dodged.
5. **Enemies' shapes are clear, friends' are faint,** and the difference is not only in colour. An instant attack flashes its outline when it hits.
6. **Begin with one warning shape per spec.** In 3v3 that is at most six at once. Add more only if it stays readable.

**Candidates**

| Ability | Shape | Why |
|---|---|---|
| Open Core | A line that locks its direction for the last second. Whoever leaves it is not hit | The best first test: 5 s cast, the largest hit, and today the answers are to interrupt or to hide |
| Burst | Circle of 10 yards, only as a flash | Instant, so there is nothing to dodge |
| Beam, Impale | None | They follow the target. A clear wind-up on the body is enough |
| The other classes' areas | Circles that stay | Places on the ground are the psychic's whole idea |

**Cost.** The rules know the caster, the target and a circle around the caster. New are a line, perhaps a cone, a place on the ground, and a shape that stays. The client must draw outlines that follow
the terrain. That belongs after the first simple effects (step 2 in the [order](living-weapon-numbers.md#9-what-is-missing)), and not in step 4d1.

## 4. Ideas from the abilities

| For | Ability | Idea |
|---|---|---|
| Living weapon | Unstoppable Force (Warrior), Calm (Medic), Void Slip (Spellslinger) | Each ends every loss of control, with 30, 30 and 50 s cooldown. The first also makes immune for 3.2 s. Supports **Break free** |
| Living weapon | Analyze Weakness (Stalker) | Marks a target for more damage. If it dies, the ability is ready again: a chain of kills in team fights |
| Machine body | Magnum (Spellslinger) | One heavy shot throws out a casing. Catching it shortens the cooldown, so the player has to move for it |
| Machine body | Charged Shot (Spellslinger) | Three stages of charge with growing damage, as the empowered spells of modern WoW |
| Machine body | Fissure (Medic) | Three hits in 0.75 s in a line that gets narrower: full damage only in the middle |
| Psychic | Spatial Shift (Spellslinger) | Changes places with the enemy. 35 s cooldown |
| Psychic | Tether Mine (Stalker), Tether Bolt (Warrior) | The target may not go further than some metres from a point, for 7 to 7.5 s. Softer than a root |
| Psychic | Concentrated Blade (Esper) | A blade hangs in the air and later flies at the nearest enemy |
| Curse user | **Sigil of Recovery** (Spellslinger) | A mark on an enemy heals allies who attack it. The same answer for the healer as in [audit 18](audit-18-modern-spells.md) |
| Curse user | Affinity (Spellslinger) | Links two allies: a heal on one also heals the other |
| Curse user | Epiphany (Esper) | A seed in an ally that heals everyone near after a delay |

**Not recommended: Interrupt Armor,** charges that must be knocked off before a control works. We have WoW's diminishing returns, and two systems for the same thing are hard to read.

## 5. Recommendation

Agree to the two uses in section 3 and try **Open Core as a line** when the ultimates are built. If players dodge it sometimes and not always, the idea works.
Until then nothing changes in the running step.

## 6. Not checked

- Nobody has tried a shape in our game. The 1 s is an estimate from the delay, and not a measurement.
- When the real server decided a hit is known only from the emulator. The client's drawing was read in one function, not followed to the screen.
- Later tiers and the AMP talents of WildStar's classes were not read.
- Damage numbers were not compared. WildStar's health and gear are on another scale.

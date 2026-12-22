# Audit 19: WildStar's telegraphs, abilities and talents

Sections 1 to 6 are about telegraphs. **Section 7, added on 22 December 2026, is about ability tiers, talents, control and PvP.**

Do telegraphs, shapes on the ground that show where an attack hits, suit our game? Yes as a warning for a few heavy attacks and for areas, no as the way of aiming.
None is in our code: Open Core is a beam at the target, and Burst a ring that shows its true radius. A line for Open Core is proposed in [DESIGN.md](../DESIGN.md#proposed-not-decided), not decided.
**Nothing here may be built before the user has put it into DESIGN.md.**

**Sources.** The game tables and English texts of client build 16042 on the developer's machine, read with a script of our own. The same client in Ghidra, for the function that builds the shapes.
NexusForever, a server emulator, for when a hit is decided. The 192 class abilities are those in the table `SpellLevel`, at their first tier. Lengths are WildStar's metres.

## 1. Answer

- In WildStar the shape *is* the aiming: 190 of the 192 class abilities have one. Taking that over would be another game, and would undo a decision.
- As a *warning* it fits us well. It gives a strong attack an answer that the opponent can see, which is the first proposal in DESIGN.md, and it is dramatic.
- [LOOK.md](../../LOOK.md) already asks for a thin outline on the ground for area attacks.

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
the terrain. That does not belong in step 4d1.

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

Agree to the two uses in section 3 and try **Open Core as a line** after the targeted beam has been played. If players dodge it sometimes and not always, the idea works.

## 6. Not checked

- Nobody has tried a shape in our game. The 1 s is an estimate from the delay, and not a measurement.
- When the real server decided a hit is known only from the emulator. The client's drawing was read in one function, not followed to the screen.
- The later tiers and the talents are now read, in section 7.

## 7. What WildStar did right in abilities, talents and player systems

**Sources.** The tables `Spell4`, `Spell4Base`, `Spell4Effects`, `EldanAugmentation`, `CCStates`, `Class` and `MatchingGameMap` with their English texts, client build 16042. Opinions come from players' and writers' pages, marked *(web)*. Nobody here has played it.

| System | What it is | Judgement |
|---|---|---|
| Few buttons | About 30 abilities for each class and at most 8 on the bar *(web)* | Right. Choosing the eight is the build |
| Ability tiers | Each ability has eight steps above its first. Steps 4 and 8 each add a **new behaviour**, the others only damage. Points do not reach for everything *(web)* | **The best of it.** The same button plays differently |
| Talents, AMPs | 87 for each class in six branches: 45 small (three ranks of 15 numbers, 1 point), 27 middle (4 points), 15 large (6, or 2 for a new ability). The middle opens after 3 points in the branch, the large after 11 | Half right. The large ones react to what one does. The small ones are WoW's filler, and some are plain PvP power that everybody in PvP needs |
| One resource for each class | Warrior: strong above 500 of 1,000. Engineer: best between 30 and 70. Esper: collects five points, then spends. Stalker: a pool that fills by itself, and stealth | Right. Ours are already of this kind |
| Control | 28 kinds, and many have their own way out: a Knockdown stops everything *except* Dash, a Tether can be destroyed, escapes name what they break | Right. "For the most part, CC is handled very well", but snares had no answer and were hated *(web)* |
| Interrupted at the right moment | The victim is open for some seconds and takes more damage *(web, from fights against creatures)* | Right: the interrupt becomes a chance, not only a stop |
| Arenas | 3v3 with **six shared respawns** for each team, 5v5 with ten. The team without any left must then be killed | Interesting: a death costs, and does not end the evening |

**Examples of steps that change the button.** Whirlwind: also pulls in those farthest away. Projected Spirit: first breaks every control. Urgent Withdrawal: two charges, and ends slows and roots. Bolster: twice on the same ally.
Cripple: at full stacks the slow becomes a root. Assassinate: a kill gives back every charge. Locus of Power, a circle one stands in for 10% more magic damage: at step 8 it is 50%, but whoever is still inside when it collapses deals 50% less for 10 s.

**What went wrong** *(web)*: equipment decided PvP more than skill; fights in groups were unreadable; aimed healing felt bad; an interrupt was not given to everybody, so a wrong choice of eight lost the dungeon; the game was built for the hardest players; it ran badly.
The four "paths" were called half-baked, the houses were praised by nearly everybody.

**For us, as proposals.** Everything needs the user's yes, and a counterpart in anime.

| Idea | Counterpart | What it needs |
|---|---|---|
| **Extensions:** each ability has one changed version, and you choose two before the match. This could be the larger layer of talents that the user agreed to on 21 December | *Jujutsu Kaisen*: extension techniques are one's own technique turned into something new | One new version for each ability worth it, beginning with one spec. Only behaviour, never plain damage |
| **Broken technique:** interrupting a long cast leaves the caster open for some seconds | *Naruto*: hand signs broken off | An aura set off by an interrupt. Not for short casts |
| **A way out for each control:** whoever is thrown can Dash as they land | *Naruto*: the body that was hit is only a log | A rule for thrown units. Break Free stays for stuns |
| **Shared lives** as a mode of 3v3 | *World Trigger*: the beaten leave the round and return later | Coming back to life. The user's decision about the first mode comes first |

**Not to take:** aimed shapes for everything (section 1), Interrupt Armor (section 4), small numbers as talents, PvP power, equipment, slows without an answer.

**Not checked:** which build of tiers and AMPs people used. What a point in the tiers cost, and whether the opening after an interrupt also worked against players: from pages only.

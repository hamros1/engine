# Audit 20: how modern WoW makes a hit feel heavy

19 December 2026. Audit 11 describes how 3.3.5a responds to a key press and a hit. This one looks at the same thing in the client 12.1.5.70961 (Midnight).
**These are proposals and not decisions.** WoW 3.3.5a stays the base for rules and numbers, and nothing here may be built before the user has agreed to it.

**Sources.** The visual tables of the client on the developer's machine, read with a script of our own and the public field definitions and event names of WoWDBDefs. I followed 17 abilities from spell to kit in detail
and counted over 1,015 active player abilities, each with the spells it triggers directly. The decompiled code was hardly used: it has almost no names. Nothing is copied, and no file or picture of Blizzard's is used.
An ability often has several visuals, for different specs and talents. An ability counts here if any of them has the feature.

## Summary

1. **Our big hits already do more than modern WoW's.** We have a short pause at contact. I found none in its data.
2. **Melee shakes the camera, casters do not.** 59 of 1,015 abilities shake it, none of them a mage's, warlock's, priest's or evoker's.
3. **Sword trails are short and always smoothed.** This confirms the correction to Slash and Rend in step 4d1 part 2B.
4. **The flinch is still the one from 3.3.5a.** There is no better stagger to learn from here.
5. **Instant spells wait for the hand.** A third of the abilities that show a model at the cast delay one, usually by 0.1 to 0.2 s.

## 1. Camera shake

| | Share or value |
|---|---|
| Abilities that shake the camera | 59 of 1,015: warrior 18, death knight 11, demon hunter 7, shaman 6, hunter, rogue and druid 4 each, paladin 3, monk 2 |
| When | Nearly always at the impact. A few area abilities shake at the cast, up to 0.3 s later |
| Pyroblast, Chaos Bolt, Mind Blast | No shake |

Two patterns cover most of them:

| Pattern | Used by | What it does |
|---|---|---|
| Long and soft | About 40, among them Mortal Strike, Obliterate, Chaos Strike, **Sinister Strike, Pummel** | Only turns the camera. 0.4 s, at 10 and 2 swings a second with strength 0.03 and 0.08 |
| Short and hard | Execute, Overpower, Death Strike and a few more | Turns and pushes the camera. 0.15 s, 15 swings a second, strength 0.08 and 0.03 |

The long one is shorter than it sounds. Its fast part has lost 90% of its strength after 0.12 s. Ambush is the strongest ordinary strike, 0.308 for 0.25 s.

**Ours:** Beam and Impale push by 0.05 yards for 0.15 s at 20 swings a second. Same length as Execute, a larger push, and no turning. Our 3.3.5a audit found no shake in any of the 21 spells we ported.
So it is modern WoW, not 3.3.5a, that shakes the camera at *ordinary* melee strikes.

## 2. Sword trails

| | Player abilities, 36 rows | All 1,172 rows |
|---|---|---|
| How long a piece of the trail lives, median | 0.2 s | 0.2 s |
| How long it is drawn, median | 0.3 s | 0.25 s |
| Fade at the end, median | 0.15 s | 0.15 s |
| "Smooth sample angle" | 60 in 35 of 36 | 60 in 1,140 |

Every trail has its own start delay, so that it begins with the blade's fast movement and not with the key press. The name of the last field says that the client adds points on a curve where the blade turns. I have not read that code.

**Ours:** Slash 0.15 s and Rend 0.25 s on the branch for part 2B, from the swing marker, with extra points on a curve. The same idea and the same size. Nothing to change.

## 3. The body

- **The attacker.** 90 abilities play the same clip twice: on the whole body for the first part, usually 0.14 to 0.4 s, and on the upper body for the rest. My reading is that the feet take part in the start of the strike
  and the legs are then free to run. In 462 others every part of the cast is on the upper body. 3.3.5a's specials are whole-body and glide ([audit 7](audit-7-animation.md)). Our legs already follow the movement.
- **The target.** Where an impact kit moves the target, it is nearly always animation 9, CombatWound: 72 of 103 entries. A few use 10, CombatCritical. Both are in 3.3.5a, and both are ours already.
- **A pause at the hit.** None found. No strike's animation stops or slows at contact. Death from Above hangs in the air, and that is a different thing. Our 80 ms pause is our own idea.

## 4. Timing

- **The effect waits for the gesture.** 226 of 651 abilities with a model at the cast delay one. The median is 0.15 s. Frost Nova's ice comes 0.15 s after the cast starts and its glow after 0.12 s; Pyroblast's hands light up after 0.12 s.
- **The number waits for the effect.** A field delays the damage number, by 0.2 s at the median where player abilities use it: Frost Strike 0.25 s, Starfire 0.3 s, Mind Blast 0.18 to 0.3 s.
- **A long cast grows.** Pyroblast's glow rises during 4.2 of 4.5 s. Our Beam charge does the same.

## 5. Many players at once

Kits have a simpler stand-in for two lower settings of spell density: 332 of the 2,551 kits that these abilities use have one for the lowest and 293 for the middle setting. Weapon trails also have distances
for each clutter level, mostly between 20 and 60 yards, which look like the range in which they disappear.
## 6. Proposals

| | Proposal | Why | When |
|---|---|---|---|
| 1 | **Try a faint shake when Slash and Lash land,** well below Impale's: 0.015 yards for 0.1 s (ours) | Modern WoW does it at Sinister Strike and Pummel. It may answer "the other abilities feel slightly useless". Today only big hits may shake, so **this changes a decision** | After the play test of part 2B, if they still feel weak |
| 2 | **Try 0.1 to 0.15 s between the gesture and the ring of Burst** (ours) | The ring should come out of the movement. Damage and rules stay instant | The same test |
| 3 | **A simpler version of each effect for crowded fights** | 5 against 5 must stay readable | Before 3 against 3 is played |
| 4 | **Keep the 80 ms pause, the shake of Beam and the trails as they are** | The user calls both big hits heavy. Modern WoW gives no reason to change them | Now |
| 5 | **Look elsewhere for a real stagger** | Modern WoW has only the small flinch. A heavier one needs another animation, from a source with a licence we can use | When animations are chosen |

Proposal 1 has a price: if every strike shakes, Impale stands out less. Test it with Slash alone first.

## 7. Not checked

- The game was not run or filmed. These are the values in the tables, not what a player sees.
- The unit of the turning strength is unknown, so it cannot be compared with ours. Who sees a shake, beyond a distance of 5 to 50 yards, was not read.
- The meaning of the conditions that end an animation part is my reading of their values. The same goes for the clutter distances.
- A pause at the hit could be in the code rather than the tables. One effect that 75 abilities use at the impact, type 30, has no known meaning.
- Encrypted rows were skipped, from none to a few hundred per table. Sounds were not studied, and they matter as much for weight.
- My table reader got some small integers wrong. It is corrected here. Checked against [audit 18](audit-18-modern-spells.md)'s main spell tables, only the proc chance had been affected, and no number there uses it.

# Audit 7: animation

How WoW 3.3.5a chooses, blends and times animations, and where we differ. Used today in `client/source/engine/client/view`
(`motions.d`, `locomotion.d`, `animator.d`, `channel.d`, `stage.d`) with rows in `data/look`. The set `free` replaces the clips in `data/free/motions.txt`.

How to read this. Paths are under wow-dev. U = WoW/Source/Object/ObjectClient/Unit_C.cpp, UC = UnitCombat_C.cpp, PC = Player_C.cpp and UL = UnitCombatLog_C.cpp in the same folder, MS = WoW/Source/Object/MovementShared.cpp, MV = WoW/Source/Object/Movement.cpp, SC = WoW/Source/Magic/MagicClient/Spell_C.cpp, M2 = Engine/Source/Model2/M2Model.cpp, SCN = M2Scene.cpp, SH = M2Shared.cpp and MD = M2Data.h in that folder.

"Measured" means read by my own parser from the 3.3.5a humanmale.m2, its 47 .anim files, its 3 .skin files and the DBCs. Foot speeds come from my own forward kinematics. **[guess]** marks what I infer. The client source is a decompilation and deviates in places, some marked "WoWFix335" (U:1609, U:16890, PC:8338).

## 1. The skeleton (measured)
| Item | Value |
|---|---|
| Bones | 138, at most 10 levels deep |
| Bones flagged as animated | 80. The other 58 are markers |
| Mesh | 5,264 vertices, 6,356 triangles |
| Attachments, events | 39 attachment points, 37 event tracks |
| Game box (CreatureModelData 49) | width 0.611, height 2.031 yd. Our body: radius 1/3, height 2.028 |

The three .skin files are **not** levels of detail. Each has all 6,356 triangles. They cut the mesh into batches of at most 64, 53 or 21 bones for old shader limits (SH:29, 1644-1676). We can use one.

Key bones are named slots that code may address without knowing the skeleton:

| Key bone | Use | Bones below |
|---|---|---|
| Root (26) | Parent of everything that moves | all |
| SpineLow (4) | **The upper-body layer starts here** | 94 |
| Waist (5) | Legs | 22 |
| Head (6) | Looking, and the upper layer if there is no spine | 15 |
| ShoulderL/R (2, 3) | Drawing and sheathing a weapon | not counted |
| ArmL/R (0, 1), fingers (8-17), jaw (7) | Grip, speech | 25 / 22 for the arms |

SpineLow and Waist are siblings under Root. That one fact makes "legs run, arms strike" possible. Any skeleton we buy or make must have the same split.

Attachments: 1 right hand, 2 left hand, 0 shield, 18 name plate, 19 ground, 20 head, and the sheath points 26-33 **[guess: exact meaning per id]**.

There is no root motion. Root stays within 0.03 yd sideways while walking and running. Attack1H leans the hips about 0.56 yd forward, but the unit does not move.

## 2. Tracks and interpolation
- Each bone has translation, rotation (four 16-bit numbers) and scale tracks, with a key list per sequence in milliseconds (MD:53-70, 104-114).
- Rotations blend between keys by normalised lerp, vectors by lerp (M2:2360-2482). Cross-fades between two sequences use slerp.
- A track can run on a global clock instead of the sequence's (3 such loops here). These are not cross-faded.
- The human uses linear keys only. The whole set is 146 real sequences, 270 s and 131,158 keys.

## 3. The sequence table (measured, 156 entries)
A sequence has an id, variation number, length, move speed, flags, weight (of 32,767), replay count, blend time, next variation and alias (MD:81-95). Flag 0x1 means play once and hold the last frame. 104 sequences sit in the .m2, 47 in external files, 10 are aliases. These categories overlap.

**Blend time is 150 ms everywhere except Stand, which is 500 ms.**

| Group | Clips and lengths in ms |
|---|---|
| Idle | Stand 2667 / 2667 / 2500 / 2667 |
| Ground | Walk 1000, Run 667, Sprint 666, Walkbackwards 1000, ShuffleLeft/Right 500 |
| Stealth | StealthStand 1334, StealthWalk 1133, StealthRun 1133 |
| Air | JumpStart 833, Jump 1000 (loop), JumpEnd 1000, JumpLandRun 833, Fall 1000 |
| Water | SwimIdle 1667, Swim 1000, SwimLeft/Right 1333/1334, SwimBackwards 1500 |
| Ready | ReadyUnarmed 1000, Ready1H 1000, Ready2H 1333, Ready2HL 1333 |
| Attack | AttackUnarmed 1000 ×2, Attack1H 1000 ×2, Attack2H 1333 ×2, Attack2HL 1333/1334/1500, Attack1HPierce 1000, AttackOff and AttackOffPierce 1000 |
| Ability | Special1H 1000, Special2H 1500, SpecialUnarmed 1000, Kick 1000, Mutilate 967 |
| Reaction | StandWound, CombatWound, CombatCritical, Parry ×4, ShieldBlock, Dodge: 1000 |
| Spell | ReadySpellDirected 533, ReadySpellOmni 667, SpellCastDirected/Omni 1000, ChannelCastDirected 500, ChannelCastOmni 1000 |
| Other | Stun 2000, Death 2000, Drown 3333, Drowned 2000, Knockdown 2000, Sheath/HipSheath 1000 |

**Variations.** Stand is weighted 30 / 6.7 / 6.7 / 56.7 %; the rare ones are the fidgets. Attack1H, Attack2H and AttackUnarmed are 50/50. Attack2HL is one third each. The choice is random by weight (M2:1678-1698). In combat or while casting, idle and ready are pinned to variation 0, so nobody fidgets in a fight (U:4129-4135).

**Fallback.** AnimationData.dbc (506 rows) gives each animation another to use when the model lacks it. The walk stops on a repeat (M2:1094-1134). Examples: Dead → Death held on its last frame; CombatCritical → CombatWound → StandWound; Attack2HL → Attack2H → Attack1H → AttackUnarmed → Stand; ChannelCastDirected → ReadySpellDirected.

**Missing in this model:** Dead, Rise, RunLeft, RunRight, SpellPrecast, SpellCast, AttackUnarmedOff.

## 4. State selects the animation
The client asks in this order and takes the first answer (U:2725-2755):

death → forced idle → vehicle → submerged → falling → moving → looting → spell (precast or channel) → combat → turning on the spot → loading a bow → sitting, sleeping, kneeling → emote → pending → default.

The question is asked again on every movement change, state change and **end of a clip** (U:14572-14851).

| State | Result | Where |
|---|---|---|
| Standing | Stand; StealthStand in stealth; SwimIdle in water | U:8370-8399 |
| Forward | speed ≥ 11 → Sprint; speed > 5 → Run; else Walk | U:7851-7903 |
| Strafe, forward + strafe | As forward, with the body turned (section 6) | U:1403-1622 |
| Back, back + strafe | Walkbackwards | U:7851-7903 |
| Stealth, moving | StealthWalk. StealthRun is never chosen | U:7885 |
| Turning on the spot | ShuffleLeft/Right, not while casting | U:1736, 2629 |
| Jump | JumpStart, then Jump as a loop | U:11400-11408, 14626-14634 |
| Walking off a ledge, knockback | Fall | U:8232, 11425 |
| Landing | Standing → JumpEnd; running → JumpLandRun; else straight on | U:2261-2298 |
| Stun | **Not a state.** The spell's "state" kit puts Stun on the unit while the aura lasts | U:4046-4118, 17024-17040 |
| Root | **No animation.** The unit stops and stands | U:11387-11397 |
| Auto-attacking | Ready stance for the held weapon | U:5767-5805 |
| Dead | Death once (Drown in water), then held | U:2440, 2815, 14604-14614 |

Three consequences:
- **A strong slow makes a runner walk.** The limit is twice walk speed, 5.0 yd/s. Frostbolt's 40 % slow gives 4.2 yd/s, so the target plays Walk at 1.68 times speed.
- Our jump lasts 825 ms and JumpStart 833 ms, so on flat ground the loop is never reached.
- The ready stance depends on auto-attack, not on "in combat". A mage who only casts stands at ease.

Ours: `onFoot` in `motions.d` uses the same limits, 5 and 11 yd/s. Stun comes from the aura kind, not from a visual kit.

## 5. Feet that do not slide
Rate = current speed / the clip's move speed. It applies only if the clip declares a speed, is a locomotion clip, and the unit moves (U:4460). When one such clip replaces another, the phase carries over so the same foot stays down (U:4463-4473). If only the speed changes, only the rate changes and the clip does not restart (U:4158-4163).

I measured how fast the planted foot moves back, with the clip at rate 1:

| Clip | Declared | Measured | Our speed | Rate needed | In WoW |
|---|---|---|---|---|---|
| Walk | 2.5 | 2.46-2.49 | 2.5 | 1.00 | correct |
| Run | 6.944 | 6.87-6.97 | 7 | 1.008 | correct |
| Walkbackwards | **0** | 2.48 | 4.5 | **1.81** | slides |
| StealthWalk | **0** | 2.2-2.5 | 4.9 at a 30 % slow (derived) | about 2.0 | slides |
| Sprint | **0** | 11.73 | 11.9 | 1.01 | fine by luck |
| JumpLandRun | **0** | 6.8 | 7 | 1.03 | nearly right |

The test in `apps/cook` measures all of them again on the real file and compares them with `data/look/motions.txt`. It gets 6.43 for JumpLandRun, which
lands and then runs; the table uses that.

Walk and Run agree with their declared speeds, which checks the method. Whether 1.81 on the backpedal looks hurried needs an eye.
For the free body see [step 4b](step-4b.md#import-and-measurements).

## 6. Lower body against the facing
The client keeps a second angle, the **render facing**: where the hips point (U:1403-1622).

- Strafing turns the hips 90° to the travel side, or 45° for forward + strafe. Back + strafe mirrors this.
- The turn is a damped spring with rate 20/s (U:1847). Going straight fades the offset out over 0.4 s.
- Standing, the facing may lead the hips by up to 90°. Past that the feet follow and shuffle (U:1588-1613).
- The difference is twisted back: half of it, up to 45°, at SpineLow, then the rest, up to 45°, at the head (U:1546).
- The feet wait only while the player turns, with the keys or the right mouse button. Afterwards they catch up within about three frames (U:1533, 3369).
  Turning with the keys always shuffles.
- In water the whole body pitches, up to 45° (U:1214, 21931-22023).

For other players the facing itself is smoothed by moving half the remaining way **each frame** (U:3362-3567). That depends on the frame rate. Ours halves it in each sixtieth of a second instead, and leaves out WoW's average over the last four differences. Creatures can have their own turn rate in CreatureMovementInfo (254 rows, about 13 non-zero).

## 7. Two layers and blending
Every bone may own a sequence; a bone without one inherits its parent's (M2:5117-5174). A unit uses two owners: **base** (the whole body) and **torso** (SpineLow and above) (U:1318-1331).

Each owner also has two slots, current and outgoing. A new clip fades in over *its own* blend time with a smoothstep curve (M2:1619-1662, 5246-5260).

The layer decision (U:4211-4262, 4494-4596):

| Situation | Base | Torso |
|---|---|---|
| Attack or cast while standing | the attack | nothing |
| Attack or cast while moving or falling | keeps running | the attack |
| Starts to run in the middle of an attack | becomes Run | takes over the attack at its current time |
| Stops in the middle | takes the attack back | fades out in 150 ms |
| Special1H, Special2H, SpecialUnarmed, death | the clip, always | nothing |
| Turning on the spot during a cast or attack | the clip | nothing |

Ours needs no hand-over: the strike is a layer of its own from the start, and its share in the legs goes to nothing in 150 ms when the unit runs.

The specials are whole-body, so Eviscerate and Rupture on the run **freeze the legs while the body glides**. Ours keep running.

**The flinch** uses a trick: the wound clip goes into the *outgoing* slot at 75 % weight and fades over its full length (M2:1666-1674; U:17098-17139). It colours the pose without interrupting the attack. Ours is a layer of its own with the same weight.

**A visible fault:** a third clip arriving during a fade replaces the outgoing one only if that is at 50 % or less. Otherwise the half-faded new clip is thrown away, which pops. Ours freezes the pose that was shown and fades from it (`channel.d`), so three changes in a row cannot leap.

## 8. Attacks
The white swing is chosen in PlayAttackerRound (U:13371-13427):

| Weapon | Main hand | Off hand |
|---|---|---|
| Sword, axe, mace | Attack1H | AttackOff |
| Dagger | Attack1HPierce | AttackOffPierce |
| Two-handed sword, axe, mace | Attack2H (Attack1H if something is in the off hand) | - |
| Polearm, staff, spear | Attack2HL | - |
| Fist weapon, nothing | AttackUnarmed | AttackUnarmedOff, falls back to AttackOff |

AttackAnimKits.dbc (26 rows) and AttackAnimTypes.dbc (7 rows) look like this very table. I found no use of them beyond loading; the choice is in code. Ours is `data/look/weapon_motions.txt`.

**Length.** Always rate 1.0, so 1.0 to 1.5 s whatever the swing timer says. Two exceptions:
- A new swing arriving while one still plays does not interrupt it. The old one runs at 2× and the new one is queued (U:4434-4438, 2594-2625). This is how a fast dual-wielder looks fast.
- After a miss or dodge, the follow-through runs at 0.5× (UC:598-604).

**Start.** A white swing starts when the server's result arrives, so the outcome is known before the arm moves. A sheathed weapon jumps to the hand (UC:801-840). Our own instant attacks start on the key press instead, see [audit 11 §5](audit-11-feel.md#5-what-we-should-do-about-prediction).

## 9. The moment of the hit
Clips carry named markers. Three matter for a swing:

| Marker | Effect | Where |
|---|---|---|
| $CPP | The victim starts to parry, dodge or block | UC:680-707 |
| $CSS | Swing sound, if it connects | UC:625-644 |
| $CAH | **Hit:** damage number, hit sound, flinch, blood | UC:598-623 → 138-189 → 422-535 |

| Clip | $CPP | $CSS | $CAH (ms) |
|---|---|---|---|
| AttackUnarmed | 0 / 134 | 233 / 400 | 300 / 467 |
| Attack1H | 67 / 200 | 300 / 433 | 400 / 533 |
| Attack1HPierce | 0 | 200 | 300 |
| AttackOff, AttackOffPierce | 200 | 367, 433 | 534, 533 |
| Attack2H | 333 / 200 | 533 / 467 | 666 / 533 |
| Attack2HL | 233 / 334 / 200 | 467 / 534 / 433 | 567 / 667 / 533 |
| Special1H, Special2H | 167, 567 | 367, 834 | 500, 900 |
| Kick | 0 | 200 | 266 |

- If the next result arrives first, the waiting one is shown at once (UC:539-551, 812). If the attacker has no visible model, it also shows at once (UC:830-836).
- **Spell and ability damage does not wait.** The number appears when the damage message is read (UL:2520-2592). So Sinister Strike shows its number before the blade lands, while a white swing shows it in time.
- The health bar follows the health field from the server, not the marker.

Other markers: footsteps (Walk 533/0, Run 367/33), missile release (SpellCastDirected 200, SpellCastOmni 300), weapon changes place (Sheath 500, HipSheath 567), body hits the ground (Death 1300 and 2000).

**Ours.** `formats` renames $CPP to "react", $CSS to "swing", and $CAH and $AH0 to $AH3 to "hit". Differences from WoW:

- A result whose marker never comes, because a stun or death cut the strike off, shows after 1 s (ours, `stage.d` `longest`).
- A killing blow shows its whole size, as WoW does: the packet carries the full damage and the excess beside it.
- Abilities with a kit that has `atSwing` or `holdMs` time their own landing cue, see [LOOK](../../LOOK.md#effects).
- Blood, blocking, sheathing and two-handed weapons are not built.

## 10. Casting
A spell points to a SpellVisual (9,406 rows), which points to kits (8,663 rows): precast, cast, channel, impact, state. A kit names a start animation, a loop animation, effects, a sound and a shake.

| Phase | Animation | Layer |
|---|---|---|
| Cast time running | The precast kit's loop, usually ReadySpellDirected or Omni (SC:868-972) | torso if moving |
| Launch | The cast kit, once | same |
| Channel | The channel kit's loop while the channel lasts (U:2510-2592) | same |
| Landing | The impact kit on the target, usually a flinch | flinch slot |
| Aura on the target | The state kit, e.g. Stun | overrides |
| Interrupted, failed, cancelled | **No clip of its own.** The cast state is cleared, the state is asked again, and the body fades to idle in that clip's blend time (SC:842-862). A fizzle sound plays (SC:1477) | - |

The clip for each of our WoW spells is in `data/look/spell_motions.txt`, read from the DBCs. Frost Nova's root has no animation, and Stealth, Sprint and Icy Veins move nobody.
Special1H and Special2H are swapped for the variant that fits the held weapon (U:4402-4413).

## 11. Sheathing and reactions
**Sheathing** (U:13694-13745, 14188-14425). Three states: sheathed, melee, ranged. When the player toggles it, Sheath or HipSheath plays on the shoulder bones only, a third layer, and the weapon changes place at the marker (U:18737-18743, 14939). Entering combat, casting and all remote changes are instant (U:634-648).

**Reactions.** Critical → CombatCritical; hit in melee → CombatWound; otherwise StandWound. A parry follows the defender's weapon: Parry1H, Parry2H, Parry2HL or ParryUnarmed (U:18860-18905). For spells, dodge, parry and block play at once (UC:374-418).

## 12. Remote units, level of detail, cost
Remote units run the same code. Each movement message sets flags and asks for the animation again (U:11364-11467, 12455-12457). Position comes from a smoothed queue (MV:565-605). The playback rate uses the *nominal* speed, not the distance really covered, so a unit catching up slides. Ours uses the distance covered, see [below](#grounded-stride-in-fights).

I found no level of detail for animation: all models in the animate list do full work each frame (SCN:1744-1746), split over two threads (SCN:1702-1723).

**Cost:** a synthetic test in C at -O2 (138 bones, two clips blended, one thread of an i9-13900K) gave **11 µs per pose**, about 0.4 ms a frame for 40 units. It is neither our D code nor WoW's. A distance rule can wait until large battlegrounds.

## 17. Decisions

| Question | Built now | Who decided |
|---|---|---|
| 1. When does your own attack start? | Instant abilities on the key press, taken back on refusal. White swings on the result, as WoW | Written in LOOK |
| 2. Fix WoW's sliding feet? | Yes, with `groundSpeed` in the motion rows | Our suggestion, the user has not judged it |
| 3. May the legs run during finishers? | Yes. WoW freezes them | Same |
| 4. When does the number show? | Health at once, white-swing number at the marker (at most 1 s), ability numbers at once | As WoW, apart from the 1 s |
| 5. Should swing clips follow weapon speed? | No, as WoW: normal speed, 2× when the next swing is waiting | As WoW |
| 6. Walk when slowed below 5 yd/s? | Yes, as WoW. It shows the opponent that the slow works | The user has not judged it |

## 18. Not checked
- Whether 1.81× on the backpedal looks good. Any female, other race, creature, mount or vehicle.
- The live client was not run, so behaviour may be wrong where the decompilation is wrong.
- When WoW's own instant abilities start (key press or server message) was not followed to the end. I believe server message **[guess]**.
- How hidden units stop being animated, and whether their markers still fire.
- The bow and gun cycle, fishing, emotes, flying, Ice Block's frozen look, and how a Polymorph model swap changes the skeleton.
- StealthWalk's foot speed is less certain than the others: the two feet gave different results.

## Grounded stride in fights

WoW: `CGUnit_C::ChooseMovementAnim` chooses the gait, `PlayBaseAnimation` relates playback to the sequence's ground speed and
carries phase between gaits (U:4360–4474). `PreAnimate` turns the hips. `ShouldSplitTorsoAnimation` and `FootstepAnimEventHit`
separate upper-body playback and foot contacts.

**Our distance clock is a presentation choice** (`locomotion.d`). A loop with a ground speed advances by the horizontal yards covered after
collision, divided by that speed. A loop without one uses elapsed time. Every step crossed counts, in order, even over several loops.
The blend has its own time. [LOOK](../../LOOK.md#playing-a-movement-clip) has the rules for walls, reversals and corrections.

A picture can hold both the end of a run and a takeoff. Finish the grounded intervals and count their markers before changing the base pose.
Only the remaining time belongs to the jump. A step's sound enters the mixer on the first picture that shows its interval, even if that picture ends in the air.

### Grounded stride checks

Over 13 input sequences, two views and four frame rates (30, 60, 144 Hz and irregular), the mixer played all 268 ground contacts and 56 landing
contacts once each. Before, a contact just before takeoff could be lost at 30 Hz.
A blocked player at rest now takes the whole-body flinch in both views (approved 20 December 2026).

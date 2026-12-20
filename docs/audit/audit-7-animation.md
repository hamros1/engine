# Audit 7: animation

How to read this. Paths are under wow-dev. U = WoW/Source/Object/ObjectClient/Unit_C.cpp, UC = UnitCombat_C.cpp, PC = Player_C.cpp and UL = UnitCombatLog_C.cpp in the same folder, MS = WoW/Source/Object/MovementShared.cpp, MV = WoW/Source/Object/Movement.cpp, SC = WoW/Source/Magic/MagicClient/Spell_C.cpp, M2 = Engine/Source/Model2/M2Model.cpp, SCN = M2Scene.cpp, SH = M2Shared.cpp and MD = M2Data.h in that folder.
"Measured" means read by my own parser from the 3.3.5a humanmale.m2, its 47 .anim files, its 3 .skin files and the DBCs. Foot speeds come from my own forward kinematics. **[guess]** marks what I infer. The client source is a decompilation and deviates in places, some marked "WoWFix335" (U:1609, U:16890, PC:8338). Nothing was seen moving on a screen.

## 0. The short version
1. WoW picks one animation from the unit's state with an ordered list of questions, then decides whether it goes on the whole body or only on the spine and up.
2. Only Walk and Run declare a ground speed. Only they are rate-matched, so **WoW's own backpedal and stealth walk slide**. We can fix that with measured speeds in a table.
3. There is no strafe animation. The legs run forward with the body turned, and the spine and head twist back.
4. Attack clips always play at normal speed. Their length does **not** follow swing speed.
5. White-swing damage numbers wait for a marker in the clip, 0.30 to 0.67 s after the server's result. Spell and ability damage numbers show at once.
6. All of this is presentation. `game` needs one new field: which hand struck (section 14).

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

Attachments we need first: 1 right hand, 2 left hand, 0 shield, 18 name plate, 19 ground, 20 head, and the sheath points 26-33 **[guess: exact meaning per id]**.

There is no root motion. Root stays within 0.03 yd sideways while walking and running. Attack1H leans the hips about 0.56 yd forward, but the unit does not move. This agrees with LOOK.md: movement is gameplay data.

## 2. Tracks and interpolation
- Each bone has a translation, a rotation (four 16-bit numbers) and a scale track. Each track holds a separate key list per sequence, in milliseconds (MD:53-70, 104-114).
- Keys are found by binary search. Rotations blend between keys by normalised lerp, vectors by lerp (M2:2360-2482). Cross-fades between two sequences use slerp.
- A track can run on a global clock instead of the sequence's (3 such loops here). These are not cross-faded.
- Measured: the human uses linear keys. The curved types exist in the format but not in these bone tracks.

| Clip | Translation tracks | Rotation tracks | Keys |
|---|---|---|---|
| Stand | 19 | 36 | 800 |
| Run | 17 | 57 | 704 |
| Attack1H | 19 | 57 | 784 |
| Death | 20 | 58 | 1,514 |

The whole set is 146 real sequences, 270 s and 131,158 keys. A slice needs about 40 of them.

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
- Our jump lasts 825 ms and JumpStart 833 ms. On flat ground the loop is never reached.
- The ready stance depends on auto-attack, not on "in combat". A mage who only casts stands at ease.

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

Walk and Run agree with their declared speeds, which checks the method. Rate 1.81 on the backpedal may look hurried; it needs an eye, not a formula.

## 6. Lower body against the facing
The client keeps a second angle, the **render facing**: where the hips point (U:1403-1622).

- Strafing turns the hips 90° to the travel side, or 45° for forward + strafe. Back + strafe mirrors this.
- The turn is a damped spring with rate 20/s (U:1847). Going straight fades the offset out over 0.4 s.
- Standing, the facing may lead the hips by up to 90°. Past that the feet follow and shuffle (U:1588-1613).
- The difference is twisted back: half of it, up to 45°, at SpineLow, then the rest, up to 45°, at the head (U:1546). *Corrected on 18 December 2026; it said that the spine takes all it can.*
- The feet wait only while the player turns, with the keys or the right mouse button. Afterwards they catch up within about three frames (U:1533, 3369).
  Turning with the keys always shuffles.
- In water the whole body pitches, up to 45° (U:1214, 21931-22023).

For other players the facing itself is smoothed by moving half the remaining way **each frame** (U:3362-3567). At 30 and 144 frames per second that gives different motion. Creatures can have their own turn rate in CreatureMovementInfo (254 rows, about 13 non-zero).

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

The hand-over in rows 3 and 4 is the part to get right. Without it, every attack restarts or is cut when the player touches a key.

The specials are whole-body, so Eviscerate and Rupture on the run **freeze the legs while the body glides**.

**The flinch** uses a trick: the wound clip goes into the *outgoing* slot at 75 % weight and fades over its full length (M2:1666-1674; U:17098-17139). It colours the pose without interrupting the attack.

**A visible fault:** a third clip arriving during a fade replaces the outgoing one only if that is at 50 % or less. Otherwise the half-faded new clip is thrown away, which pops.

## 8. Attacks
The white swing is chosen in PlayAttackerRound (U:13371-13427):

| Weapon | Main hand | Off hand |
|---|---|---|
| Sword, axe, mace | Attack1H | AttackOff |
| Dagger | Attack1HPierce | AttackOffPierce |
| Two-handed sword, axe, mace | Attack2H (Attack1H if something is in the off hand) | - |
| Polearm, staff, spear | Attack2HL | - |
| Fist weapon, nothing | AttackUnarmed | AttackUnarmedOff, falls back to AttackOff |

AttackAnimKits.dbc (26 rows) and AttackAnimTypes.dbc (7 rows) look like this very table. I found no use of them beyond loading; the choice is in code. Ours should be the table.

**Length.** Always rate 1.0, so 1.0 to 1.5 s whatever the swing timer says. Two exceptions:
- A new swing arriving while one still plays does not interrupt it. The old one runs at 2× and the new one is queued (U:4434-4438, 2594-2625). This is how a fast dual-wielder looks fast.
- After a miss or dodge, the follow-through runs at 0.5× (UC:598-604).

**Start.** The clip starts when the server's result arrives, so the outcome is known before the arm moves. A sheathed weapon jumps to the hand (UC:801-840).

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

**Built on 18 December 2026** in `client/view/stage.d`, `client/view/animator.d`, `data/look/weapon_motions.txt` and `data/look/spell_motions.txt`.
`formats` renames $CPP to "react", and $CAH and $AH0 to $AH3 to "hit". Differences from WoW:

- A result whose marker never comes, because a stun or death cut the strike off, shows after 1 s. The second is **ours**.
- Other units turn by half of what is left in each sixtieth of a second, whatever the frame rate. WoW does it per frame (U:3376-3567), so there it
  depends on the frame rate. WoW's average over the last four differences is left out.
- The flinch is a layer of its own, not the outgoing slot. Its weight is the same: three quarters, falling to nothing over the clip.
- A killing blow shows its whole size, with what went beyond the health, as WoW does: the packet carries the full damage, and the excess beside it.
- Blood, sounds, blocking and two-handed weapons are not built.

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

Our slice's spells (measured):

| Spell | Precast → cast | Target |
|---|---|---|
| Fireball, Frostbolt | ReadySpellDirected → SpellCastDirected | CombatWound |
| Fire Blast, Ice Lance | none → SpellCastDirected | CombatWound / none |
| Counterspell, Polymorph | ReadySpellOmni → SpellCastDirected | - |
| Frost Nova, Ice Barrier, Ice Block, Arcane Power, Evasion | ReadySpellOmni → SpellCastOmni | Frost Nova's root has no animation |
| Blizzard / Arcane Missiles | ChannelCastOmni / ChannelCastDirected | - |
| Sinister Strike | Attack1H | - |
| Eviscerate, Rupture | Special1H | - |
| Kidney Shot / Cheap Shot | Attack1HPierce / Attack1H | Stun |
| Kick | Kick | CombatCritical |
| Slice and Dice / Vanish | AttackUnarmed / SpellCastOmni | - |
| Stealth, Sprint, Icy Veins | none | - |

Special1H and Special2H are swapped for the variant that fits the held weapon (U:4402-4413).

## 11. Sheathing and reactions
**Sheathing** (U:13694-13745, 14188-14425). Three states: sheathed, melee, ranged. When the player toggles it, Sheath or HipSheath plays on the shoulder bones only, a third layer, and the weapon changes place at the marker (U:18737-18743, 14939). Entering combat, casting and all remote changes are instant (U:634-648).

**Reactions.** Critical → CombatCritical; hit in melee → CombatWound; otherwise StandWound. A parry follows the defender's weapon: Parry1H, Parry2H, Parry2HL or ParryUnarmed (U:18860-18905). For spells, dodge, parry and block play at once (UC:374-418).

## 12. Remote units, level of detail, cost
Remote units run the same code. Each movement message sets flags and asks for the animation again (U:11364-11467, 12455-12457). Position comes from a smoothed queue (MV:565-605). The playback rate uses the *nominal* speed, not the distance really covered, so a unit catching up slides.

**Level of detail:** I found none for animation. A one-bone, one-sequence model takes a simple path (M2:7542-7547). All others do full work for as long as they are in the animate list, which is rebuilt each frame (SCN:1744-1746). Two threads each take every other model (SCN:1702-1723). How hidden units leave the list is only partly traced.

**Cost, measured with a synthetic test:** 138 bones, two clips blended, random keys, C at -O2, one thread of an i9-13900K: **11 µs per pose**. That makes 100 units about 1.1 ms and 40 about 0.4 ms per frame. It is not our D code and not WoW's. It says that a simple version is enough for the slice, and that a distance rule can wait until large battlegrounds.

## 13. Flaws to avoid
| Flaw in WoW | What we do |
|---|---|
| Model code reads the game's animation table (M2:1094-1134; our ARCHITECTURE.md:44 says so too) | Fallbacks are resolved when content is cooked |
| Sets of animation ids live in functions: is it an attack, an upper-body clip, locomotion | Tags in a table row |
| One 32-bit field of anonymous state bits, changed in dozens of places | A small record, computed from the unit's state |
| Smoothing per frame | Smoothing by elapsed time |
| Clips without a speed slide | The importer measures; the table stores; a test checks |
| Specials freeze the legs | A layer column per clip |
| A third clip in a fade pops | Freeze the current pose and fade from it |
| Animation waits for files (M2 WaitForLoad) | Clips are loaded before the match |
| Feedback lost or rushed if a clip is missing | Feedback has its own timer, filled from the marker |

## 14. Port plan
**Who owns what**

| Module | Owns |
|---|---|
| `formats` | Reads .m2, .anim and .skin offline from the developer's client |
| `cook` | Resolves aliases and fallbacks, measures foot speed, writes our format outside the repository |
| `assets` | Skeleton and Clip types, and the tables below |
| `client.view` | State → clip choice, layers, hips angle, pose, markers. No drawing |
| `scene`, `render` | Receive finished bone matrices. Know no clip names |
| `game` | Nothing about animation. It already emits what we need: CastStarted, CastStopped, CastLaunched, SpellLanded, Damaged, AuraApplied, AuraRemoved, UnitDied |

**One gap in `game`:** `Damaged` marks a white swing by an empty spell, but not which hand struck (game/source/engine/game/events.d:31, swing.d:68). Without the hand the client cannot choose AttackOff. This needs one field.

**Records**
- Skeleton: parent, rest position, and named bones (root, spine, waist, head, shoulders, hands).
- Clip: length, loops or holds, blend time, ground speed, tracks, markers by neutral name (hit, swing, react, release, footLeft, footRight, weaponMoves).
- UnitAnimation, one per visible unit: hips angle, base layer, torso layer, flinch, sheath layer, queued swing. Each layer: clip, time, rate, outgoing pose, fade.

**Tables**, keyed by neutral names so that the clips can be replaced:

| Table | Columns |
|---|---|
| `animation_states` | state (idle, run, runBack, jumpStart, stunned...), clip, fallback state, layer (full, upper, split when moving), tags, ground speed |
| `clip_variations` | state, clip, weight, allowed in combat |
| `weapon_animations` | weapon kind, hand, attack, ready, parry |
| `visual_kits` (already in GAMEPLAY.md) | precast, cast, channel, impact and aura **state names** |

**Flow per frame:** read the interpolated unit and its events → choose the state (a pure function) → assign layers → advance time and collect markers → evaluate the pose → twist the spine and head → hand over matrices.

**Minimum for the first client slice, in order**
1. Stand, Run, Walk, Walkbackwards, with rate, phase and hips angle. This is step 5 of ARCHITECTURE.md.
2. JumpStart, Jump, JumpEnd, JumpLandRun, Fall, ShuffleLeft/Right, Sprint.
3. The torso layer with hand-over. Attack1H, Attack1HPierce, AttackOff, AttackOffPierce, AttackUnarmed, Special1H, Kick, Ready1H, ReadyUnarmed.
4. ReadySpellDirected/Omni, SpellCastDirected/Omni, ChannelCastDirected/Omni.
5. Stun, Death, StealthStand, StealthWalk, CombatWound, CombatCritical, Dodge, Parry1H, ParryUnarmed.

Later: swimming, sheathing, two-handed weapons, shields, emotes, mounts.

**Tests without a window.** They use a small skeleton written by us in the test, never Blizzard files.

| Test | Passes when |
|---|---|
| State table | Every combination of movement, aura and cast gives the expected state |
| Coverage | Every state a spell or weapon names exists or has a fallback; no loops |
| Feet | Planted foot drifts under 5 % of ground speed at 7, 4.5, 4.2, 2.5 and 11.9 yd/s |
| Phase | Walk → run → walk keeps the same foot down |
| Hand-over | Start and stop during an attack: the attack's time never jumps |
| Markers | Each fires exactly once, at any frame length, also after a 200 ms hitch |
| Frame rate | 30 and 144 frames per second give the same hips angle within 1° after 0.5 s |
| Fades | Bones never jump more than a set angle between frames, also with three changes in 100 ms |
| Determinism | The same seed gives the same variations |
| Feedback | Every Damaged event shows exactly one number, also if the clip is missing or the unit dies |

The foot test can also run on the imported files on the developer's machine, and be skipped where they are absent.

## 15. Dependencies, size, priority
- **Needs first:** the importer, the cooked format, skinning in `render`, interpolated positions for remote units, weapon kinds from items (audit 5).
- **Needed by:** sound (markers), spell effects (attachments, release marker), name plates, and the feel of every ability.
- **Size [guess]:** importer 600-900 lines, pose and blending 500-700, choice and layers 500-700, tables 150 rows, tests 600. The client's Unit_C.cpp alone is over 23,000 lines, but most of that is not animation.
- **Priority:** high for parts 1-3 of the slice, since the fight cannot be judged without them. Parts 4-5 directly after. Sheathing and swimming are low.

## 16. Where this meets our documents
| Our text | Finding |
|---|---|
| LOOK.md: "an attack starts on the frame after the key press" | WoW starts white swings on the server's result. See decision 1 |
| LOOK.md: "Feet must not slide" | WoW's own do, in backpedal, stealth and whole-body specials. "What WoW does" (CLAUDE.md) and this line conflict. See decision 2 |
| LOOK.md lists "strafe" as an animation | No such clip in the human model. It is Run plus the hips angle |
| LOOK.md lists "stunned" | Comes from the spell's visual in WoW. Our stun aura kind can select it directly, which is simpler |
| ARCHITECTURE.md step 5 | Right, but should also name the hips angle; without it strafing looks broken |

## 17. Decisions for the user
1. **When does your own attack start moving?** Suggestion: your own instant abilities start on the key press if the client believes they are allowed, and fade out if the server refuses. White swings start on the result, as in WoW.
2. **Fix WoW's sliding feet?** Suggestion: yes, with measured speeds in the table. It costs one column.
3. **May the legs keep running during Eviscerate and similar?** Suggestion: yes, play them on the torso when moving. This differs from WoW; one column switches it back.
4. **When does the damage number show?** Suggestion: as WoW. Health at once, the white-swing number at the hit marker, ability numbers at once. Cap the wait at 0.7 s.
5. **Should swing clips follow weapon speed?** Suggestion: no, as WoW: normal speed, 2× when the next swing is waiting.
6. **Walk when slowed below 5 yd/s?** Suggestion: keep. It tells an opponent at a glance that the slow works.

**Built on 18 December 2026** in `client.view`, following the suggestions 2, 3 and 6, which the user has not decided separately. Unlike WoW, the strike is a layer of its own from
the start: its share in the legs goes to nothing in 150 ms when the unit runs, so a strike is never handed over and cannot start again.

## 18. Not checked
- Nothing was viewed. Whether 1.81× on the backpedal looks good is unknown.
- Only the human male. No female, other race, creature, mount or vehicle.
- The live client was not run, so behaviour is read from the decompilation and may be wrong where that is wrong.
- When the caster's own instant abilities start (key press or server message) was not followed to the end. I believe server message **[guess]**.
- How hidden units stop being animated, and whether their markers still fire, is only partly traced.
- The bow and gun cycle, fishing, emotes, flying, Ice Block's frozen look, and how a Polymorph model swap changes the skeleton.
- StealthWalk's foot speed is less certain than the others: the two feet gave different results.
- The cost figure is synthetic. Skinning, upload and memory were not measured.

## Grounded stride in fights

In WoW's `Object/ObjectClient/Unit_C.cpp`, `CGUnit_C::ChooseMovementAnim` chooses the gait,
`PlayBaseAnimation` relates playback speed to the sequence's ground speed and carries phase
between gaits (lines 4360–4474). `PreAnimate` turns the hips. `ShouldSplitTorsoAnimation` and
`FootstepAnimEventHit` distinguish upper-body playback and foot contacts.

Our distance clock is a presentation choice. A loop with a positive ground speed advances by
horizontal yards divided by that speed. A loop without a speed uses elapsed time. Count each
step crossed in order, even over multiple loops. Keep time for the blend separate from this
advance. Existing motion rows supply all clips, speeds, blend times and markers.

A picture can include both the end of a run and takeoff. Finish the grounded intervals in order
and count the real clip markers before changing the base pose. Only the remaining unfrozen time
belongs to the jump. The action layer still advances once for the whole unfrozen picture.
The marker belongs to the interval in which the foot came down. Its sound enters the mixer
on the first picture that presents that interval, even when the picture ends in the air.

The existing flinch rule uses the displayed stance. A blocked player at rest in idle or ready
takes a whole-body reaction when no action is running. This includes the blocked owner's
reaction in the frame 168 review (approved 20 December). Moving and attacking keep their
existing mask rules.

### Grounded stride checks

Tested against `fbec893` on 20 December 2026. A crossing occurs within a movement interval.
The mixer gets the contact when the first picture containing that interval is presented.
Columns below give the last completed input sample at that picture. The irregular schedule
repeats 7, 17, 6 and 30 units of 1/720 s (ours, test only).

| Last contact before takeoff | Marker in clip | Interval ending at sample | 30 Hz | 60 Hz | 144 Hz | Irregular |
|---|---|---:|---:|---:|---:|---:|
| free jump 56, owner | 67 ms | 55 | 56 | 55 | 55 | 55 |
| wow jump 68, owner | 267 ms | 67 | 68 | 67 | 67 | 67 |
| wow jump 68, observer | 267 ms | 73 | 74 | 73 | 73 | 75 |
| free jump 158, owner, running from 51 | 67 ms on third loop | 157 | 158 | 157 | 157 | 157 |

For the observer, the run crosses the marker between Track 66 and 67. The medium changes at
67.5. The 30 Hz picture ending at Track 68 therefore has only half a tick of jump playback.
The fifth free contact in the longer run used to be lost at 30 Hz. Across 13 input sequences in
each set, both views and all four cadences, the mixer admitted all 268 ground contacts and
56 landing contacts once each. Landing cues matched the control at each cadence. The fifth
armour rustle in the long wow run was absent in both builds, both views and all cadences.

The unchanged 254-file comparison leaves ten differences. Picture names below omit `.rgba.z`.
The counts are changed pixels, with no tolerance applied.

| Recording | Change |
|---|---|
| free-delayed | 148-0 blending out of movement (14) |
| free-direct | 148-0 blending out of movement (11), 148-1 running (1) |
| wow-delayed | 148-0 blending out of movement (238), 148-1 walking (2), 174-1 stopping (5) |
| wow-direct | 148-0 blending out of movement (237) |
| wow-offline | `trace`, `offline.f32` and `test.wav` follow the same steps and rustles at frames 22, 42 and 62 instead of 21, 41 and 61, in step with the displayed feet |

The separate blocked-owner check at frame 168 now shows the same whole-body reaction in
both views. Moving and active-attack checks retained their previous masks. The ten combat
diagnostic logs matched for action selection, markers, flinches and non-stride audio.

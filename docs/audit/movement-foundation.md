# Movement: the rules, the reasons and the open defects

How a body moves, how it casts while moving, how Lunge, Dash and throws travel, and how the client's own prediction is put right. All of it is in our code today.
The rules themselves are in [GAMEPLAY.md](../../GAMEPLAY.md#4-a-cast-step-by-step) §4 and its sections on travel, and in [SERVER.md](../../SERVER.md#movement). This file adds the numbers, the evidence and [what is still wrong](#open-defects). [Audit 14](audit-14-prediction.md) has more on prediction.

The simulation runs 60 steps a second. "Ours" marks what is not WoW's.

## Where the code is

| Subject | File |
|---|---|
| One step of a body | `game/movement.d` `stepBody`. The server, the owner's prediction, replay and the offline fight all use it |
| Order of one step | `game/step.d` |
| Lunge and Dash; throws; collision on the way | `game/travel.d`; `game/force.d`; `game/sweep.d` |
| Casting: checks, waiting for a stop | `game/cast_.d`, `game/stops.d` |
| Inputs, late jumps, proof of a stop | `server/intent.d`, `server/jumps.d`, `server/stops.d` |
| Own prediction and replay | `client/predict/moving.d`, `client/predict/jumps.d` |
| What a key press may send | `client/predict/feedback.d` |
| Other units on the screen | `client/view/track.d` |

## Walking, jumping, swimming

WoW's numbers are in `data/baseline/movement.txt`: run 7 yards a second, back 4.5, swim 4.722 and 2.5, gravity 19.2911, jump 7.9555, water jump 9.0967. Ours: water deeper than 1.5 yards means swimming. **Our own characters run 8.5 and 5.5 backwards** (`data/free/movement.txt`, the user, 21 December 2026).

- Sideways uses forward speed. More than about 110° away from the facing (a projection below − 0.35, ours) counts as backward. Nothing speeds up walking backward.
- Only the strongest speed increase and the strongest slow count. A root or stun stops horizontal movement. A stun also stops turning.
- A jump is 1.64 yards high and lasts 0.825 s, in our own set 0.72 s (below). It keeps its horizontal speed, also through a later slow. **There is no steering in the air.** Only a body with no horizontal speed may choose a direction once.
- Units do not block each other. A dead body goes on falling.
- <a id="stepping-up"></a>**Stepping up** (26 December 2026). A rim is climbed only if one step brings the ball under the feet so near its edge that it can stand there: up to 0.078 yards. A run
  makes 0.142, a slow of 50% only 0.071, so slowed people stood before a rim of a third of a yard. Now whoever is slower than a run looks ahead as far as a run does, and is put where they
  can first stand, in quarters of a run's step. That gives them about 0.1 yards on each rim, at most 0.14. Nothing changes from the speed of a run on. Numbers by hand in `game/test/slowedsteps.d`.
  **WoW's client** (`Movement.cpp`: `AttemptStepUp` 3707, `TraceSurface` 3830) looks ahead 1.19 times the step height, 1.19 yards, whatever the speed or the time, against the wall and not along the way.
  The height is 1 yard, counted from where the climb began. Only how fast one rises depends on the way walked: three yards up for each yard. Ours differs: it looks along the way, no further than
  one step of a run, and lifts at once. So at more than about 56° from straight on nobody gets up, at any speed, and with a speed-up the greatest height is some hundredths of a yard more.
  WoW draws the real place and smooths nothing (`Unit_C.cpp` `BuildSmoothPosition` 7938), so there one is seen going up for as long as it takes. With us the unit is up after one step, and only the
  picture of one's own unit goes up at WoW's pace: way walked over the radius of the body, 0.425 yards in a step at a run (`predict/gliding.d`, `Climbing`). Down a rim nothing is drawn differently.

<a id="our-own-jump"></a>**Our own jump** (25 December 2026, ours; the set `wow` keeps WoW's). Height h = v²/2g and time t = 2v/g, so g = 8h/t² and v = 4h/t. With h = 1.6404 and t = 0.72:

| In `data/free/movement.txt` | Was | Is | Gives |
|---|---|---|---|
| `gravity` | 19.2911 | 25.3147 | |
| `jumpSpeed` | 7.9555 | 9.1133 | 1.64 yards, 44 steps instead of 50 |
| `airJumpSpeed`, 80% of it | 6.3644 | 7.2906 | 1.05 more, so still 2.69 in all. Zones count 2.75 |
| `waterJumpSpeed` | 9.0967 | 10.4206 | still 2.14 out of the water |
| `jumpMemoryMs`, `ledgeJumpMs` | | 100 | 6 steps |

A fall from the 3 yards of a ledge takes 0.49 s instead of 0.56. The greatest speed of a fall is unchanged.

**WoW's client,** the reconstructed 3.3.5a source under `WoW/Source/Object`: `MovementShared.cpp` `CalcCurrentSpeed` (104), `StartMove` (1188) and `Jump` (1739) treat falling apart from walking. A running jump puts off a new direction, a standing one can still take one. `Movement.cpp` `SaveMoveState` (653) and `RestoreMoveState` (639) keep flags, angles, speeds and fall time, not only a position.
The emulators check positions that the client reports (`WorldSession::HandleMovementOpcode`). We never accept a position, so they could not answer how to order our inputs.

## The order of one step

1. Commands, in the order received. Each player's movement input comes before their other commands. An instant spell launches here, at the positions before this step.
2. All bodies move.
3. Casts that waited for this movement are checked again. Then running casts and queued spells.
4. Shots, auras, auto attacks, power, combat state, match result.
5. Throws that hits have caused are set up. They move from the next step.

## Casting and moving

<a id="change-3-cast-admission"></a>
**A cast with a wind-up that movement breaks** cannot start or go on while the body moves, is in the air or travels. Instants can. Turning is allowed. WoW's client asks the same before it sends a spell: `Spell_C.cpp` `Spell_C_CastSpell` (8447) calls `Unit_C.cpp` `CGUnit_C::CheckAndReportSpellInhibitFlags` (16105), which includes falling.
TrinityCore checks at the start and again during the cast (`Spell::CheckMovement`), AzerothCore too. CMaNGOS compares positions during the cast. None of them shows Blizzard's order within one step. The next two rules are ours.

- **Jump or landing in the same step.** In the air, or with a jump that could start in this step, the request waits for step 3 above and is checked once. Taking off refuses it, landing at rest starts it. It reserves nothing, and an instant can win. A rooted body cannot take off, so its cast starts at once and can be interrupted.
- <a id="grounded-stop-admission"></a>**Stopping on the ground.** The key is let go and the spell pressed between two input samples, or the server is a few inputs behind. `CastSpell.stopInput` names the last input that was sent. If the server holds real inputs which show movement up to there and then a stop, the request waits for that one stop.
  A guess, a skip or a jump ends the wait. A legal cast, a queued spell or a newer wait replaces it. Escape removes it by its number. The bar starts only when the server starts the cast, and the full cast time counts from there.
- **No wait for a landing in a later step.** A cast pressed one step too early is refused.

<a id="live-cast-timing"></a><a id="release-measurements"></a>
**Measured** (two windows, one computer, median from key to cast on the server): after letting go of the key 38 ms directly, 189 ms with 100 ms each way and 2% loss. The own bar came after 59 and 320 ms. Of 42 delayed casts refused before this rule, 40 then started. Pressing Beam 200 ms after stopping always worked.

## Inputs and late jumps

- The client numbers one input per step. The server uses at most one per step, so sending faster gains nothing.
- **Missing input:** the server repeats the last one, without its jump, for up to 6 steps. Then the unit stands. Every 60 steps it may wait one step or skip one, to keep a small store. More than 15 waiting inputs are dropped, all but the newest two.
- **An acknowledged number does not prove that a jump happened,** since it may have been a guess. So every jump press has its own answer (`JumpResult`): started, refused, coalesced or expired, with the input on which it really ran.
- A jump that arrives late, up to 64 inputs, runs on the next input, with the keys and the facing of its press. Several at once make one jump, and the newest gives the way.
- **A press without an answer goes with every packet** until it has one, or until the server has closed its number, 64 inputs later. Otherwise a press lost in all packets that repeat it leaves both ends apart. This is in Rehearse, which loses packets. The game itself sends one input per packet over TCP, where nothing is lost.
- A press that is remembered until the landing stays open until it has run or is forgotten. Only then does its `JumpResult` leave.
- Losing the window's focus clears held keys and a jump that has not been sampled yet. A sampled one counts.
- <a id="follow-up-to-the-focus-case"></a>On Linux a key held while the window gets focus is ignored until it is let go (the `KeymapNotify` event after `FocusIn`). This relies on XKB's detectable repeat. Without it, repeats cannot be told from new presses.

<a id="change-2-jump-identity"></a>
## The own unit: predict, then put right

The client moves its own unit at once and keeps 660 inputs. A report from the server is used only when the jump answers it depends on have arrived. Then the client starts from the reported body and replays the later inputs.

- Every kept input has its own speed limits and permission to turn. A report through input N gives those for N + 1. An older report never brings back a root that has ended.
- A report that rests on a guess does not cancel a predicted jump. <a id="restoring-the-takeoff-at-17325"></a>A proven later takeoff does, even if the older press is still open.
- <a id="independent-jump-disputes"></a>Each disputed jump is settled by itself. While one is open, a spell that depends on position is sent without predicted action or cooldown.
- **The picture** follows the corrected position: 85% of the difference is left after each step. More than 3 yards are shown at once. When a report first shows a path that the server began, such as a throw or a queued Dash, that limit is raised for it, so the picture glides instead of jumping (`leeway`; test `thrown.d`).
- Death clears predicted jumps and the path. A fall goes on.

Other units are drawn 100 ms in the past, on a straight line between reported positions. Without news they go on for at most 100 ms, and not at all while travelling.

<a id="change-2-review"></a>
**Measured on 25 December 2026** with our own row, 20 times five minutes each: [PLANS §66](../PLANS.md#66-page-movement-that-forgives-and-flows-agreed-on-25-december-2026). **Measured in Rehearse earlier** (five minutes with slows and roots, before travel existed): with 200 ms round trip, 60 ms jitter and 5% loss the largest correction was 1.7 yards; with 300 ms, 150 ms and 15% it was 4.6. On a direct line there were none when nobody interfered.

## Travel

<a id="travel-for-the-feet"></a>
Lunge and Dash move the caster along one straight line that is fixed at launch.

- Needs solid ground (Dash also begins in the air, once until the feet touch the ground), no root, stun or other travel, and a first step that gets somewhere. Otherwise the spell is refused and nothing is paid.
- Distance is turned into steps once: 15 yards at 42 a second are 21 steps and 0.3 yards. This avoids an extra step from rounding.
- It ends at a wall, a ledge, a slope that is too steep or deep water. No sliding along walls. A shortened path still costs the full cooldown. Root, stun and death end it.
- Steering and slows have no effect during travel, and neither do jumps, except out of a path with a `leapSpeed` (Dash, 12 yards a second). Turning does. Travel counts as movement for casts through its last step.
- Fast travel cannot use the walking code, which only tests end points of small steps. `sweep` checks the whole way and the ground under it.
- The feet follow the way the body really went, never the correction of the picture.

**What owner and server agree on.** The owner predicts a legal press at once. A queued launch comes from the server alone. Start and end are reliable messages with a serial. An end stops the owner's path where it is predicted to be; the next full report gives the exact place, because positions of others are packed to 1/32 yard.
<a id="wait-and-easing"></a>
**Wait and easing (ours).** Two columns of `spell_effects`: `travelWaitMs` and `travelStart`. The hold is a second effect of the same spell, with `aura = hold`.

- The melee Lunge waits 9 steps while the tendril reaches out. The path is fixed at the press. A root, a stun or death during the wait ends it, and it counts as movement for casts. The hold is applied at the end of the wait and removed at the landing. It ends no Lunge, Dash or throw that is already under way. A jump is no way out: the body falls straight down.
- After the share u of its steps a path has covered `s·u + (1 − s)·u²` of its way, where s is `travelStart`: 0.5 for the melee (slow, then fast), 1.8 for the caster (fast, then slow), 1 for everything else. The number of steps is the same as without it.
- The low leap is only a picture (`client/view/leap.d`): 1.2 yards for the melee and 0.9 for the caster. The body stays on the ground for all rules.

WoW's client also ties a path to an identity: `Movement.cpp` `OnSpline`, `OnSplineStop`. The emulators' charges can end at an unchecked place or bypass collision, so we did not take their end points.

## Forced movement in existing flight

A throw (Impale, Open Core) uses the same path code. It reserves one place per victim. The first valid hit wins, and later ones do nothing until it is over.

- On the ground it follows the rules of travel. **In the air it replaces only the horizontal movement;** gravity goes on. After landing, the rest of the distance is made on the ground.
- A wall ends the throw, not the fall. A ceiling ends the rise. Deep water ends the throw. If it ends in clear air, the earlier jump's horizontal speed comes back.
- **The collision solver** (`game/movement.d`, `slideAlong`; numbers ours): moves in steps of at most half the body radius, resolves an overlap at most eight times, counts contact within 0.0001 yards and remembers at most four walls. Floor contact holds for the whole path.
- If the collision search cannot decide (16 tries per triangle, ours), the throw ends at the last safe point.

In WoW the client gets a direction and two speeds (`Unit_C.cpp` `OnKnockBack`). Effect 98 on Blast Wave 42945, Thunderstorm 59159 and Typhoon 53227 has misc 100, 300 and 150, in tenths of a yard a second, and base 79, 59 and 69. All three emulators skip rooted victims; only AzerothCore also interrupts casts. Ours moves a set distance without lift and does not interrupt by itself, but the movement breaks a wind-up.

### Forced endpoint contact

At 30 yards a second one step is 0.5 yards. A wall 0.49 or 0.50 yards away ends the throw in the first step, and the victim can act in the next one. With 0.51 the throw is still active after that step. Only a wall that the body moves towards counts. This holds for throws; Lunge and Dash finish a full step normally.

## Open defects

| # | Defect | Evidence | How to try it |
|---|---|---|---|
| 2 | **A queued Dash or a throw is already over when its owner hears of it.** The body jumps to the end; only the picture glides | Dash: from x = 6 to 14 in one step | `thrown.d`, `forceonline.d` |
| 4 | <a id="predicted-beam-bars-before-refusal"></a>**A cast pressed just before landing is refused,** although the own screen already shows ground. The bar may appear and vanish | 8 of 19 refusals drew a false bar, for 19–37 ms directly and 235–383 ms delayed. 7 of the 8 came one step early. The first Beam refusal ever recorded is unexplained | Beam 42–44 steps after a jump |
| 5 | **A body stopped by a wall in the air may choose a new direction,** because no horizontal speed looks like a standing jump | Kept by a test as today's behaviour | `moving.d`, "Baseline" |
| 6 | **The picture can pass through walls.** Smoothing and the line between two reports do not test the map | Both ends free, the middle 0.086 yards inside a corner | `Track.shown` |
| 7 | **The owner cannot foresee the end of a slow or root.** Reports carry the limits, not when they end | 0.06 yards in one traced case | |

### Closed on 25 December 2026

- <a id="owner-interruption-follow-up-to-202100a"></a><a id="first-two-lunge-duels"></a>**1. A stopped Lunge or Dash sprang back under delay.** When a report ends a path that the owner had run too far, the limit of the glide is raised by what was run too far (`Sample.carried`, `correct` in `moving.d`). The body is right at once, as before; the picture glides. Forty runs of each at 100 ms each way and 2% loss, largest step back of the picture:

| | Before | After |
|---|---|---|
| Dash, stopped by Pin | 8.0 yards, median 5.8 | 1.2, median 0.8 |
| Lunge, stopped by Pin | 14.7, median 11.5 | 2.2, median 1.7 |
| Dash that nobody stops, over 1 yard back | 10 of 80 runs, up to 5.7 | none, 0.7 at most |

- <a id="the-running-jump"></a>**3. A late jump lost its direction.** It keeps the keys and the facing of its press (`Body.takeoff`; test `rehearse/test/late.d`). The server takes no place or speed from the owner, only those keys, which it would have taken anyway had they come in time.

## Not checked

- No real network. Loss and delay are simulated, and all runs are on one computer.
- Only one compiler. `CollisionMap.deepest` takes the first of two equally deep triangles, so their order matters.
- The time a server step takes was measured before travel existed: twelve players took a median of about 62 µs, 106 at the 95th percentile (i9-13900K). `sweep` at 6v6 is not measured.
- Bytes per second on the wire were measured before Strain and travel: 1,020 up; 3,780 down for each of twelve players.
- Nobody has judged by hand whether the glide of a throw looks right.

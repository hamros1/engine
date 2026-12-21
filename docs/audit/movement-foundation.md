# Movement foundation

20 December 2026. Base `71f9dc7`, after the tooltip merge. This is the reference for the
[existing prediction contract](audit-14-prediction.md) and later movement proposals.

The only change to running code is the extraction of private `airVelocity` from `fly` in
[game.movement](../../game/source/engine/game/movement.d). The branch, assignments and floating-point
order stay the same. Horizontal input still precedes gravity, displacement, landing and normal
projection. The existing `stepBody` entry point, data, packet layout, animation and combat stay put.
There are no new settings, modes, gameplay constants or exceptions. Everything below concerning a
future action needs its own decision.

## Evidence from WoW

I read the reconstructed 3.3.5a client under `WoW/Source/Object`. Line numbers refer to the local files.

| File and function | What it establishes |
|---|---|
| `MovementShared.cpp` 104 `CMovementShared::CalcCurrentSpeed`, 1188 `StartMove`, 1739 `Jump` | Ordinary speed recalculation treats falling specially. A moving jump can defer a new direction. A standing takeoff can still acquire one. Jump tests restrictions and enters falling. This supplies no steering angle or wall kick. |
| `Movement.cpp` 639 `CMovement_C::RestoreMoveState`, 653 `SaveMoveState` | They preserve movement facts including the anchor, angles, flags, direction, speeds and elapsed fall time. Restoring just feet and facing would lose the continuation. |
| `Movement.cpp` 5186 `ApplyMovement`, 4228 `CollideRequestMove` | Normal and spline motion share an outer update. The request path can test collision facets. Some spline paths bypass ordinary collision, which would violate our cover requirement. |
| `ObjectClient/Unit_C.cpp` 7852 `ChooseMovementAnim`, 4460 `PlayBaseAnimation`, 2261 `PlayFallLandAnimation` | Movement state, speed and phase select and time the base cycle and landing. The clip does not authorize travel. |

These functions describe the client. The fixed-step authority and replay policy are ours.
I also read the local emulator checkouts. They disagree on travel details.

- TrinityCore 3.3.5 `41e42a9` and AzerothCore `ad589e5`, `src/server/game/Handlers/MovementHandler.cpp`,
  `WorldSession::HandleMovementOpcode` and `HandleMovementOpcodes` respectively, check movement reports
  from the client and relay movement. In `Spells/SpellEffects.cpp`, `Spell::EffectCharge` (4242 and
  5149), compare a contact destination with prepared path handling. Trinity's `Movement/MotionMaster.cpp`
  `MoveCharge` (702) can hand motion to a generator or launch a spline.
- CMaNGOS WotLK `3d7766e`, `src/game/MotionGenerators/MovementHandler.cpp` (404), `MotionMaster.cpp`
  `MoveCharge` (548, 561) and `Spells/SpellEffects.cpp` (11264, 11300) also distinguish ordinary reports
  from charge and knockback. Its charge checks freedom to move and can use a target-directed spline
  with an extra unit of height and facing toward the target. These choices do not establish an authoritative wall stop for us.

Use WoW's existing movement rows for ordinary speed, jump and gravity. None of these examples gives
a reason to trust a reported position or adopt a particular charge endpoint. No client or emulator
implementation was copied or translated.

## Intentional behaviour today

1. `client.input.controls` keeps held keys and a pending jump. Online, `ClientState.move` rounds
   facing to wire precision before `Mover.step`. `game.control.moveOf` combines axes in that frame.
   `steer` normalizes the wish, turns if allowed and retains the jump until the step. Offline Studio
   supplies commands directly. Both paths use the same physical step.
2. `server.intent.InputQueue` consumes at most one movement step per tick. It can repeat direction
   without repeating jump for up to six guesses. It also holds, skips or catches up after stalls.
   A late or skipped jump can travel to a newer input. `lastInput` includes guesses. Acknowledging
   a number alone says nothing about whether a particular edge fired.
3. `server.area.Area.advance` groups commands by seat, placing its movement before that seat's
   queued commands. `game.step` increments time, recharges uses and obeys the command list in order.
   An instant can resolve here, at the command-time positions. Then come movement, casts, missiles,
   auras, swings, regeneration, combat and the match result. Rotation of `inTurn` does not reorder
   the command list. Existing movement-sensitive casts can break before completing.
4. `game.space.move` and `game.control.predict` call `stepBody`. Ground movement takes effect this
   tick. Sideways uses forward speed. A facing projection below −0.35 selects backward speed, capped
   by forward speed. The strongest increase and reduction apply, with no speed increase backwards.
   `isMoving` sees unheld intent even against a wall, or any air state. A root or stun suppresses
   horizontal input. Stun also prevents turning. A moving jump carries horizontal speed through a
   later slow. A fresh choice uses current limits. Water checks depth and has its own surface jump.
5. The owner restores a newer snapshot and replays newer numbered inputs. A guess past the local
   head advances numbering. `Mover.shown` carries a picture offset, retaining 85% per step and
   clearing it on death or above three yards. `Track.shown` samples other units 100 ms behind its
   estimate of server time and can extend motion for up to 100 ms. Entry gives a pose and flags,
   rejoin gets a snapshot, death can continue a fall and the final snapshot ends replay.
   A wall can break sight for a cast without removing selection.

## Five baseline cases

These are observations of the old code, repeated unchanged after extraction. The first two have
permanent tests in [moving.d](../../game/test/engine/game/test/moving.d). To keep the other layers
out of the game test package, I ran the remaining cases in a separate local probe using their real
public entry points. Its output, including the first two cases, matched byte for byte.

| Case and reproduction | Result and interpretation |
|---|---|
| Jump east from (−15, 10, 0) in `small_arena`. Keep east for two ticks, then hold north. Restore `ownState` after tick 2. Compare server and owner bodies every step for 60 ticks. | The west wall is at −14.5. After two steps x is −14.833333, z is 0.254466 and both horizontal components are zero. On tick 3 the body gains 7 yd/s north and y becomes 10 + 7/60 while still airborne. Both paths agree through landing. **Existing limitation** of using zero as a proxy for an unchosen direction. |
| From rest, send jump then a movement-sensitive cast in one step at five yards. | **Existing ordering defect relative to the proposal.** Fireball starts then stops. The probe also saw Beam start (2017 ms) then stop without launch. The first height is 7.9555/60 − 19.2911/(2 × 60²) = 0.129912 yd. The request sees no horizontal wish and the body is still grounded. |
| Feed `Controls.handle` Space down then `focusLost` before `take`. Read twice. | **Existing input defect.** Held keys clear, but the pending jump survives. The two samples give true then false. |
| Give `InputQueue` forward 1, take twice, deliver jump 2 twice and left 3, then take twice. | **Intentional late-jump recovery.** Missing 2 is guessed forward and counted. Step 3 gets left and one jump. Step 4 gets left alone. There is no way here to distinguish a late airborne press from a ground jump. |
| Feed `Track.heard` poses (−14.85, 4, 0) at tick 1 and (−14.5, 3.65, 0) at tick 7. Query `shown(t + Track.delay)` and `map.deepest(capsuleAt(...))` for 1, 4 and 7. | **Existing presentation defect.** Both endpoints are free. The middle (−14.675, 3.825, 0) enters the corner by 0.0858455 yd. These are constructed samples on real geometry. The server did not walk through the wall. |

The extraction preserves all five results.

### Follow-up to the focus case

At the foundation commit `eae1f41`, the pending jump survived focus loss. The correction clears
the pending press in `Controls.handle` on `focusLost`. Space up alone still preserves a tap.
After `Controls.take`, the jump belongs to the sampled input. Neither that input nor the
server's recovery of late jumps changes when the window loses focus.

In the 3.3.5a client, `Ui/GameUI.cpp` calls `CGInputControl::OnFocusChange` in
`UIUtil/InputControl.cpp` (1356). It clears direction flags on focus loss and updates the player.
`CMovement_C::OnJumpLocal` in `Object/Movement.cpp` (1060) queues a movement event.
Discarding an unsampled press is our decision for our input model.

Clearing that press alone left a second problem. With keyboard repeat, one held Space produced
three server takeoffs as focus went from the first Studio window to the second and back
(ticks 97, 159 and 224). Each window treated the next repeat as a fresh key down.

On Linux, use the [X11 keyboard state event](https://www.x.org/releases/current/doc/libX11/libX11/libX11.html)
immediately following FocusIn. Ignore repeats of a key held on entry until release. A key
whose press was already delivered still gets its release. Ignore the keymap after pointer
entry. It must not disturb held movement. This applies to every key. The existing
[detectable repeat](https://man.uex.se/3/XkbSetDetectableAutoRepeat) request succeeded and
read back enabled on the desktop and on the private Xvfb display. A server without that
support may send release and press pairs for repeat. We cannot distinguish those from fresh
presses on this path.

I drove two Studio windows with XTest through a local server, in both sets, directly and
with 100 ms each way and 2% simulated loss. The test display repeated at 25 Hz after 250 ms
(test settings, ours). I checked input samples, the server's selected input and actual takeoff.

- Space down or a complete tap before focus loss and before sampling gave zero jumps.
  Changing focus alone gave zero. Holding through both switches gave one jump if sampled
  and zero otherwise. A fresh press after returning gave one, including release while away.
- In each run four deliberate W presses gave four separate movement intervals and four
  presses of 1 gave four Shard launches. The other window had none. Crossing the pointer
  between windows during the hold left movement continuous. New presses immediately after
  focus returned worked.
- Right mouse capture released on focus loss. In both sets the separate two-window checks
  also passed for tooltip exit and re-entry and for clicking sky or enemy on either side of
  FocusIn. All 254 files matched the existing rhythm list exactly.

## Limits before adding movement

### Authority, commands and input

- Offline `Fight` integrates turning by frame and uses the unencoded facing. Online it is per
  simulation step and quantized. Tiny differences matter at an angle threshold or seam. Equal
  starting bodies and identical numbered inputs are the right comparison. Matching key times
  across two windows cannot prove that. The offline path still lacks the in-memory connection.
- `Controls.take` samples direction and consumes a Boolean press. Two presses can collapse,
  and a direction released before the sample is lost. For a directional action, capture direction
  at key-down in the same precision as replay. Decide precedence for multiple edges in a tick.
  Focus loss now clears the unsampled jump. Loss of control and life are separate decisions.
  A held key or key repeat must never synthesize an edge.
- `protocol.MoveInput` supports a sequence. Studio sends one sample per step. The separate Rehearse
  workload that repeats recent samples cannot establish redundancy for Studio. The ordered line
  simulator delays a lost frame for retry. A truly absent number requires a separate queue test.
  Guesses, holds, skips, pauses and large catch-ups break any assumed one-to-one relationship
  between input numbers and world time.
- A future edge needs one identity scoped to connection, match and input. Repeated copies may
  recover it before consumption. Once skipped or guessed, expire an unseen directional action or
  kick. An owner must be able to retire it even when an answer could never have been generated.
  Resolve acceptance or refusal against its own identity when available. Do not reuse `lateJump`
  for either action. Distinguish an airborne press from a new ground jump even across landing.
  Preserve the baseline fighters' ordinary late jump policy.
- Today `requestCast` can reject while casting, or queue for later. A generic cast packet lacks
  movement direction and can arrive separately. Sending both a cast and an input would let the
  same press be charged twice or start with stale direction. Use one numbered action path with
  shared permission, readiness and spending checks. Reject a generic cast that lacks the matching
  authorized intent. A key binding alone must grant no permission.
- Within one unit, a future accepted start has to be known to the same-tick cast check while
  displacement still occurs exactly once in the movement phase. Preserve instant range and sight
  at command time, cast completion and swing timing, including move-compatible instants. A refused
  start must leave unrelated queues intact. Check both actor orders for simultaneous attack and
  control. A later control cannot rewind an earlier hit. A rule giving movement global priority
  over all commands would change combat.
- Two lifecycle risks from inspection deserve isolated tests before changing rules. `die` clears
  direction while a pending jump can still be set. `stepBody` can move a dead body to continue
  falling and has no independent alive check. `Area.leave` clears the player, but does not itself
  clear the body's direction. Check death between command and movement, and disconnect while
  steering. Do not assume the client clearing its own controls stops server travel.

### Geometry and determinism

`collision.d` tests the capsule against cooked triangles. There is no ordinary unit-to-unit blocker
here. Selection, line of sight, camera obstruction and physical contact answer different questions.
`slideAlong` divides a displacement into steps of at most half a radius. At each endpoint it tries
up to eight overlap resolutions, with 0.0001 yd touching tolerance. `deepest` skips gaps below
0.000001 yd and keeps the first equal-depth contact visited. A different triangle order can
therefore choose a different normal. A nearest point near an edge need not give a face normal.

The solver retains four non-floor normals at most. Floor contact is latched during the path.
An unresolved substep restores position and can retain contacts from its failed trial. The lifted
step test may choose a different route. Walking uses horizontal push-out against steep surfaces,
flight projects velocity after displacement. Water is detected at the beginning of a step. None
of those facts establishes the first blocking time, stable support at the final position, or a
contact still present on the next step.

For scale only, the unapproved 8 yd in 0.25 s would be 32 yd/s or 8/15 yd per step. On level
ground that gives four substeps at the current radius. This arithmetic supplies no guarantee
against tunnelling or climbing. Establish a bound or use a shared sweep before fast travel.
Exercise thin faces, seams, ledges, stairs, slopes, ceilings, water, grazing approaches, blocked
exits, inside corners and simultaneous support and wall. A kick would need a deterministic choice
of valid opposing normal, approach evidence before projection and revalidation when still touching.
Never infer contact from a camera ray, last frame's cache or a failed step-up. Test restored
simulation at both sides of contact and on more than one compiler before claiming portability.

### Prediction, observation and animation

`Mover.answer` replays against the latest limits. `predict` advances `lastInput`, while `OwnState.at`
stays at the report. It cannot age an expiring slow, stun or cooldown exactly across that replay.
The snapshot also lacks launch history. Zero velocity can mean standing takeoff, a fall, control or
a wall. Even a small residual horizontal component prevents the fresh choice in `airVelocity`.
Reconstructing permission from that vector would create free speed after a collision.

`MatchView.update` puts smoothed positions into the world used for display and feedback. Keep that
world separate from authority and from the next physical step. Both `Mover.shown` and `Track`
can draw through cover. Remote positions have 1/32 yd precision, medium switches by sample and
extrapolation can outlast actual travel. A short action can start and stop between reports.
Clipping a straight interpolation at a wall still loses the corner. Preserve the authoritative
changes of path and prevent residual visual correction from crossing a solid surface.

Ground velocity can describe requested speed against a wall. Remote velocity comes from successive
display positions, so interpolation and correction can manufacture apparent speed. Base cadence and
foot plants should eventually follow physical displacement with corrections excluded. Keep upper
body actions, hit markers, control and death priority independent. Never replay a footfall, launch
or landing on confirmation, or use clip phase to move the capsule. Leave camera collision, horizon,
selection, facing and orbit independent of travel.

The current `Animator.chooseBase` handles locomotion, airborne motion and landings. In `free` both
turns use idle clip 1, jump starts on 6, continuation and fall share 7, and both landings use 8.
The WoW mapping uses 11 and 12 for turns, 37 and 38 for jumping, 40 for falling and 39 and 187
for landing. The current rows promise no distinct wall plant, low dash
or reversal plant in both sets. Inspect the clips and approve any replacement or fallback before
committing to a pose. No animation or camera change was made.

## What must survive a correction

These are information requirements for future review. The packet layout stays unchanged.

| Information | Authority and owner replay | Reconnect or return to sight |
|---|---|---|
| Physical continuation | Server tick, feet, velocity, facing, ground/air/water, alive, turn and hold limits, speed factors, and any input still needed by the next step | Restore the owner before accepting new local input. Others need public pose and phase only. |
| Air motion | Cause of takeoff, whether a first heading is still available, reference heading, remaining eligibility, consumed press and expiry, revalidated contact | Restore continuing physical facts. Discard old connection input and keep private permissions off observers. |
| Active travel | Accepted action identity, fixed direction or validated path, start and progress, remaining duration, speed policy and termination or replacement | Restore current phase without repeating a start. Recover visible start, turn and end with server times and positions even inside one snapshot gap. |
| Time and decisions | Input watermark plus correlated outcomes, exact control and cooldown boundaries, effective simulation steps through pauses | Reset numbering and local history across connection or match changes. A carried action retains its phase without borrowing a new request. |
| Presentation | Reconcile immediately, smooth only the picture along legal space. Deduplicate cues by authoritative transition. Never replay combat rolls, cooldown spending or damage. | Remove hidden tracks and cues. A fresh visible pose can seed a continuing action without revealing a hidden source. Death and round end must supersede pending travel. |

Use the existing typed protocol and translations if new facts become necessary. Budget owner and
observer bytes independently at 6v6. A changed protocol hash also changes recorded connection
headers and needs explicit comparison review. No such change here.

## How later actions can share the step

Keep ground, air and water as physical conditions. Let a validated effect supply travel to the
same body for the existing step. Dash would capture the numbered direction, Lunge would derive a
path or direction from a legal target and stop distance, and knockback would take an authoritative
impulse from the hit. Forced motion must have an explicit replacement rule so velocities cannot
accidentally add. Each still goes through one displacement and the same contact calculation.
Use its result to stop, slide, land or fall according to the agreed rule. No teleport to an unchecked
endpoint, second cast, Studio controller, per-spell integrator or duplicate cooldown.

Before implementation decide eligibility in data, action binding and HUD, start precedence,
interruption, slow and backward scaling, support loss, target tracking, expiry and collision
responses. Validate combinations on load and check the gameplay restrictions on effect kinds.
Footwork, steering, Dash and a possible later wall jump remain separate play decisions. Neither
the prototype's proposed order nor its tuning changes the approved ability roadmap here.

## Measurements before and after

Same i9-13900K host, DMD 2.114.0, release builds. The routes, seeds and windows are ours.
Probes ran in separate copies. No instrumentation is linked into the delivered game. All timing columns are median / 95th percentile, one run per
case. Small timing differences here are insufficient to claim an improvement or regression.

### Simulation and movement traffic

I used the `Fight` and `Player` harness in `apps/rehearse/test/engine/apps/rehearse/test/world.d`
with the actual content tables, first area and two map starts. The harness supports `perSide`.
I ran one and six per side, alternating the two living weapon builds. Allies share a start.
Each player has its own `ClientState`, decoder and memory connection. Match seed 1, line seed
32 plus account. Loss means `LinkSimulation(100, 0, 2, 100)`, 100 ms each way, no jitter, 2%
simulated loss with a 100 ms retry. This tests an ordered delayed stream.

After 90 setup ticks, run 750 steps with input each tick. For the first 720, face 0 or π by
seat parity, strafe left or right according to the parity of the sum of the step index divided
by 60 and the zero-based player index divided by two (integer quotients). Jump on indices
134, 234, 334, 434, 534 and 634. Use the first 120 steps to warm up, measure the next 600
and drain for 30 with no buttons.

For each step and player I recorded the server body and owner prediction together, before
any drawing correction. Each body contributed ten floats (position, velocity, facing,
direction) and two unsigned integers (medium, pending jump). All eight recordings matched
their own pre-extraction files exactly, **42,000 pairs, 4,032,000 bytes**. This compares
each timeline with its earlier run. Delayed prediction can differ from authority.

**Calculated** framed movement traffic per player, per second at steady state with full visibility

- Upstream, 4 framing bytes + 8 for newest and last snapshot + 1 count + 4 per input
  (flags, facing, pitch). One input at 60 Hz gives 17 × 60 = **1,020 B/s**.
- Downstream, 4 framing + 8 tick and input + 36 self + 1 count + 12 per other mover.
  At 20 Hz, (49 + 12) × 20 = **1,220 B/s** for two and (49 + 132) × 20 =
  **3,620 B/s** for twelve.

**Measured** bytes use outgoing serialized movement input and incoming snapshot body lengths
plus the four-byte frame, divided by ten seconds and player count. They exclude other messages,
transport headers and retransmission traffic. This is application traffic measured at the two
ends of the harness. Each row's byte and correction counts were identical before and after.
The probe counted `Mover.answer` offsets strictly above 0.01 yd before visual smoothing.
[Rehearse](../../apps/rehearse/source/engine/apps/rehearse/play.d#L107) counts offsets strictly
above 0.011 yd. The counts below use the probe's threshold. Both record the maximum independently.
The delayed twelve-player interval received 2,399 snapshots instead of 2,400.

| Set | Players | Link | Measured B/s up / down | Corrections / answers | Maximum yd | Server µs before | Server µs after |
|---|---:|---|---:|---:|---:|---:|---:|
| free | 2 | direct | 1020 / 1220 | 0 / 400 | 0 | 8.00 / 14.80 | 6.70 / 14.30 |
| free | 2 | loss | 1020 / 1220 | 17 / 400 | 3.568186 | 8.55 / 14.50 | 8.70 / 14.70 |
| free | 12 | direct | 1020 / 3620 | 0 / 2400 | 0 | 62.10 / 106.10 | 62.30 / 105.70 |
| free | 12 | loss | 1020 / 3618.49 | 89 / 2399 | 3.568186 | 61.70 / 104.30 | 60.80 / 104.60 |
| wow | 2 | direct | 1020 / 1220 | 0 / 400 | 0 | 6.80 / 12.40 | 6.50 / 12.30 |
| wow | 2 | loss | 1020 / 1220 | 17 / 400 | 3.568186 | 8.10 / 14.20 | 8.15 / 13.90 |
| wow | 12 | direct | 1020 / 3620 | 0 / 2400 | 0 | 60.20 / 99.10 | 59.90 / 98.60 |
| wow | 12 | loss | 1020 / 3618.49 | 88 / 2399 | 3.568186 | 60.00 / 103.30 | 56.85 / 100.90 |

Timing covers `gate.poll`, dispatch, `matches.step` and `gate.flush`. It excludes client work,
rendering and real socket I/O. There were 12 upward ground-to-air transitions for 12 jump presses
or 72 for 72 in each corresponding run. These are aggregate counts, without per-press receipts.
Bodies changed position in 1,200 of 1,200 player steps for two, 7,200 of 7,200 for twelve direct,
and 7,198 of 7,200 for twelve delayed. The peak delayed correction exceeds the existing three-yard
visual snap threshold. This needs attention before faster travel.

### Two rendered clients

Separate local server process, two real Studio windows at 960×540 each in a private Xvfb display,
software GL with three worker threads per client. No twelve-window claim. In `wow` the players
first strafe sideways for 0.96 s and approach for 2.85 s to clear cover. Tab, then Q, E, E, Q
in both windows. Press Space 0.21 s into each leg, release direction after another 0.73 s,
rest for 0.19 s, then repeat. Tab at the end. Frame intervals come from successive Studio
frame timestamps during this route, before recording video. The clients ran together.

| Set | Link | View | Intervals before / after | Before ms | After ms |
|---|---|---|---:|---:|---:|
| free | direct | melee | 325 / 327 | 13.720 / 16.010 | 13.580 / 15.860 |
| free | direct | caster | 333 / 329 | 13.470 / 15.100 | 13.400 / 16.260 |
| free | loss | melee | 327 / 330 | 13.720 / 15.350 | 13.625 / 14.810 |
| free | loss | caster | 320 / 327 | 14.010 / 16.550 | 13.620 / 16.200 |
| wow | direct | melee | 314 / 316 | 13.895 / 16.540 | 13.915 / 16.210 |
| wow | direct | caster | 322 / 322 | 13.730 / 15.630 | 13.800 / 15.520 |
| wow | loss | melee | 301 / 323 | 14.240 / 18.400 | 13.700 / 15.620 |
| wow | loss | caster | 310 / 321 | 14.085 / 17.060 | 13.800 / 16.430 |

I repeated the route for normal-speed recordings, ending with a Beam press. All four before
runs and three after runs returned `done`. The delayed `free` after run returned `moving`.
Repeating that case once on each build returned `done` on both. The real windows were driven
by elapsed time, without an identical server tick for each key. The precise cause of that
single refusal is unverified. Keep it as a landing-boundary observation, separate from the
same-input replay above.

### Reference fights

On both builds `tools/check.sh` ended with `all checks passed`. Both content sets were present.
The original [rhythm list](rhythm.sha256) verified all 254 files before and all 254 after,
including the 214 Rogue and Mage files and the 40 picture and sound streams for Beam, Impale,
Pin, Burst and Lash. No hash, tolerance or reference changed.

## Change 2, jump identity

Preserve the measurements above as the original baseline. The numbered input identifies a sampled
jump. A late press remains eligible across landing. A hold consumes nothing. An ordinary periodic
skip carries the jump. Startup and backlog discards expire known presses. Resolve at most one attempt
per step using the original movement code, including water jumps. No cast ordering or steering change.
See [audit 14](audit-14-prediction.md#jump-reconciliation) for owner replay and [audit 8](audit-8-connection.md)
for delivery. The earlier unidentified Beam refusal remains unresolved.

### Replaying input 235

The [regression](../../apps/rehearse/test/engine/apps/rehearse/test/jumps.d) uses the recorded
position, real collision maps, input numbers and the hold at 238. It schedules delivery separately
from the random link. At step 234 the second player presses jump, then reverses direction on 240.
The server recovers 235 on input 239 at tick 331. The reports for 327 and 330 cover 236 and 238
without resolving 235. Neither erases the provisional jump. Only steps 247–252 are uncertain.
The report for 333 includes the outcome. It covers input 241 and replay ends at 254.

With t in seconds, height is 7.9555 t − 19.2911 t² / 2. At 20 and 16 steps the heights are
1.580106 and 1.435561 yards. The extra horizontal step during the hold adds 7/60 yard.
The measured three-dimensional correction is 0.185753 yard with zero immediate display displacement.
The owner keeps +7 yd/s throughout. The original 3.568186-yard correction reversed that velocity.
The first residual is 0.157890 yard, after the usual 15% decay. At 4.75 yards horizontally,
the two heights straddle the five-yard melee limit. Studio tests both orders along with facing
and sight across a pillar. Button-down picking still uses the rendered frame.

### Protocol comparison

Use the original rhythm manifest and recordings. From the pre-F checkout at 0db10b2 all 254 hashes
match. After F the 246 unaffected files match exactly. For each of eight connection traces,
copy the original into memory and replace only the first eight bytes of both Hello bodies,
hex 21 29 49 c8 7d 2d 5b dc with db 1c db c7 4c 04 53 71. Each resulting SHA-256 equals
the complete new trace's SHA-256. No changed recording, new list, filtering or tolerance.

G repeated the full comparison with the same two substitutions per connection trace and no
other differences. Both commits ran the complete check script including both sets of clips.
The script also lists the already approved reductions in tools/approved.txt relative to origin/main.
Neither commit changes that file.

### Owner trace

Player two on the delayed two-player line. The first column is the recorded step, server tick
is step + 86. Used includes guesses. Report and anchor are incoming and applied server ticks.
The owner stays in air at +7 yd/s on every row. The server stays grounded through 244 and
takes off at 245. The original delivery log and the independently scheduled regression agree.

| Step | Sent | Used | Report | Anchor | Physical Y | Physical Z | Shown Y | Shown Z | Disputed |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 234 | 235 | 229 | – | 312 | -1.633333 | 0.129912 | -1.633333 | 0.129912 | false |
| 235 | 236 | 230 | 315 | 315 | -1.516666 | 0.254466 | -1.516666 | 0.254466 | false |
| 236 | 237 | 231 | – | 315 | -1.400000 | 0.373661 | -1.400000 | 0.373661 | false |
| 237 | 238 | 232 | – | 315 | -1.283333 | 0.487498 | -1.283333 | 0.487498 | false |
| 238 | 239 | 233 | 318 | 318 | -1.166666 | 0.595975 | -1.166666 | 0.595975 | false |
| 239 | 240 | 234 | – | 318 | -1.050000 | 0.699095 | -1.050000 | 0.699095 | false |
| 240 | 241 | 235 | – | 318 | -0.933333 | 0.796855 | -0.933333 | 0.796855 | false |
| 241 | 242 | 236 | 321 | 321 | -0.816666 | 0.889257 | -0.816666 | 0.889257 | false |
| 242 | 243 | 237 | – | 321 | -0.700000 | 0.976300 | -0.700000 | 0.976300 | false |
| 243 | 244 | 238 | – | 321 | -0.583333 | 1.057985 | -0.583333 | 1.057985 | false |
| 244 | 245 | 238 | 324 | 324 | -0.466666 | 1.134311 | -0.466666 | 1.134311 | false |
| 245 | 246 | 239 | – | 324 | -0.350000 | 1.205278 | -0.350000 | 1.205278 | false |
| 246 | 247 | 240 | – | 324 | -0.233333 | 1.270887 | -0.233333 | 1.270887 | false |
| 247 | 248 | 241 | 327 | 324 | -0.116666 | 1.331137 | -0.116666 | 1.331137 | true |
| 248 | 249 | 242 | – | 324 | 0.000000 | 1.386028 | 0.000000 | 1.386028 | true |
| 249 | 250 | 243 | – | 324 | 0.116667 | 1.435561 | 0.116667 | 1.435561 | true |
| 250 | 251 | 244 | 330 | 324 | 0.233334 | 1.479735 | 0.233334 | 1.479735 | true |
| 251 | 252 | 245 | – | 324 | 0.350001 | 1.518550 | 0.350001 | 1.518550 | true |
| 252 | 253 | 246 | – | 324 | 0.466667 | 1.552007 | 0.466667 | 1.552007 | true |
| 253 | 254 | 247 | 333 | 333 | 0.700000 | 1.435561 | 0.583334 | 1.580105 | false |

### Measured movement

Repeat the foundation workload with both sets. Compare all 48 server bytes in each of 42,000
paired records against the original. Every server byte matches in F and G. All 42,000 owner
records also match **between F and G**. Relative to the foundation, 36 owner records differ,
all on the delayed link. In each set the two-player run differs for player 1 at 247–249 and
player 2 at 247–252. At twelve it differs for player 2 at 250–252, player 9 at 550–552 and
player 6 at 691–693. Player 2 keeps the provisional jump. The other three-step shifts follow
different report arrivals. At those first changed steps the old/new applied ticks for players
1, 9 and 6 are 321/327, 630/624 and 765/771 respectively. New downstream packets change
which subsequent packets the same random sequence delays.

Median / 95th percentile / maximum over all delayed owner reports in the ten-second windows
(5,598 before, 5,596 after). Rows restricted to corrections use the probe’s strict >0.01 yd
test, 211 before and 203 after. Residual is measured after each client step, 16,800 samples.
Horizontal velocity is the length of the change in XY velocity at correction. The owner
reversed Y direction eight times at a report before and zero times after.

| Measurement | Before | After |
|---|---:|---:|
| Physical correction, yd | 0 / 0 / 3.568186 | 0 / 0 / 0.700000 |
| Physical, corrections only, yd | 0.116667 / 0.700000 / 3.568186 | 0.116667 / 0.168764 / 0.700000 |
| Immediate displayed movement, yd | 0 / 0 / 0.000000238 | 0 / 0 / 0 |
| Residual smoothing, yd | 0.000159 / 0.071877 / 2.862188 | 0.000149 / 0.071644 / 0.727022 |
| Absolute vertical correction, yd | 0 / 0 / 1.479735 | 0 / 0 / 0.152791 |
| Horizontal velocity change, yd/s | 0 / 0 / 14 | 0 / 0 / 0 |

Calculated extra traffic at six outcomes per player in ten seconds is 20 × 8 + 0.6 × 21 =
172.6 B/s per player downstream, or 345.2 for two and 2,071.2 for twelve. No extra upstream bytes.
The measured inputs were 1,020 B/s per player in every run. Below are measured framed bytes per
second per player for snapshots and outcomes separately. Retry counts are whole simulated link
counts across players, including setup and drain, separate from application traffic. The queue
test feeds 60 full bundles of 12 distinct presses, 720 identities and exactly 720 outcomes after
draining. Repeats add none. There is still only one attempt per consuming step.

Server times cover poll through flush as above. Values are median / 95th percentile in µs.
Before is 0db10b2, after includes presentation. Timing varies with machine load.

| Set | Players | Link | Snapshot B/s | Result B/s | Retries before / after | Corrections / reports | Server before | Server after |
|---|---:|---|---:|---:|---:|---:|---:|---:|
| free | 2 | direct | 1380.00 | 12.60 | 0 / 0 | 0 / 400 | 8.550 / 16.200 | 10.500 / 19.500 |
| free | 2 | loss | 1380.00 | 12.60 | 48 / 48 | 15 / 400 | 9.900 / 18.100 | 9.150 / 16.500 |
| free | 12 | direct | 3780.00 | 12.60 | 0 / 0 | 0 / 2400 | 65.700 / 116.700 | 64.700 / 115.200 |
| free | 12 | loss | 3776.85 | 12.60 | 279 / 281 | 87 / 2398 | 74.600 / 127.800 | 83.900 / 140.800 |
| wow | 2 | direct | 1380.00 | 12.60 | 0 / 0 | 0 / 400 | 9.250 / 16.100 | 7.100 / 14.400 |
| wow | 2 | loss | 1380.00 | 12.60 | 48 / 48 | 15 / 400 | 12.800 / 21.000 | 9.200 / 15.400 |
| wow | 12 | direct | 3780.00 | 12.60 | 0 / 0 | 0 / 2400 | 77.700 / 133.300 | 68.350 / 140.200 |
| wow | 12 | loss | 3776.85 | 12.60 | 279 / 281 | 86 / 2398 | 72.500 / 131.500 | 70.400 / 156.400 |

### Rehearse and presentation

F and G give identical five-minute Rehearse reports, with the original strict >0.011 yd threshold.
All ordered workloads retain their previous maximum corrections. With no hindrances, independent
delivery at 300 ms round trip, 150 ms jitter and 15% loss reduces the maximum from 3.18 to 2.99 yd.
**Some independent-channel cases get worse.** With slows and holds, maximum corrections at
100/20/1%, 200/60/5% and 300/150/15% rise from 1.41, 2.17 and 3.93 to 1.64, 4.55 and 7.20 yd.
In the last case the usable anchor advances from 13749 to 13899 in one correction. Movement
continues while reliable outcomes lag. Applying the new anchor moves Y from 7.944 to 15.141.
The fixed dependency prevents starvation as results arrive, but cannot eliminate a long delay
on the reliable line. The original three-yard display snap still applies. Studio uses one ordered stream.

At 60 frames/s on both sets, the two-window combat recordings show requests 1 and 2 per owner.
Frames count completed local steps at press. The next input is applied on the following simulation step.
All 16 presses had movementUncertain false and immediate predicted feedback. Each answer was done
and the owner saw its launch on that same answer frame.

| Ability | Press, send and feedback | Direct answer and launch | Delayed answer and launch |
|---|---:|---:|---:|
| Slash | 58, 185 | 60, 187 | 71, 199 |
| Shard | 69, 193 | 71, 195 | 82, 210 |

The standing jumps in the real-clip tests play one takeoff and one landing per window per jump.
The free standing landing has no step marker. WoW’s has one and emits one corresponding footstep.
In the delayed replay, player two starts jumpUp on frame 325, the observer on 349. Owner contact
starts landStanding on 378. The observer goes directly to walk on 397 as before. Neither restarts
the takeoff or duplicates a landing sound. The replay uses the recorded packet bodies at their
delivery steps with the original local inputs. A separate late-result test restores the rising part
after local landing, in both delivery orders, and then performs a genuinely separate second jump.

[Frame times for both clients](audit-14-prediction.md#two-rendered-clients-after-jump-reconciliation)
were measured separately from the server and clip recordings.

## Change 2 review

### Controlled runs

Keep the original F/G tables above. The review found two defects in replay and delivery
behind the 7.20 figure. The [queue and replay tests](audit-14-prediction.md#late-inputs-and-steering-slots)
also cover a late input displacing live steering. The queue correction alone leaves all
five diagnostic runs below byte-identical to G, including the server trajectory.

Run Rehearse with seed 1 for 300 seconds, hindrances on, independent channels. The two line
profiles below give round trip and jitter in ms, then loss in percent. Compare the original
at ab102f8, queue only at 62a1241, replay at 45a712e and the revised delivery model.
Retain the original three-step cadence and random streams in every schedule. For the control,
calculate every candidate arrival including retries, but omit empty batches before updating
the ordered arrival time. For the single omission, skip only empty slot 13704 in that same
place. The new Rehearse line matches the control on every delivery and movement step.
All 18,000 server steps per profile stayed identical. The time between actual jumps never
enters the retry calculation.

Maxima are in yards and can occur on different steps. Single counts an individual result or
snapshot correction. Net measures the physical distance across all deliveries on one step.
Frame measures the distance between displayed positions on consecutive steps. The count
uses the unchanged strict 0.011-yard threshold for individual corrections.

| Profile | Replay | Delivery | Count | Single | Net | Frame |
|---|---|---|---:|---:|---:|---:|
| 300/150/15 | G | original | 103 | 7.200664 | 4.438566 | 4.501056 |
| 300/150/15 | G | omit 13704 | 102 | 4.438566 | 4.438566 | 4.501056 |
| 300/150/15 | G | real only | 110 | 4.563993 | 4.563993 | 4.631114 |
| 300/150/15 | corrected | original | 99 | 3.928724 | 3.928724 | 3.917925 |
| 300/150/15 | corrected | omit 13704 | 99 | 3.928724 | 3.928724 | 3.917925 |
| 300/150/15 | corrected | real only | 109 | 4.563993 | 4.563993 | 4.631114 |
| 200/60/5 | G | original or real only | 57 | 4.553876 | 2.196642 | 1.110455 |
| 200/60/5 | corrected | original or real only | 58 | 1.711344 | 1.711344 | 0.318636 |

### Step 13910

The empty slot at 13704 lost three times. Its initial 228672.7 ms plus waits of 450, 900
and 1800 ms held results 231–234 until 231822.7 ms. Input 13781 should move after the
root ends at tick 13800. The server takes off on 13787. The owner learns the release at
step 13814. In G, restoring tick 13749 on receipt of 231 ignored that newer evidence,
erasing both 13787 and 13863. Corrections of 6.653857 and 7.200664 on the same step
left 0.547132 net and 0.628036 frame movement. With the restriction fix alone the first
correction is 0.547132, all remaining deliveries move the body zero and the frame moves
0.140087. With real batches only, results arrive on 13756, 13817, 13822 and 13895.
Step 13910 then needs no correction. The largest single and net correction in steps
13740–13915 is 1.932643 at 13817. The largest frame movement is 0.288081 at 13818.

### Step 8581 at 5% loss

Real result 140 lost twice and held 141. Snapshot 8520, received at 8527, reports a root
through input 8509. G replayed from 8517 without that root and even took off on 8577.
The two physical corrections were 3.462070 and 4.553876. Now they are 1.052010 and
0.058445. Net displacement remains 1.110455 but the displayed position stays still on
that step. The root was already active during movement on 8509. Its first report tells
us only to apply it after 8509. That one step at 3.506695 yd/s explains the residual
0.058445. Do not backdate the root. The new peak at 17408 follows the first report of
release at tick 17400 through 17388, with 20 inputs to replay. It moves the displayed
position less than 0.000001 yard immediately. Frame movement peaks on 17409.

### Step 17327 at 15% loss

All four eight-input packets ending at 17246, 17248, 17250 and 17252 were lost. The
server guesses 17246 at tick 17265 without jumping. The owner learns of the mismatch
at 17282 but finality is only 17244. The press could still be recovered across a landing.
The owner is descending at input 17292, while the server is grounded and starts 17292 at
tick 17310. It refuses 17293. The provisional flight lands at local input 17295.

One delay deserves separate review. At 17325 result 287 and snapshot 17310 already
identify the new takeoff. The replay guard rejects that report because the local sample
at 17292 still belongs to unresolved 17246. Snapshot 17313 reaches input 17295, outside
that provisional flight, and becomes usable with result 288 at 17327. Physical and net
correction are 4.563993, immediate display displacement 4.563998 and frame movement
4.631114. Finality for the missing press arrives at 17344. Under the original delivery
schedule the two results arrived later at 17360, when the trajectories were closer.

The missing input and differing takeoffs explain the divergence. The two extra steps
after 17325 are a separate consequence of the guard. Investigate accepting a covering
report for a distinct, proven later takeoff without retiring the earlier unresolved press.
This is a proposal only. No earlier correction magnitude is assumed.

Without hindrances the 15% run also increases from 2.99 to 3.695047 yards. At 7000
result 117 identifies a recovered jump from 6961 on 6963. The original press was running,
but the server took off with no direction. The two paths acquired different horizontal
velocities, about 93 degrees apart once both were moving. This is a limitation of
recovering the jump with the later input. Investigate preserving original jump direction
separately before air steering. No steering or smoothing change.

## Restoring the takeoff at 17325

The [owner rule](audit-14-prediction.md#a-later-takeoff-during-a-provisional-flight) now
uses the actual execution input from a covered start. At step 17325, result 287 identifies
press 17292 executed on 17292 at tick 17310. Its snapshot incorporates serial 287, but
finality is still only 17244. The local sample at 17292 belongs to provisional flight 17246.
The later execution proves that continuation wrong. Restore tick 17310, record the new
identity at the anchor and replay 17293–17325. There are 34 airborne steps including
takeoff. At 60 Hz the height is 1.410823 yards and vertical speed is −2.976123 yd/s.
Input 17246 stays open until the report at 17344. Its superseded prediction no longer
delays an ordinary attack. An independent dispute still prevents predicting the attack.

The [replay tests](../../apps/rehearse/test/engine/apps/rehearse/test/takeoff.d) include both
delivery orders, a newer tick through 17292, a missing takeoff report, incomplete evidence
and reversed press order. A shorter interval between presses also exercises both possible
late recoveries inside the server window. The queue guesses 2, starts 6, then either refuses
2 at 8 or starts 2 at 57 after landing. When both results are covered together, the last
execution owns the continuation. A report that first covers an already landed flight
leaves the owner grounded. [Studio](../../apps/studio/test/engine/apps/studio/test/jumps.d)
counts actual motion transitions, landing markers and audio cues in both sets. It also checks
the Slash request at the gate and the predicted cooldown before another local input.

### Same schedules as 573e4d4

All six five-minute profiles use the saved inputs and delivery order. The server steps,
input packets, delivered results and snapshots match the recorded schedules. As above, all
three columns are maxima in yards. Single measures each delivery, net the physical change
across a whole read, frame the distance between displayed positions. The queue, threshold,
smoothing and simulation are unchanged.

| Delivery with hindrances | Revision | Single | Net | Frame |
|---|---|---:|---:|---:|
| 15% real outcomes | 573e4d4 | 4.563993 | 4.563993 | 4.631114 |
| 15% real outcomes | corrected | 4.638548 | 4.638548 | 4.705165 |
| 15% original or omit only 13704 | 573e4d4 | 3.928724 | 3.928724 | 3.917925 |
| 15% original or omit only 13704 | corrected | 3.868452 | 3.928724 | 3.857946 |
| 5% original or real outcomes | both | 1.711344 | 1.711344 | 0.318636 |

With real outcomes the maximum moves from 17327 to 17325. Before the fix step 17325
had zero correction and 0.070004 frame movement. Now the earlier correction is larger.
It exceeds the existing three-yard snap limit. Immediate display displacement is 4.638555
yards. Movement between frames includes the local step as well. At 17327 result 288
refuses 17293, with zero further correction and 0.079835 frame movement. On the original
schedule both results arrive at 17360. The consecutive individual corrections are
3.868452 and 0.062365 yards, with the same net movement as before.

Separately, without hindrances at 15% loss, the running jump recovered without direction
at 7000 still measures 3.695047 single and net, 3.677939 frame. No steering change.

## Independent jump disputes

The owner predicted takeoffs at 1 and 51. The server guessed both inputs and reported
ground. Its first result confirms a takeoff at 54, displacing flight 51. The original
test then went directly to finality at 65. In `c5e552e`, inserting a newer tick through
54 or a report through 55 cleared the dispute at 1 because the confirmed flight no
longer blocked restoration. Omitting the first report through 54 left that dispute
open for exactly the same body, serial and finality.

[Studio](../../apps/studio/test/engine/apps/studio/test/jumps.d) runs 14 sequences
in both result orders and both sets. Each uses a fresh client, compares the physical
body with the server and checks flight 54 before pressing Slash. The gate receives
one request for the selected enemy in every case. The predicted global cooldown is
zero while disputed and 1,000 ms when resolved. Repeating a report, holding an input
or skipping the first covering report makes no difference. [Rehearse](../../apps/rehearse/test/engine/apps/rehearse/test/takeoff.d)
also checks every input from 55 through 64. Finality through 50 at input 65 resolves
1 while 51 is still eligible. In the late refusal case the owner waits for the
snapshot covering serial 2 at input 56.

The 42,000 server and owner records and the six controlled profiles matched `c5e552e`
byte for byte. The [protocol comparison](#protocol-comparison) used the same 254 files.
The separate running jump at step 7000 remains 3.695047 yards.

## Change 3 cast admission

The reconstructed 3.3.5a client checks movement before sending a cast.
`Magic/MagicClient/Spell_C.cpp` 8447, `Spell_C_CastSpell`, calls
`Object/ObjectClient/Unit_C.cpp` 16105, `CGUnit_C::CheckAndReportSpellInhibitFlags`.
For ordinary targeted wind-ups the movement interrupt flag, movement including falling
and cast time matter. Turning alone does not count. In `Object/Movement.cpp`,
`UpdatePlayerMovement` 4855 sends the jump event after `Jump` succeeds and
`FallDown` 3589 calls `StopFalling` on landing.

In their respective `Spell.cpp` files, TrinityCore 41e42a9 checks movement in
`Spell::prepare` 3221 via `CheckMovement` 6434 and again in `update` 3893.
AzerothCore ad589e5 checks preparation at 3754 and interruption at 4621.
CMaNGOS 3d7766e saves the initial position in `SpellStart` 3425 and compares
coordinates in `update` 4158. I did not establish the same ordinary refusal in
its preparation path. None establishes Blizzard's within-tick ordering.

Our [ordering](../../GAMEPLAY.md#4-a-cast-step-by-step) uses the command index,
including for commands without request numbers. Looking ahead at a jump changes
neither steering nor facing. Both passes reject a nonfinite direction or facing.
Check the current root and water depth at the request. Lash can interrupt Beam
in command order if a grounded caster is rooted. If damage then breaks the root
and the body takes off, movement stops any surviving bar. A request still waiting
for landing has no bar for Lash to interrupt. An instant can claim the global
cooldown before a waiting request. Only the normal spell queue can carry over.
A newer queue entry keeps its precedence even if Escape subsequently removes it.
The area answers a cancelled or displaced open request once through `answerTheRest`.
A later launch does not answer an already started request again. Failure on the
final target check still has its own existing error notification.

With a ceiling 0.05 yards above the head the first step rises 0.05 instead of
0.129912. The floor check sees positive vertical speed before projection onto
the ceiling zeroes it. The medium stays air. At rest against that ceiling the
fall takes five more steps. With the current gravity both initial jump speeds
remain positive at the floor check. The independent cast test supplies the
takeoff fact directly to test its precedence over a grounded medium.
The arena pool permits a jump at 1.6 yards depth and prevents it at 2.7.
Neither the movement numbers nor the collision calculation changed.

The [game tests](../../game/test/engine/game/test/admission.d) cover landing,
collision, active casts and queue priority. The [area tests](../../server/test/engine/server/test/admission.d)
read the owner and observer messages. [Studio tests](../../apps/studio/test/engine/apps/studio/test/admission.d)
exercise the living weapon rows and their actual cast bonuses.

### Live cast timing

Two real Studio processes and the server on loopback, both content sets. The delayed
runs used 100 ms each way and 2% simulated loss. A separate probe timed the key
relative to server takeoff, without changing input delivery or the simulation.
The table selects a press that reached the actual landing tick in each run.
Each began casting on that tick. No request waited for a future movement sample.

| Set and link | Takeoff | Landing, request and answer | Submission ms | Server answer ms | Owner ms | Observer ms |
|---|---:|---:|---:|---:|---:|---:|
| free direct | 286 | 335 | 0.019 | 10.371 | 0.100 | 25.437 |
| free delayed | 567 | 616 | 0.022 | 122.426 | 0.150 | 233.397 |
| wow direct | 477 | 526 | 0.025 | 15.855 | 0.234 | 34.519 |
| wow delayed | 397 | 446 | 0.022 | 119.994 | 0.148 | 236.756 |

Times are individual observations on the same monotonic clock. Starting just
after the client's press check, they mark enqueueing the request, issuing the
answer on the server and the first call to draw with the respective cast state.
They exclude the input device, frame presentation and monitor. All four live
owners already predicted ground. The [direct in-memory test](audit-14-prediction.md#change-3-predicting-a-cast-near-takeoff-and-landing)
also exercises a descending owner who waits for the server to start the bar.

### Predicted Beam bars before refusal

Of the 19 requests refused as `moving` across the two live sweeps, 11 still
showed air locally and drew no bar. In the other eight the owner already
predicted ground and drew Beam before the server refused it. Seven requests
arrived one tick early, one arrived seven ticks early. The observer drew no
Beam bar for any of the eight. Request numbers are local to each run.

| Sweep | Set and link | Request | Server refusal tick | Landing tick | Owner draws with Beam | Owner bar ms |
|---|---|---:|---:|---:|---:|---:|
| live-exact | free direct | 1 | 157 | 158 | 1 | 19.465 |
| live-exact | free direct | 2 | 245 | 246 | 1 | 20.117 |
| live-exact | wow direct | 1 | 434 | 435 | 1 | 37.285 |
| live-landing | free delayed | 4 | 439 | 440 | 11 | 234.815 |
| live-exact | free delayed | 1 | 179 | 180 | 10 | 247.856 |
| live-exact | free delayed | 3 | 396 | 397 | 13 | 245.430 |
| live-landing | wow delayed | 3 | 614 | 621 | 15 | 245.037 |
| live-landing | wow delayed | 4 | 709 | 710 | 11 | 382.932 |

In the saved `window-records.zip`, match Bo's `TRY` and `SUBMIT` to the server's
`REQUEST` and `ANSWER` by run and request. Find first ground after takeoff in
`END`. Subtract the first owner `DRAW` with Beam from the first subsequent draw
without it, using the original nanoseconds. Check Alva's target cast over the
same trial. These intervals measure draw state. In the longest case the server
answered 121.395 ms after the press check, but the first clear draw was at
383.075 ms. The interval includes delivery and frame scheduling.

Change 4 must investigate all eight alongside the successful landing ticks
and the 11 early requests without bars. Measure the cost to legitimate casts
of avoiding those 19–37 ms direct and 235–383 ms delayed false starts.
The original uninstrumented Beam recording remains unresolved.

### Offline and comparison checks

An offline Studio probe loaded the two real bodies in each set and pressed Beam
at four points in a standing jump. With takeoff on step 1, the HUD showed no
bar for a press on 1 or 49 and showed Beam for a press on 50 or 51.

The full Rehearse report matched `e4ac02a` byte for byte. So did all 42,000
paired movement records and the controlled delivery profiles. The 254 comparisons
passed the [existing Hello procedure](#protocol-comparison). No replacement
reference files, field exclusions or tolerances were used.

## Change 4, section 1. Releasing movement between samples

WoW's `CGUnit_C::CheckAndReportSpellInhibitFlags` in `Unit_C.cpp` checks
movement for `Spell_C_CastSpell` in `Spell_C.cpp`. Our input sampling can
leave that check one sample behind a key release. In the controlled stop case
the player runs for 12 samples, releases W and presses Beam before the next
sample. Previously all 48 presses failed locally.

Our client keeps the last sample's effective travel and whether a real key
or mouse button release has since ended all directional input. Opposing
keys, a remaining travel binding and focus loss cannot establish that edge.
The next sample, renewed travel input or focus loss clears it. Casting reads
the edge without taking an input or consuming a pending jump.

Only a grounded first failure of moving with that edge and no pending jump
gets the extra permission to submit. Earlier failures keep their priority.
The usual uncertain request gives immediate button and press feedback and
retains its own cancellation identity. The cast, resources and timers await
the server. The server may still see movement and refuse, including when
the stopped sample has arrived but has yet to run. No retry or server wait.
This decision leaves landing and cross-step association open.

### Release measurements

Studio Pair used both sets, seeds 31 and 32, and 12 offsets spaced 17 ticks
apart on each link. The released input and Beam press were consecutive
events before the next sample. Per content set, 12 direct requests started
at +2 ticks and launched at +124. Both views first showed the cast at +2.
With 100 ms each way and 2% simulated loss, 12 reached the server at +7 or
+8 while moving. No starts or bars. The owner received eight refusals at +13,
two at +14 and two at +15 (median 217 ms, maximum 250 ms at 60 Hz).
All 48 submissions matched the isolated send experiment exactly. The other
480 cases and 80 ordering scenarios matched the earlier investigation byte
for byte. Pair uses dummy presentation clips for the wow timing fixture.

A separate live check used a server and two Studio windows with the real
content in each set. X11 delivered W-up and Beam in one batch after a run.
All eight uncancelled presses submitted once. The server refused six direct and two
delayed requests for movement. The first stationary server step followed
the decision by one to four ticks. For example, in free the client had input
128 when it pressed. The server used 126 on tick 128 and stopped on input
129 at tick 131. Pair's direct schedule happened to process both together.
A direct connection alone does not ensure this ordering.

From key handling to the owner's answer, the six direct intervals were
13.9–20.5 ms. Delayed intervals were 240.6 ms in free and 309.4 ms in wow.
The client queued the press cue within 0.27 ms. Neither window drew
a cast bar. In four more runs Escape sent one cancellation per request. One
direct request started and stopped in the same step, three were refused
and none launched. In four separate controls with a 200 ms pause before
the key (ours, harness only), all started and launched. The owner drew
the predicted bar within 0.3 ms. These are instrumented event and draw
times on one host. They exclude monitor and speaker latency.

The 29 earlier live cases, eight early bars and original unresolved Beam
recording remain separate. This change cannot settle the order in which
the server consumes a stop and receives a spell.

## Grounded stop admission

Change 4 section 2, ours. Reference 47f3a16. The client and emulator movement
checks described under Change 3 still apply. The input association and ordering
below are specific to our separately delivered movement and commands.

### What can be established

The client sends immediately. On release the last actual local sample N is
still moving. On the first sampled stop N is neutral. The server checks its
own numbered inputs after the poll, including packets delivered after CastSpell.
A peer can identify an existing buffered transition. Physical key order cannot
be established from these channels. Ordinary legal actions always run normally.
An absent, forged or stale hint never changes their admission.

For a new wait the current take must be real movement on the ground. Every
input from there through the last moving sample must be present and travelling.
A moving N admits only neutral N+1, which may still be missing. A neutral N
requires the moving N−1. Opposing directions are not a neutral release. An
already consumed stop gives no wait. A server hold repeats the cursor and
consumes nothing. A guess, skip, jump (including recovery), departure from the
ground or wrong successor invalidates the association. Retransmission cannot
restore it. There is no new time window. The existing input buffer bounds
the suffix and only one additional successor may be outstanding.

### Who owns the choice

Only a request reaching the movement failure and passing the remaining cost
and combo checks can wait. No bar, timer or resource is reserved on the server.
An ordinary queue entry excludes a wait. Each actor steers and processes
fresh commands before resolving the surviving old request in that actor's
slot, before the next actor. A legal instant, a wind-up, another eligible
wait or an accepted ordinary queue reservation displaces the unstarted
choice permanently. Immediate rejection leaves it intact. On the stop tick
Shard can therefore launch before Beam starts. After start the ordinary
active-cast rules apply. Lash ordered before the start finds nothing to
interrupt. Ordered after it, Lash can interrupt the new cast.

Queue reservation can precede range validation. In the regression with Pin
ready at 1503, the queue reserves at 1501. At 34 yards Pin then fails and
at 33 it passes (30 + twice 1.5). Beam reaches 38. Neither a later failure
nor cancellation revives Beam. A matching Escape removes the named wait.
A decision carries the incoming request number, so expiry cannot clear a
fresh wait. The surviving stop rechecks the original target, costs, cooldowns,
current cast time and other ordinary requirements once. A failed check ends
the request without queueing it. Each request gets one initial answer. The
existing separate failure at completion still applies. Death, match end and
loss of the connection discard pending stops. Reconnect starts a new identity
space. This retains the ordered AreaReady dependency from Change 2.

### Controlled measurements

Same Pair seeds 31/32, both sets, direct and 100 ms each way with 2% loss.
The 48 releases and 48 first stopped samples are separate. Direct starts
remain at +2 and the owner bar starts at +2 on release or immediately on a
sampled stop. Of 42 delayed movement refusals, 22 releases and 18 sampled
stops now launch. In both sets at offset 1 the last moving input was 57.
The server guessed 58 at +8, and received it at +9. The one refusal arrived
at +15, two steps later than before. No bar started. All 486 other unchanged
rows of the 528, including the 432 outside stops, and 80 ordering scenarios
match the reference exactly. This includes the unresolved landing cases.

Recovered starts only, in 60 Hz steps from press. Ranges include both sets.

| Press | Server start | Extra steps after receipt | Owner bar | Observer bar | Owner answer delay vs refusal |
| --- | ---: | ---: | ---: | ---: | ---: |
| Release | 8–10 | 1–3 | 14–17 | 14–21 | 1–4 |
| First stopped sample | 8–9 | 1–2 | 0 | 14–20 | 1–3 |

The wind-up still lasts 122 steps from server start. From first observer
bar to server launch there were 111–116 steps, before allowing for delivery
of an interrupt. No elapsed wait is credited to the cast.

### Live measurements

Two Studio windows and a server on one host, private X11 display, both sets.
Instrumented the key, submission, request, simulation, answer and first draw
in a disposable copy. The draw times exclude monitor latency. Each cell below
is the median milliseconds from key-down for four releases, two per set.

| Link | Server start | Owner bar | Observer bar |
| --- | ---: | ---: | ---: |
| Direct | 37.6 | 58.6 | 49.3 |
| 100 ms each way, 2% loss | 188.9 | 320.1 | 322.7 |

All eight submitted in the key handler and launched. The server waited 1–2
steps direct and 3–5 delayed. The four settled controls (200 ms after release,
harness only) started at receipt and launched. All four matching Escapes
dropped the wait with no bar or launch. These are fresh runs. The eight
historical refusals lack input provenance and remain separate observations.

### Exact comparison

Preserved the original recordings and rhythm.sha256. From the 27 old wire
layouts, independently computed FNV-1a over the original gate text and then
over the same text with only stopInput:uint; appended to CastSpell. The
Hello prefixes in little-endian decimal bytes are 219 28 219 199 76 4 83 113
and 48 60 180 165 117 238 110 98. Verified the old eight traces against
the original hashes and the 47f3a16 recordings. Derived expected SHA-256
values from those old bytes before changing the schema. Each trace changes
only two Hello prefixes and gains four zero bytes per ordinary CastSpell
(34 casts in total). Compared complete new files against those hashes.
No recorder change, ignored fields, tolerance or replacement baseline.

## Travel for the feet

Take the owner's endpoints immediately around the fresh prediction after receiving corrections.
Replay and the offset in `shown` contribute nothing. Offline, consume the displayed part of each
step in order, including the remainder of the previous step. For each observer interval, evaluate
both ends against the current Track. Split at samples, medium changes and the extrapolation cap.
Late information can move the displayed body but never rewinds the consumed time. A gap after
a stall starts a new interval. A sparse pair of poses cannot reveal a path around a corner,
a reversal inside that pair or the exact distance travelled. No server counter is sent.

### Grounded travel in part 4

Each move fixes its direction once. Convert yards to fractional simulation ticks once using
the configured speed. Subtracting 0.7 yards repeatedly in float leaves a positive remainder
after ten steps of a seven-yard move. Subtracting whole ticks preserves the terminal step
and a real fractional step. Movement uses the same sweep on admission and replay.

A covered grounded start supersedes only the local flight at the execution boundary.
Keep other disputed presses, the late window, coalescing, actual jump outcomes and finality.
A recovered jump during travel is consumed and refused. After travel it can still take off
if it first becomes eligible then. A repeated last input is ordered by server tick.
No landing association or change to the running jump limitation.

#### First two Lunge duels

**Before the owner stop fix, `202100a`, 21 December 2026.** The table below records
the original playtest build. See the [follow-up](#owner-interruption-follow-up-to-202100a)
for the current direct and delayed results.

Studio pairs, 60 pictures/s, two actual server seats on memory links. Direct and
100 ms each way with 2% simulated loss, seeds 31 and 32. In both sets a press at
step 62 first moved the owner at 62, the server at 63 or 68 and the other view
at 69 or 80 respectively. Both Lunges from 10 yards left 16.5 yards between the
players. A target running away from 25 yards was 5.467 yards away when melee stopped
direct and 5.117 delayed. The delayed target's first server movement came three
ticks later than the launch. Both distances exceed five yards. A caster running
into a wall stopped at x = 21.667 on the court and 39.667 in the other arena.

Pin exposed the cost of predicting fast travel. The owner started at x = −9
and the server stopped at −4.1 after seven steps. The following are observations
in both sets, in yards. Physical correction is the largest individual restore.
The last column measures the largest backwards change between rendered frames.

| Link | Server stopped | Owner received end | Snapshot applied | Physical | Displayed reversal |
| --- | ---: | ---: | ---: | ---: | ---: |
| Direct | 70 | 70 | 72 | 2.100 | 0.315 |
| Delayed | 75 | 81 | 81 | 9.100 | 8.836 |

On the delayed link the owner was already six ticks ahead at launch. At 75
a snapshot still showing travel produced a separate +0.7 replay adjustment.
The fresh step added another +0.7. The physical x went from 0.1 to 1.5 and
displayed x to 0.905. This first recording captured positions and byte counts.
The follow-up traced individual input numbers. At 80 physical x
was 5 and displayed x was 4.736. At 81 both went to −4.1. The existing
three-yard snap threshold discarded the offset. The owner received no earlier
stop in this run. Waiting for the snapshot added zero ticks here.

The reliable end already carried a packed public pose with the `held` and
`mayTurn` flags. It lacked a consumed input number and a full precision owner
position. In `202100a` observers updated Track, but the owner recorded the tick
without stopping its predicted path. Direct, the owner advanced twice after
receiving the end. If the snapshot was missing, prediction could continue to
the local endpoint or until a usable report arrived.

#### Owner interruption follow-up to 202100a

**Owner stop fix, `e951ef1`, 21 December 2026.** Repeating the original build's
Studio schedules with numbered inputs reproduced every recorded position and
traffic count in both sets before the fix.

The owner now stops the matching path at its predicted position on receipt.
When the end is newer than the latest snapshot, its `held` and `mayTurn` flags
govern movement and facing. Replay respects the boundary between inputs already
sampled at receipt and later controls. A covering snapshot supplies the precise
position. The wire format and smoothing are unchanged.

On the direct link, the owner retains x = −3.4 on
steps 70 and 71 and restores the precise −4.1 on 72. Its largest single restore
drops from 2.1 to 0.7 yards and the largest backwards picture change from 0.315
to 0.105. No position from the remote packing format enters owner physics.
See [how the owner applies an end](audit-14-prediction.md#a-reliable-end-before-the-owner-snapshot).

The delayed link has a different cause.

| Picture | Authoritative movement | Owner movement |
| --- | --- | --- |
| 62 | Input 49 | Starts request 1 on sample 56 |
| 68 | Starts request 1 on input 55 | Already on 62, six steps ahead |
| 69 | Guesses 56, second travel step | Samples 63 |
| 73 | Holds input 59 again, travel advances | Last pre-launch report still places the local start on 56 |
| 74 | Guesses 60 and reaches −4.1 | Receives start through 55, samples 68 and reaches 0.1 |
| 75 | Guesses 61. Pin ends travel before movement | Restores tick 69 through 56, replays 57–68 and samples 69 |
| 78 | Guesses 64 | Restores tick 72 through 59, replays 60–71 and samples 72 |
| 80 | Input 66, still stunned | Sample 74, physical x = 5, shown x = 4.73599 |
| 81 | Input 67 | End and snapshot 75 through 61 arrive together. Replays 62–74 held, samples 75 |

At 75 the snapshot includes two steps instead of the one taken locally through
56. The twelve later samples advance from −7.6 to 0.8. The fresh sample adds
0.7 to reach 1.5. Request 1 never launches twice. The server's hold at 73
comes after both active snapshot ticks used here. It cannot explain the earlier
one-step difference. Skipping a replayed input to compensate would also skip
steering or a jump and would change how the authoritative path competes with
later actions. Choosing another time base for travel would need a separate design.

The delayed correction remains 9.1 yards physically and 8.836 displayed. Of
the physical amount, six steps were the initial lead, six came before end
evidence reached the owner and one was the realignment above. The client
has no earlier stop to act upon in this run. No change to lead, timing,
collision, casting or smoothing.

## Forced movement in existing flight

Simulation contract, ours. In the 3.3.5a client, ObjectClient/Unit_C.cpp
CGUnit_C::OnKnockBack and OnKnockBackLocal receive a direction and two speeds.
Movement.cpp CMovement_C::OnLaunchLocal and Launch can start falling and defer a root.
That handles an incoming launch. It does not decide which victims the server accepts.

Spell.dbc effect 98 on Blast Wave 42945, Thunderstorm 59159 and Typhoon 53227 has
misc 100, 300 and 150 and base 79, 59 and 69 with die sides 1. In SpellEffects.cpp,
EffectKnockBack in TrinityCore 41e42a9, AzerothCore ad589e5 and CMaNGOS 3d7766e
uses tenths for horizontal and vertical speeds and excludes rooted victims. AzerothCore
explicitly interrupts non-melee casting here. The other two handlers do not. In Unit.cpp
the servers distinguish the controlling client from server movement. Slam 47475 and
50783 have no such effect. Our impact moves a set distance without adding lift.

On a forced step in air, keep the same vertical chord as fly, using the average of
before and after gravity with the same terminal speed. Sweep the combined chord
through Near using fromTriangle and a separating plane. Ours, up to 16 advances per
triangle, two passes to collect ties within the existing sweep precision. If progress
cannot be proved stop forcing at the last safe point. A side blocks even on a floor tie.
A descending walkable contact requires support under the bottom ball. Use only remaining
horizontal time in the grounded sweep. At a wall consume the remaining vertical chord,
including a possible landing. A ceiling removes upward speed and leaves only the
remaining time for gravity. Clear blocked run velocity. Only clean expiry in air can
retain unobstructed ordinary momentum. Water ends the force at entry to swimming depth.

Example at 60 Hz with the baseline jump. After step 49 height is 0.06394568,
vertical speed −7.798898. Step 50 would end at −8.120417 yd/s and descend 0.132661 yd.
The floor meets the chord at 0.482023 of the step. At 30 yd/s use 0.241012 yd in
air and 0.258988 yd on support. A wall with 0.125 yd clearance stops the shove
before landing. A wall at 0.4 stops it after. Both should finish grounded.

### Forced endpoint contact

At 30 yd/s a full step covers 0.50 yd. With 0.49 or 0.50 yd to a wall the
victim reaches it on the first step after impact and can act on the following
step. With 0.51 yd room that first step must leave the path active. Count a
blocking endpoint only when the capsule is closing against a non-walkable
surface within the existing sweep precision. Carry the rule across a landing
on the same step. Keep aerial gravity, voluntary travel and ordinary sliding
unchanged. This is our forced movement contract.

One sweep for all supported travel returns the achieved point, whether it
reached the horizontal goal and whether a closing contact was confirmed
there. A truncated path also retains the last supported point. The motion
caller decides whether a full step against a wall ends travel immediately.

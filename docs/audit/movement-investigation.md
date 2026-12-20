# Movement investigation · Four reproduced cases

20 December 2026 · **Evidence only.** Sections 1–4 describe the original build.
See the [subsequent branch work](#what-changed-on-the-movement-branch) and the
[running jump review](#the-running-jump-at-step-7000) before treating them as current.

The coder instrumented a separate copy of `codex/movement-foundation` at `eae1f41`.
This note records the results and the checks against the supplied traces and source.
The diagnostic programs and raw files in `Movement-investigation.zip` are outside the repository.
The [earlier prediction audit](audit-14-prediction.md) covers the underlying design.
The [movement sketches](audit-23-ninja-movement.md) are separate research.

## 1. The owner temporarily loses a jump during replay

The server can consume an input number before receiving the buttons for it.
[InputQueue](../../server/source/engine/server/intent.d) guesses the direction without
a jump. If the real jump arrives late it puts that press on a later input.
[Mover.answer](../../client/source/engine/client/predict/moving.d) discards local inputs
through the acknowledged number. The owner has no record of the reassignment.

Player two in `Player-two.csv` and `Player-two-events.txt` illustrates the failure.
Steps start at zero, input numbers at one. Server ticks include setup. The delayed link
had 100 ms each way, no jitter, 2% simulated loss and an ordered retry after 100 ms.

**Reproduction from the foundation audit at `eae1f41`.** Match seed 1, line seed 32
plus account. After 90 setup ticks, send 750 inputs per player. For 720 steps, face
0 or π by seat parity. Alternate strafe direction every 60 steps, reversing the pattern
for every other pair of seats. Jump on steps 134, 234, 334, 434, 534 and 634. The first
120 steps warm up the run. The last 30 of the 750 have no buttons held.

| Recorded step | Evidence |
|---|---|
| 234 | The owner predicts a jump on input 235, heading along positive Y. A retry of 234 holds up 235 behind it. |
| 239–243 | Server ticks 325–329 guess 234–238. Tick 326 advances through 235 without a jump. |
| 240 | Local input 241 reverses direction. In the air the body keeps moving at +7 yd/s. |
| 244–245 | Tick 330 holds at 238. Tick 331 receives 234–239 and applies the jump to 239. The original 239 had only the direction. |
| 247 | The owner receives tick 327, grounded through 236. Replaying 237–248 loses the jump. The reversal now drives the body at −7 yd/s on the ground. The first correction is 2.293 yd. |
| 250 | Tick 330 covers 238. Local replay starts at 239, still without the jump. |
| 253 | Tick 333 covers 241 and supplies an airborne body. Replaying 242–254 restores forward momentum. |

**What changed by 3.568 yd?** At the same local input, the predicted (Y, Z) changed
from (−2.56667, 0) to (0.70000, 1.43556) across one answer. The vector length is
3.56819 yd. Comparing adjacent steps or simultaneous owner and server samples would
measure something different.

**What did the display receive?** Including the offset left from earlier corrections,
the accumulated offset was about 2.795 yd, below the 3 yd reset threshold. The displayed
(Y, Z) was (−1.93430, 0.502038) on both sides of the answer. The physical state changed
abruptly. There was no instantaneous 3.568 yd position snap at the display interface.
This harness did not draw frames, so it cannot establish how the animation felt.

The coder reported the same peak in both content sets with two and twelve players.
Direct runs had zero maximum correction. The 42,000 matched pairs compare each run
to its own saved baseline. They show repeatability across the extraction of
`airVelocity`. They do not establish agreement between owner and server at every instant.

## 2. Beam refused after a visible landing

Two live Studio clients in the free set produced the following pair in `Beam.csv`,
`Beam-moving.txt` and `Beam-done.txt`. Both presses followed local input 662.

| Event | Refused, live-4 | Accepted, live-3 |
|---|---|---|
| Server jump tick | 634 | 633 |
| Predicted ground before press | 88.6 ms | 97.5 ms |
| First ground frame swapped before press | 72.3 ms | 84.0 ms |
| Local input at predicted landing | 658 | 657 |
| That input arrived at server | Tick 678 | Tick 678 |
| Ground contact on server | Tick 683 | Tick 682 |
| Beam check | Tick 683, in air | Tick 683, grounded |

The movement sample arrived first. It carried neutral intent. Only the simulation can
establish contact. In live-4 the server took 658 from the buffer five ticks after receipt.
[Area.advance](../../server/source/engine/server/area.d) supplied movement intent before
the spell. [The step](../../game/source/engine/game/step.d) checked the cast before
moving the body. The feet were still 0.063945 yd up. [whyNot](../../game/source/engine/game/cast_.d)
correctly returned `moving` for that state. Ground contact followed later in the same tick.

A separate level jump refused Beam on flight steps 49 and 50 and accepted it on 51.
Of nine deliberately timed trials, both direct runs and four of seven delayed runs succeeded.
The sample cannot estimate a general refusal rate. The evidence supports a timing mismatch
between buffered movement and immediate cast checks. It shows no landing animation lock.
The original recording lacks the timestamps needed to prove that exact sequence there.

## 3. Focus loss leaves an unsampled press live

[Controls.handle](../../client/source/engine/client/input/controls.d) clears held keys
on focus loss. The pending jump is stored separately. In both `Focus-direct.txt` and
`Focus-loss.txt`, Space down, focus loss and then `take` produced a jump in the next
input despite the other window having focus. Sampling before focus loss produced no
duplicate. Returning focus by itself produced no jump. The distinction is between a
local press still waiting for a sample and an input already sent.

## 4. A standing jump and a cast can both start

[steer](../../game/source/engine/game/movement.d) records the pending jump.
[isMoving](../../game/source/engine/game/space.d) can see directional intent and
airborne state, but a pending standing jump alone satisfies neither. The following
direct simulation results are recorded in `Orders.txt`.

| Case | Observed outcome |
|---|---|
| Standing jump and Beam in either order | Starts and stops in the same tick. No launch or remaining global cooldown. |
| Forward jump first | Beam refused as moving. |
| Beam then forward jump | Starts and stops in the same tick. |
| Jump during a cast, including its completion tick | Stops before launch. |
| Queued Beam becomes ready on the jump tick | Retry sees movement, fails and clears the queue. |
| Instant Shard and jump in either order | Launches once. |

A shared render frame does not imply a shared simulation tick. In the delayed live case
the server received the cast and movement input 299 on tick 319. It consumed input 295
and started Beam. The jump stopped Beam on tick 324. Reordering two commands within one
tick alone would leave this case unresolved.

## What the references establish

The investigation cites WoW 3.3.5a's `Movement.cpp` (`OnJumpLocal`, `SaveMoveState`,
`RestoreMoveState`) and `MovementShared.cpp` (`Jump`, `StopFalling`) for jumping and
movement history. In `Unit_C.cpp`, `CheckAndReportSpellInhibitFlags` includes falling.
`OnCollideFallLand` and its notification can trigger landing presentation and a movement
update. The focus handlers in `GameUI.cpp` and `InputControl.cpp` clear direction flags.
This alone leaves the fate of an unsampled jump undecided.

The coder compared spell preparation in TrinityCore `41e42a9` and AzerothCore `ad589e5`
with spell updates in CMaNGOS `3d7766e`. The first two check movement during preparation.
CMaNGOS also compares current position to cast position during updates. These servers
receive movement reports. They cannot establish how to order our numbered inputs,
guesses and spell requests.

## Questions raised by the original investigation

What can an acknowledgement prove about a one-time press? Which movement sample should
a cast be evaluated against? How should simultaneous requests differ from a jump during
an existing cast? A proposal needs to account for instant actions, queues and both
directions of the landing boundary. The traces establish the current behaviour only.

## What changed on the movement branch

These are observations about `codex/movement-foundation` through `e4ac02a`.
The original checkout for this research is main at `71f9dc7`. The branch's own
`docs/audit/movement-foundation.md` holds the detailed runs and comparison procedure.

- `da65412` clears an unsampled jump on focus loss and handles keys already held on
  focus return under X11. Detectable repeat support matters. An action already sampled survives.
- `b76f144` separates submission from local prediction. A disputed move must not swallow a
  valid attack. `738a9a8` and `0db10b2` pick the displayed winner at button-down and keep
  its identity through renumbering. A disappearing target leaves an empty click.
- `426195b` and `ab102f8` separate consumed movement numbers from actual jump outcomes,
  bound replay history and retain presentation identity. Input 235 executes on 239. The
  recorded correction fell from 3.568 to 0.186 yards without a false grounded interval.
- `62a1241` separates receipt of late presses from live steering storage. `45a712e` applies
  known restrictions after the input each report covers. `573e4d4` removes empty reliable
  batches from simulated delivery and separates individual, net and frame movement.
  At 15% loss with hindrances, the old 7.201-yard event included two large corrections in
  one client step. Their net was 0.547 yards. Replaying restrictions correctly removed
  the two large corrections there. The 5% profile now peaks at 1.711 yards physically.
- `c5e552e` accepts a proven later takeoff at 17,325. Press 17,246 stays eligible for late
  recovery. The earlier correction increased the 15% hindered maximum to 4.639 yards
  physically and 4.705 between displayed frames. `e4ac02a` ensures continued flight 54
  displaces the prediction at 51 without resolving the independent dispute at 1. Slash is
  sent once. Predicted global cooldown waits for applicable evidence.

The original Beam recording still lacks the timestamps to establish its cause. The
instrumented landing and standing jump cases remain separate decisions. A candidate is to
judge a fresh movement-sensitive cast against actual takeoff or legal stationary landing
within that step. Preserve authoritative modified cast time, instant actions, active
interrupts, queue order and the priority of other failures. Test both command orders.
Decide priority among competing requests before any deferral. In the coder's delayed traces,
waiting for every related movement input could add 50–66.7 ms after landing and 83.3 ms
after Space. These are sample gaps, not a latency budget. No such wait is agreed.

## The running jump at step 7000

This is the separate **unrestricted** Rehearse case at `e4ac02a`, seed 1, 60 Hz,
300 ms round trip, 150 ms jitter, 15% loss and independent simulated channels.
Studio sends one movement input each step over an ordered connection. The Rehearse
frequency is not an estimate of live player experience.

| Clock | Evidence |
|---|---|
| Input 6960 | Owner and authority agree. |
| Inputs 6961–6962 | The owner jumps forward. Three redundant packets ending at 6962, 6964 and 6966 are lost. The server guesses forward twice without the jump. |
| Server tick 6983 | The packet ending at 6968 arrives. Result 117 records press 6961 starting on 6963. Forward has been released. The server takes off vertically. |
| Inputs 6972–6978 | Strafe gives the vertical flight its first horizontal direction. The owner already has momentum and hits the east wall on 6976. The extra integration of 6977 at tick 6998 explains a later one-step difference. |
| Owner 6991–6996 | A grounded report through 6961 leaves the press disputed. An airborne report through 6964 covers serial 117 before that result arrives. An older report is ignored. |
| Owner 7000–7001 | Result 117 allows replay from tick 6984 through inputs 6965–7000. The next report adds zero correction. |

**Correction to the original explanation.** The owner's initial horizontal velocity was
(+5.083489, −4.812290) yd/s. After strafe the server's was (−5.070007, −4.826492).
The X component reverses. The headings are about **93° apart**, measured by the angle
between the two vectors. Both continue toward negative Y. The owner's X velocity
subsequently falls to zero on contact.

On the reviewed branch, `InputQueue.receive` accepts the late jump but discards its
stale steering. `take` combines the recovered press with the current input. In
`game/movement.d`, `airVelocity` permits a heading when horizontal velocity is zero.
This explains the disagreement without a second physics rule. In the reconstructed
3.3.5a client, `MovementShared.cpp` functions `Jump`, `StopMove` and `StartStrafe`
distinguish moving and stationary takeoffs. `Movement.cpp` applies deferred changes
in `HandlePendingActions`. This does not decide how our server should recover a late press.

### Why the smaller correction was worse for longer

In the historical harness an empty reliable batch at 6957 lost two attempts and blocked
results 117–119. Omitting just that batch moved delivery of 117 forward 54 steps (900 ms).
The two owner trajectories were 4.669 yards apart by 7012, then converged before the
historical correction. The current correction is earlier and crosses the existing three-yard
snap threshold. The visible jump remains a real drawback.

| Schedule | Result 117 | Physical correction | Immediate display shift | Largest frame step | Uncertain steps |
|---|---:|---:|---:|---:|---:|
| Historical delivery | 7054 | 2.985037 yd | 0 | 0.342542 yd | 63 |
| Omit 6957 or use current delivery | 7000 | 3.695047 yd | 3.695018 yd | 3.677939 yd | 9 |

The review covered five supplied trace windows in `measurements.zip` at steps 6940–7070.
Each had the same 131 server records, 50 upstream deliveries and 36 snapshot deliveries.
The distances between LOCAL and END, the frame maxima and the uncertainty counts reproduce
the table. The coder reports a complete 18,000-step comparison. The separate replay
probe already measures 3.280125 yards at 6995, so delivering
confirmation with that first covering snapshot alone would still cross the threshold.

The instrumented animation retained identity 6961, one takeoff and one landing. WoW had
one landing cue and the free clip lacked that marker. Fresh Slash probes sent one request
each. The speculative global was zero during the dispute and 1,000 ms on resolution.
These were instrumented samples without live windows.

### Review before air steering

Keep the current behaviour as the reference. Compare it with recovering the original
quantized direction of the press, including the facing needed to interpret it. Keep current
steering and facing for subsequent movement. The server owns eligibility, timing, position,
speed, restrictions and collision. Never accept a destination or velocity from the owner.
Test a turn, release, reversal, standing press, wall, changed slow, root, stun, intervening
landing, a repeated packet and two presses coalesced on one step. Measure error over time,
uncertainty duration, largest physical and displayed correction, and genuinely lost presses.

Discarding guessed jumps loses real presses. More buffering adds wait. Redundancy cannot
guarantee delivery. Server rollback would also need to restore combat. Smoothing changes
what a player sees without changing where attacks are legal. None is justified by this case.
For future Dash, wall contact and Lunge, decide action expiry and target validity separately.
Two opposite eight-yard travels could end sixteen yards apart on clear ground. Do not silently
attach a stale action to a new direction, wall or victim. No recovery change is authorised here.

# Movement investigation · Four reproduced cases

20 December 2026 · **Evidence only. No fix or movement rule has been approved.**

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

## What remains open

What can an acknowledgement prove about a one-time press? Which movement sample should
a cast be evaluated against? How should simultaneous requests differ from a jump during
an existing cast? A proposal needs to account for instant actions, queues and both
directions of the landing boundary. The traces establish the current behaviour only.

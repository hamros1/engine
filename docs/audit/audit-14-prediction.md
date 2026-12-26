# Audit 14: prediction, late input and the motion of others

How the own unit moves at once although the server decides, how others are shown, and which rules keep the two from disagreeing. Everything here is built:
`client/predict` (`moving.d`, `jumps.d`, `casting.d`, `feedback.d`, `snapshots.d`), `client/view/track.d` and `server/intent.d`.
WoW is no model here: its client decides where the player is, and ours may not.

## What others do

Read on 18 December 2026, **mostly as search summaries**. Check a source before relying on a detail.

| Subject | Practice | Source |
|---|---|---|
| Own movement | Apply each input at once, number it, keep it. The server answers with its state and the last number it used; drop those, replay the rest | [Gambetta, part II](https://gabrielgambetta.com/client-side-prediction-server-reconciliation.html) |
| Lost input | Every packet repeats the inputs that are not confirmed, so a later packet fills the gap | Overwatch, [second-hand](https://edgegap.com/blog/game-backend-deep-dive-overwatch-2016-netcode-architecture-rollback) |
| Missing input at the server | Repeat the player's last one. Rocket League did, and got small differences because client and server no longer used inputs one for one | [second-hand](https://hone.gg/blog/fix-lag-in-rocket-league/) |
| Keeping a few inputs in store | The client runs ahead by half the round trip and a frame, and runs slightly faster or slower when the store is wrong | Overwatch as above; [Epic's help page](https://www.epicgames.com/help/rocket-league-c-37599050/gameplay-c-32343914/a16015734) |
| Others | Shown a little in the past, between two states that really arrived | [Gambetta, part III](https://gabrielgambetta.com/entity-interpolation.html) |
| How far in the past | Source: 100 ms, twice the time between 20 updates a second, so one may be lost. Fiedler: three times, with 2 to 5% loss | [Valve](https://developer.valvesoftware.com/wiki/Source_Multiplayer_Networking), [Fiedler](https://gafferongames.com/post/snapshot_interpolation) |

## What we do

**Server, `server.intent`.** One input is used in every step, never two, which is the only speed limit needed.

- A missing input is **guessed**: the last one again, without a jump. Its number counts as used, so client and server stay one for one. This avoids Rocket League's fault.
- After 6 guesses in a row (100 ms) the body stands still and the count waits. It starts again with the next packet.
- A late input is dropped, but its jump is not: it happens one step later. A lost key press is worse than a late one.
- Once a second the store is judged. Two guesses or more: use no new input for one step, so that the store grows by one. Never fewer than 3 waiting: skip one, so that it shrinks.
  Others change the client's speed instead. Ours needs no message for it and costs a correction of one step, 12 cm at a run.

**Client, `client.predict.moving`.** The same `steer` and `stepBody` as the server, from `game`. After an answer the remaining inputs are replayed. The difference to what was shown
fades by 15% a step (half in 70 ms). What slows or holds the player comes with the same answer, because it has to be known to replay.

- **A correction above 3 yards is shown at once.** The exception is a path that the server began, such as a throw or a queued Dash, while the report still has some of it left:
  the picture then glides to the new place with the same 15% a step. That extra room belongs to one path and fades with it, so a later mistake still jumps.
- If the client pauses, the server may have guessed beyond the newest local input. Take the newer snapshot, smooth as usual and number on after the last guess. There is nothing to replay across that gap.
- If only the replies pause, keep up to 660 inputs, the server's largest input lead. See [jump reconciliation](#jump-reconciliation).

**Between two steps, `client.predict.gliding`** (25 December 2026). WoW moves every body by the time since its last picture and cuts that at each key
(`Object/Movement.cpp:5266`, `Object/ObjectClient/Movement_C.cpp:190`). Our steps stay whole, because client and server must count alike. So for each picture the client works out the step that has just begun,
with the keys as they are now, and shows the part of its way for which time has passed. Nothing waits, and nothing of it is kept or sent. When a key changes during the step, the body goes on from where it was drawn;
the difference, at most one step, fades while it runs, and stays while it stands. A key that goes down and up within a step counts for that step. Before this everything online moved 60 times a second: at 180 Hz 66% of the pictures stood still.

**Client, `client.view.track`.** Its time also runs from picture to picture. Others are shown 100 ms behind the newest state, at 20 states a second. Without a newer state they move on for at most 100 ms, then stand.
The first position and every update use the same 1/32 yard grid (audit 8 §4.5), otherwise a stationary unit seems to move a little when first seen.

**Cast bar.** [Audit 11 §5](audit-11-feel.md#5-what-we-should-do-about-prediction): shown on the press, the filled part stays, and the rest is stretched to end when the launch is due to arrive.

## Measured

`apps/rehearse` plays five minutes on the small arena. Build it with `dub build` in its folder and run `apps/rehearse/rehearse .` from the repository. In the break before a round its client rests, as the game's does; before 26 December 2026 it walked on, and with our own rows the first answers then moved it up to 6.7 yards.
TCP is our own model: a lost packet is sent again after three later ones were confirmed, and everything behind it waits. Measured on 18 and 19 December 2026.

| Line: ping, jitter, loss | Own corrections, UDP | TCP | Enemy furthest off, UDP | TCP |
|---|---|---|---|---|
| good: 40, 5, 0.1% | 0.0%, largest 0.08 yd | 0.4%, 0.23 yd | 0.16 yd | 0.41 yd |
| ordinary: 100, 20, 1% | 0.1%, 0.12 yd | 4.0%, 1.91 yd | 0.22 yd | 3.38 yd |
| poor: 200, 60, 5% | 0.7%, 0.17 yd | 3.5%, 4.84 yd | 0.39 yd | 6.32 yd |
| awful: 300, 150, 15% | 2.3%, 3.18 yd | 7.1%, 18.88 yd | 1.07 yd | 31.45 yd |

- With a steady line the guess is never wrong, whatever the delay. What an enemy does cannot be guessed: on the ordinary line a slow moves the player back by up to 1.4 yards, spread over about a fifth of a second.
- **TCP costs little on a good line and much on a lossy one.** These are the worst moments of five minutes, not the usual ones.
- **Decided by the user on 18 December 2026: TCP all the same,** as WoW. Two ways to soften it are not built: let others glide to their place after a gap, and show them further in the past on a bad line.
- Above 100 ms of jitter, 100 ms in the past is too little for others on either.

## Consequences for the rules

- Abilities are judged by the positions on the server. A player sees an enemy where they were about 100 ms plus half the round trip ago. At a run that is over a yard at 100 ms
  delay, so melee reach will sometimes surprise. WoW has the same, and gives a chasing attacker more reach when both move. **Open:** do we need that? Measure with people.
- For other units, anything faster than 70 yards a second counts as moved to a new place and is not interpolated (`track.d` `leap`).

## Not checked

No source's own talk or code was read in full. Nothing was tried over a real network: delay, jitter and loss are simulated and independent of each other, while real loss comes in
bursts. All limits above (6, 3, 15%, 3 yards, 100 ms) are ours. The new glide has a test (`apps/studio/test/.../thrown.d`), but nobody has judged it by eye.

## A single owner prediction

There is one physical state and a smoothed position for display. Spells, range and the button use the physical one; body, camera, effects and picking use the smoothed one.

**When the client asks without predicting.** If an explicit movement dispute can change a spatial answer (sight, range, facing, moving), it submits once with the selected target, plays the press feedback
and shows no bar, cost or hit. Unacknowledged input alone is no dispute, and an ordinary jump that matches keeps immediate prediction. An earlier definite failure, such as a cooldown, still wins.
There is no retry, so each press costs at most one request.

## Jump reconciliation

**Why.** A jump can start on another input than the client thinks, because a late press moves by a step. A report alone cannot say which press lifted the body, so each jump has a reliable result with a serial.

- A report is usable when it has reached the tick of the result and includes its serial. Missing presses retire through `jumpThrough`, which is sent as its distance behind `lastInput` (`jumpsOpen`).
- Keep the oldest blocked report and the newest one, and use the newest that is eligible. Later reports cannot postpone the waiting one.
- Keep one history of 660 numbered samples (ours). When it is full the oldest retires, and a report before that point cannot restore the body.
- **Every sample keeps its own permissions** (limits and turning). A report through input N sets them for the samples after N. Replaying with one set of permissions gave wrong steps under an old root, stun or slow.
- A report that contradicts a jump whose result is still missing must not replace the flight with guessed ground movement.
- A dispute ends with evidence for that press or a reset. A matching result, inputs in flight and leftover smoothing are no dispute.

### A later takeoff during a provisional flight

A guess cannot displace a provisional jump, but a report that covers a known later takeoff can. The server tries at most one jump for each input it uses, so the greatest covered `usedInput` gives the order, even
when an older press arrived late. A different press number or an airborne report proves nothing. The displaced press can still get its own result later.
A grounded report never invents a past takeoff or landing. See [independent disputes](movement-foundation.md).

### One flight on screen

The press owns a small record of what was shown (`Flight`). A correction can restore the same record, so takeoff and landing are shown once. If a late report extends a flight after the
local landing, finish the landing clip once, go on in the air if needed, and skip the second landing. A separate press has a separate record.

### Two rendered clients after jump reconciliation

Two windows with the server on one machine took 14 ms between frames at the median and 16 to 18 ms at the 95th percentile, directly and with loss, about the same as before the change. No run with twelve clients was made.

### Late inputs and steering slots

The server's steering buffer has 64 entries by number. A late input is recorded as received only and carries its jump; it never writes a steering slot, because input 4 and input 68 share one
and the old one would erase the new. At a distance of 65 the old sample is closed.

### Delayed result with newer restrictions

Why permissions belong to each sample: at 5.25 yards, three steps at full speed (0.35 yards) or under a 50% slow (0.175) put Slash on opposite sides of its five-yard limit. The tests cover
applying and lifting a hold, slow and stun, and two changes on one input.

### Rehearse delivery after Change 2

In `apps/rehearse` the line for outcomes has a slot every three steps. An empty slot uses up its random draws but holds nothing back. "Net" in the printout is the largest movement over all deliveries of one step.

## Change 3. Predicting a cast near takeoff and landing

A cast with a wind-up is refused in the air. The client cannot know exactly on which tick the server lands, so:

- A press while a jump is still unsampled, or while falling with a possible landing in this step, goes out once with press feedback and no bar. Only confirmation starts the bar.
- Rising after gravity rules out landing, except in water. Once the predicted body has landed, ordinary prediction is back at once.
- An instant from a full bonus still launches at once. There is no landing window and no retry.

Tested in [admission.d](../../apps/studio/test/engine/apps/studio/test/admission.d); [live timings](movement-foundation.md).

## Grounded stop identity (ours)

Pressing a cast just after letting go of the keys must not be refused as "moving". The release is remembered through the first neutral sample only, and `CastSpell.stopInput` carries the number of that sample.
Focus loss, new movement and jumping clear it. Before the sample is taken the cast goes out with press feedback only; on the first stopped sample it gets its bar at once.

### Grounded self displacement (ours)

Lunge and Dash start on the next local step. The launch is kept with that one sample, so a replay applies it once. A snapshot that covers the request replaces all speculation about it.
One that does not leaves it: when the press and its input are both late the server guesses past that input, and the path moves to the first input after the report, which is where the server will begin it (`postpone` in `moving.d`).
A refusal removes the prediction by request number. A queued launch is the server's alone. A reliable start with its tick and `throughInput` proves that the travel began on the ground.

### A reliable end before the owner snapshot

WoW's `CMovement_C::OnSpline`, `OnSplineStop` and `OnSplineSnap` (MV:6573, 4342, 6620) use a spline with an id. The rules here are ours, because the server owns the movement.

- The end proves that this path goes no further. Stop at the current predicted position. The message has no input number and no full position, so do not guess either.
- Match local predictions by request, since a predicted serial can repeat. An inherited path has request zero and is matched by serial.
- Remember where the end interrupted prediction, so that a replay from an older report does not run the path again.
- Casts stay "ask first" until a covering report. An end after the local path was finished adds no dispute.

### Directional Dash

Dash uses the same prediction, replay, serial and end as Lunge. F reads the horizontal buttons and rounded facing at the press, so a quick tap of W and F gives a direction even when no movement sample contains W.
It cannot add a jump. Without a direction nothing is sent or queued.

With 100 ms each way and 2% loss, at 60 steps a second:

- **Pressed freely:** the owner moves at once, the server 6 steps later and the opponent sees it 18 steps later. Eight yards take 15 steps.
- **Queued behind Beam:** nothing is predicted. The first report reaches the owner when almost all of the move is over. The picture used to jump the eight yards; it now glides, as described [above](#what-we-do).
  The physical position, and so range checks, still change at once.
- **Stopped by Pin:** the owner has already finished the move locally and is pulled back by about 6 yards in one picture. A Lunge from 18 yards gave 8.8. This is a correction without a path left, so it still jumps.

### Facing during remote travel

An enemy who dashes past can be in front of the caster on the server while the delayed picture still shows them behind. If the only local refusal is `notFacing`, `Feedback.facingDisputed` checks the enemy's newest report.
It must be alive, travelling, at least as new as the last snapshot and newer than the delayed view. If facing and range hold there, submit once without predicting. Nothing is extrapolated.

### A press behind confirmed travel

- A reliable start of the own travel says that it began, not where it is now. Until a report covers it, a targeted press asks the server once without a predicted action, cost or hit.
- For a centre-range press (Lunge) the same holds if the selected enemy is travelling on a newer report, or a newer pose contradicts the delayed view (`rangeDisputed`).
- The server alone knows controls, walls and position at that moment. No range is extended and nothing is retried.

## The global cooldown sweep across other actions

WoW's button gets start and duration together (`CGActionBar::GetCooldown`, `CGCooldown::SetCooldown`) and measures from that start. Our server reports only the time left, so the client keeps the start:

- An answer with the same end keeps the earlier start. Dash or Harden during Slash's cooldown must not restart the sweep.
- When two answers report the same new cooldown, keep the reported interval, not the time of the queued key press.

### Forced movement

Use a full report for a throw, even without a request. Jump results come before the reliable start and end. A forced start on the ground can settle a disputed ground sample; one in the air
cannot, and keeps the flight and its fall. Only newer reports restore the position. Changing area resets both histories.

The victim of Impale feels it late: with 100 ms each way the whole five yards are over in the first report that shows them. The picture glides if that report still has a part of the throw left. If the throw
was already finished, five yards are shown at once. The attacker's first Lunge afterwards uses the check for travelling enemies above.

### Combined playtest controls

In a Studio script, an event at (t − 0.5) / 60 follows t complete frames. A reset one frame earlier or later seeds a different round, so keep the frame when comparing.

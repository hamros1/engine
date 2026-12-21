# Audit 14: prediction, late input and the motion of others

Completes audit 3 §1 and audit 11 §5, which cover WoW. WoW is no model here: its client decides where the player is, and ours may not. This is about how other
games with an authoritative server do it. Read on 18 December 2026, **mostly as search summaries**, so check a source before relying on a detail.

## What others do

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
- A late input is thrown away, but its jump is not: it happens one step later. A lost key press is worse than a late one.
- Once a second the store is judged. Two guesses or more: use no new input for one step, so that the store grows by one. Never fewer than 3 waiting: skip one, so that it shrinks.
  Others change the client's speed instead. Ours needs no message for it and costs a correction of one step, 12 cm at a run. Change it if that shows.

**Client, `client.predict`.** The same `steer` and `stepBody` as the server, from `game`. After an answer the remaining inputs are replayed. The difference to what was shown
fades with 15% a step (half in 70 ms). Above 3 yards it jumps. What slows or holds the player comes with the same answer, because it has to be known to replay.
If the client pauses, the server may already have guessed beyond the newest local input. Take the newer snapshot, smooth the correction as usual
and start numbering after the last guess. There is nothing to replay or resend across that gap.
If only the replies pause, keep every unacknowledged input. The ring starts at 128 entries (ours) and doubles before overwriting any of them.
Otherwise a backlog of snapshots can make smoothing show a correction even when the predicted position was right.

**Client, `client.view`.** Others are shown 100 ms behind the newest state, at 20 states a second. Without a newer state they move on for at most 100 ms, then stand.
The first position and every update use the same 1/32 yard grid (ours, audit 8 §4.5). A stationary unit first seen at 0.081667 yards
and reported at 0.09375 one tick later would otherwise appear to move another 0.0725 yards during those 100 ms.

**Cast bar.** As audit 11 §5: shown on the press, the filled part stays, and the rest is stretched to end when the launch is due to arrive.

## Measured

`apps/rehearse` plays five minutes on the small arena. Build it with `dub build` in its folder and run `apps/rehearse/rehearse .` from the repository.
TCP is our own model of it: a lost packet is sent again after three later ones were confirmed, and everything behind it waits.

```
UDP. Nobody interferes, five minutes:
line        ping  jitter  loss | corrections, largest             roughest | enemy: age, furthest off, roughest   
same room      0       0  0.0% |    0 of 5960 ( 0.0%),  0.00 yd    0.22 yd |  100 ms,  0.16 yd,  0.17 yd
good          40       5  0.1% |    1 of 5957 ( 0.0%),  0.08 yd    0.22 yd |  133 ms,  0.16 yd,  0.17 yd
ordinary     100      20  1.0% |    6 of 5891 ( 0.1%),  0.12 yd    0.22 yd |  166 ms,  0.22 yd,  0.17 yd
poor         200      60  5.0% |   42 of 5621 ( 0.7%),  0.17 yd    0.22 yd |  216 ms,  0.39 yd,  0.41 yd
awful        300     150 15.0% |  117 of 5071 ( 2.3%),  3.18 yd    3.15 yd |  266 ms,  1.07 yd,  1.20 yd

UDP. An enemy slows and holds the player, five minutes:
line        ping  jitter  loss | corrections, largest             roughest | enemy: age, furthest off, roughest   
same room      0       0  0.0% |   18 of 5960 ( 0.3%),  0.15 yd    0.23 yd |  100 ms,  0.18 yd,  0.20 yd
good          40       5  0.1% |   22 of 5957 ( 0.4%),  0.79 yd    0.28 yd |  133 ms,  0.17 yd,  0.20 yd
ordinary     100      20  1.0% |   23 of 5891 ( 0.4%),  1.41 yd    0.36 yd |  166 ms,  0.30 yd,  0.21 yd
poor         200      60  5.0% |   56 of 5621 ( 1.0%),  2.17 yd    0.33 yd |  216 ms,  0.58 yd,  0.56 yd
awful        300     150 15.0% |  111 of 5071 ( 2.2%),  3.93 yd    3.92 yd |  266 ms,  1.16 yd,  1.31 yd

TCP. Nobody interferes, five minutes:
line        ping  jitter  loss | corrections, largest             roughest | enemy: age, furthest off, roughest   
same room      0       0  0.0% |    0 of 5960 ( 0.0%),  0.00 yd    0.22 yd |  100 ms,  0.16 yd,  0.17 yd
good          40       5  0.1% |   24 of 5960 ( 0.4%),  0.23 yd    0.22 yd |  133 ms,  0.41 yd,  0.49 yd
ordinary     100      20  1.0% |  238 of 5960 ( 4.0%),  1.91 yd    0.47 yd |  165 ms,  3.38 yd,  3.44 yd
poor         200      60  5.0% |  211 of 5960 ( 3.5%),  4.84 yd    4.75 yd |  216 ms,  6.32 yd,  6.42 yd
awful        300     150 15.0% |  423 of 5970 ( 7.1%), 18.88 yd   19.00 yd |  306 ms, 31.45 yd, 30.80 yd

TCP. An enemy slows and holds the player, five minutes:
line        ping  jitter  loss | corrections, largest             roughest | enemy: age, furthest off, roughest   
same room      0       0  0.0% |   18 of 5960 ( 0.3%),  0.15 yd    0.23 yd |  100 ms,  0.18 yd,  0.20 yd
good          40       5  0.1% |   38 of 5960 ( 0.6%),  0.70 yd    0.22 yd |  133 ms,  0.32 yd,  0.43 yd
ordinary     100      20  1.0% |  211 of 5960 ( 3.5%),  1.73 yd    0.34 yd |  165 ms,  2.97 yd,  3.08 yd
poor         200      60  5.0% |  195 of 5960 ( 3.3%),  7.41 yd    7.41 yd |  216 ms,  6.88 yd,  6.99 yd
awful        300     150 15.0% |  340 of 5970 ( 5.7%), 16.41 yd   16.32 yd |  306 ms, 14.00 yd, 14.00 yd

Roughest: the longest way shown in one step. Running is 0.12 yd, landing after a fall from the ledge 0.22.
```

- Repeated 19 December 2026 with the growing input ring. On the worst simulated TCP line without interference the correction count fell from
  2239 to 423, but the longest displayed step grew from 13.62 to 19.00 yards. The ordinary line was unchanged.
- With a steady line the guess is never wrong, whatever the delay. What an enemy does cannot be guessed: a slow at 100 ms moves the player back by up to 1.4 yards, spread
  over about a fifth of a second.
- **TCP costs little on a good line and much on a lossy one.** At 100 ms and 1% loss the enemy stands still and then jumps up to 3.4 yards, against 0.2. These are the worst
  moments of five minutes, not the usual ones.
- **Decided by the user on 18 December 2026: TCP all the same,** as WoW. To soften it when `net` is written: let others glide to their place after a gap, as the own unit
  does, and show them further in the past on a bad line.
- Above 100 ms of jitter, 100 ms in the past is too little for others on either.

## Consequences for the rules

- Abilities are judged by the positions on the server. A player sees an enemy where they were about 100 ms plus half the round trip ago. At a run that is over a yard at 100 ms
  delay, so melee reach will sometimes surprise. WoW has the same, and gives a chasing attacker more reach when both move. **Open:** do we need that? Measure with people.
- A blink or other leap is larger than 3 yards and so shown as a jump, without a flag. A short push by less than that will look like sliding.

## Not checked

No source's own talk or code was read in full. Nothing was tried over a real network: delay, jitter and loss are simulated and independent of each other, while real loss comes in
bursts. All limits above (6, 3, 15%, 3 yards, 100 ms) are ours and wait for hands on a keyboard.

## A single owner prediction

There is one physical state and a smoothed position for display. An explicit movement dispute can make
the first spatial failure unreliable, or turn a local success into a refusal. In either case Feedback
submits with the selected target and withholds prediction. A self action with no movement check keeps
normal feedback. An earlier definite failure still wins, including cooldowns outside the existing queue.
An ambiguous spatial failure ahead of power or combo points goes to the server for the whole check.
There is no retry or extra queue, so each press costs at most one cast request under the same gate limits.
Unacknowledged movement alone never signals uncertainty. An ordinary matching takeoff awaiting its next snapshot keeps immediate attack prediction.

## Jump reconciliation

A result alone cannot place a body. A usable report has reached the resolution tick and includes the serial.
Missing presses retire through jumpThrough once all incorporated results are present. Keep the oldest
blocked report and the newest report. On either arrival use the newest eligible one, otherwise the
fixed waiting one. Later reports cannot postpone its fixed serial. Authority on life and movement limits
continues independently. Ignore superseded ticks and repeated results.

Retain one history of 660 numbered samples (ours). At 661 with no usable anchor, retire input 1,
continue once, send 661 and retain 2–661. The newest known input advances even across server guesses.
A report through zero cannot restore that gap. A report through one can replay from two. Never fill gaps.
Earlier reports replay through the original press. A contradictory report crossing an unresolved takeoff
cannot replace that flight with guessed ground movement. Held velocity, turning and speed restrictions still
apply. A snapshot through input N reports the permissions for the next movement. Keep the
limits and turning permission with each of the 660 samples. A newer restriction change updates
only retained samples after N, even if the body still awaits a result. The latest tick wins when
a hold repeats N. Future samples inherit those permissions. Replay reads each sample's own
permissions before steering and takeoff. There is no inferred change between reports, no
synthetic sample for a guess and no second body. Reset clears the samples and their permissions.

Uncertainty follows disputed physical outcomes or missing replay history. A matching outcome, ordinary
inputs in flight, an unrelated serial gap and residual smoothing do not establish it. An actual dispute
clears with evidence for that press or a definitive reset. No second predicted body or combat timeline.

### A later takeoff during a provisional flight

A guess still cannot displace a provisional jump. A report that covers a known later
takeoff can. Match each reliable result to its original press. Require its tick, serial
and executed input to be covered. The server attempts at most one jump per consumed
input, so the greatest covered started usedInput orders the executions even when an
older press arrived late. It must follow the provisional takeoff. Neither a different
press number nor an airborne report proves that.

Restore the reported body and record its actual medium and flight on the anchor sample
before replay. A hold can report that same input again. Only an airborne continuation
gets the confirmed press's presentation identity. A grounded report cannot manufacture
a historical takeoff or landing. Keep the superseded press eligible for its own outcome
or finality. Clear only its superseded prediction, preserving separate disputes.

A later report can repeat the confirmed flight without covering any new results.
That report updates the physical body but settles no other dispute. For each covered
start, identify the displaced prediction at the execution input. If the provisional
flight has already landed, the retained sample at that input still identifies it.
A refusal needs its own covering report. A press without a result retires at finality.
See the [independent dispute tests](movement-foundation.md#independent-jump-disputes).

### One flight on screen

The original sampled press owns a small, shared presentation record. Prediction can restore that
same identity after a correction. Only a displayed owner frame marks takeoff or landing as shown.
If a late report extends a flight after local contact, finish the existing landing clip and its
footsteps once, continue in the airborne loop if needed, and skip the repeated landing transition.
A separate press owns a separate record. Observers still animate the existing interpolated track.
Re-entry inherits airborne motion without a previous connection's flight record.

### Two rendered clients after jump reconciliation

Same [two-window workload](movement-foundation.md#two-rendered-clients) as the foundation,
in a separate run from the simulation and video recording. Time between frames in milliseconds,
median / 95th percentile. The standalone server uses its corresponding build. Before is 0db10b2.
No twelve-client rendering measurement.

| Set | Link | Window | Before | After |
|---|---|---|---:|---:|
| free | direct | Alva | 13.78 / 16.68 | 13.85 / 15.9 |
| free | direct | Bo | 13.6 / 16.51 | 13.605 / 15.6 |
| free | loss | Alva | 13.97 / 16.55 | 14.31 / 18.51 |
| free | loss | Bo | 13.83 / 16.41 | 14.26 / 16.7 |
| wow | direct | Alva | 14.44 / 17.62 | 14.47 / 17.9 |
| wow | direct | Bo | 14.26 / 16.89 | 14.405 / 17.46 |
| wow | loss | Alva | 14.225 / 16.7 | 14.64 / 18.0 |
| wow | loss | Bo | 14.1 / 17.0 | 14.565 / 17.99 |

### Late inputs and steering slots

At next input 68, unseen input 4 is still recoverable. Both index the same slot of the
64-entry steering buffer. Writing 4 there used to expire 68's jump and erase its steering.
A repeat of 68 could not repair this because receipt was already recorded. The same collision
can occur while 67 is next and 68 is waiting. Record a late input in the receipt history only.
Carry its jump as usual. Only current and future inputs own steering and pending jump slots.
At distance 63 or 64 a late press and a live press attempted together use the older identity.
At 65 the old sample is closed. No window, skip or catch-up rule changes.

### Delayed result with newer restrictions

An older report through input 3 waits for serial 1. The next one through 6 waits for serial 2.
Sample three inputs and deliver only the first result. Previously the final flags were correct
but the replay used the old report's permissions all the way through input 9. A held standing
jump could become airborne and suppress Beam. Releasing a hold could do the reverse. A stun
could also admit a turn. In three steps running covers 0.35 yards, or 0.175 under a 50% slow.
At 5.25 yards those distances put Slash on opposite sides of its five-yard limit.

The Studio test checks the actual requests at the gate before another local step. It covers
application and release, including a stun's priority and an undisputed movement state. The
Rehearse test also changes the limits twice at a single input, rejects an older tick, crosses
the 660-slot boundary, applies and removes restrictions in one replay and resets the history.

### Rehearse delivery after Change 2

The independent outcome line uses the snapshot cadence, one slot every three steps. A slot
without outcomes advances the seeded loss, jitter and retry draws and the time of the last slot.
It queues nothing and cannot hold a later result. This keeps the original 50 ms interval in
the retry calculation, even after long silences. Ordered delivery still waits for earlier real
batches. The ordered workload continues to carry outcomes on the snapshot line.

Keep the original tables above. Rehearse now also measures the largest net physical displacement
from just before the first delivery to just after the last in a step. The largest single correction
still counts each call separately. Roughest is still the distance between displayed positions
one step apart. All three are in yards. See the [controlled runs](movement-foundation.md#change-2-review).

## Change 3. Predicting a cast near takeoff and landing

Use the single physical body in MatchView. The keys can include an unsampled jump.
Controls exposes that fact without consuming the key. The game checks the current
movement restrictions and water depth. An impossible takeoff alone leaves prediction
alone. A possible one makes a new stationary wind-up uncertain. Once airborne, a
positive vertical speed after gravity rules out landing this step, except that water
can end the flight independently. The query shares the calculation in `fly` and
does not step a second body. The earlier disputed-flight policy still takes priority.

During descent this deliberately permits a request before the floor is reached.
There is no floor probe, landing prediction window or automatic retry. A possible
wind-up goes out once with the existing target, request number, button and sound.
Escape uses the same uncertain-request cancellation list. Only confirmation starts
the bar and its effects. Once the predicted body has landed, ordinary prediction
resumes immediately. An instant made possible by a bonus still launches immediately
if otherwise eligible. No movement uncertainty is added to the owner.

In [the two-window test](../../apps/studio/test/engine/apps/studio/test/admission.d)
takeoff is on server tick 42 and landing on 91. For both sets a press on frame 48
reaches tick 90 directly or 89 with delay and loss. Both refuse without a bar.
On frame 49, the direct owner is still 0.063945 yards up. The delayed owner already
predicts ground. Both requests reach tick 91. The direct owner and observer first
show the bar on 91. With delay, the owner predicts it at the press on 83 and the
observer receives it on 98. These are server ticks observed by the test harness.
See [live timings](movement-foundation.md#live-cast-timing) for the separate window runs.

## Grounded stop identity (ours)

Online saves the number it actually sent with movement. The server can guess past
it. A later correction cannot supply a release or change the saved number. Controls
keeps a deliberate release through its first neutral sample only. Focus loss,
resumed movement and jumping disarm it. Feedback sets CastSpell.stopInput only
for a grounded, movement-sensitive wind-up. Before sampling, a movement refusal
still submits with press feedback only. A legal cast on the first stopped sample
keeps its immediate bar. There is no new prediction or cancellation state.

### Grounded self displacement (ours)

Predict an immediate legal launch on the next local step. Retain the launch with that one
sample. A replay before inspection can apply it once at that boundary. A snapshot through
the request replaces all speculation about its motion, even while the answer remains open.
A later queue launch is authoritative. A refusal removes that prediction by request.
Jump and travel evidence remain separate. A reliable owner start with its server tick and
throughInput proves that travel began grounded. Only a snapshot covering that boundary
can displace the predicted flight at that input. The press stays eligible for late recovery.
A reliable point may follow a snapshot, even after the whole move. Retry settlement against
retained evidence without waiting for another movement sample. See movement-foundation.

### A reliable end before the owner snapshot

WoW's Object/Movement.cpp, CMovement_C::OnSpline (6573), OnSplineStop (4342)
and OnSplineSnap (6620), uses an identified spline. OnSplineStop removes it for
the active mover and reports its id. Our server owns the movement and our replay
has to preserve subsequent inputs. The following evidence rules are ours.

The reliable start ties the authoritative serial to the request. Match local
predictions by request, since an inactive snapshot carries no serial and a
predicted serial may repeat. An inherited path has request zero and is identified
by its server serial. The end proves that this path cannot advance further.
It carries current held and turning flags, but neither a consumed input number
nor a full precision position. Stop travel at the current predicted position.
Do not install the packed position, guess a last input or discard later controls.
Remember where this notification interrupted local prediction so replay from
an earlier report cannot run that path through later inputs. Keep the existing
uncertain submission path until a covering restore resolves a truncated move.
A normal end after local completion adds no dispute. Jump evidence stays separate.

### Directional Dash

Use the same owner prediction, replay, serial and stop evidence as Lunge. F reads the
current horizontal buttons and rounded facing without taking a steering sample. A
press and release of W between samples can give F a direction even when the movement
stream never contains W.
It cannot inject a jump. A valid direction with a disputed position still goes to the
server. A definite absence of direction cannot reserve a queue slot.

Measured in both sets at 60 steps/s, on two clients with an in-memory server, direct
and with 100 ms each way, 2% simulated loss and line seeds 31 and 32. The figures
are steps of that run. The server advances before each client's next picture.

- Both press F at 62 in opposite local directions. Both begin locally at 62.
  First server displacement is 63 direct and 68 delayed. First visible displacement
  in the other window is 69 and 80. Both travel eight yards in 15 steps.
- Caster starts Beam at 62, presses S and F then releases both at 177, turns at 178.
  Reservation at 178 direct and 183 delayed. Launch at 185 and 190 respectively.
  The original world direction survives the turn. At 171 instead, the delayed
  client still reported casting. Its estimate was outside the ordinary queue window.
- A queued cast has no immediate predicted travel. Direct, the owner and server
  first move at 186. Delayed, the server first moves at 191. The owner knows of the
  launch at 196, but its first covering snapshot at 199 reports tick 192, input 177,
  x = 7.06667 with 13 steps left. Replay through 192 consumes all 13. The owner
  jumps from x = 6 to 14 in one picture. The other player first sees movement at
  203 and no single step exceeds 0.542 yards. This remains a playtest limitation.
- Pin pressed at 65 stops a Dash from x = −6 after 1.6 yards. Direct, physical
  correction is 0.533 yards and the first visible reverse step is 0.080. Delayed,
  the server stops at 71. A replay at 75 moves the physical owner forward another
  0.533 to x = 2. At 77 the reliable end arrives after local completion. At 78
  the owner corrects 6.4 physically and 6.072 visibly to x = −4.4. The earlier
  Lunge case at 18 yards still gives its own 8.836-yard visible reversal.

### Facing during remote travel

Our rule. Online.use passes the selected unit's wire number from MatchView
at the key press. Only if whyNot first returns notFacing, Feedback.facingDisputed
checks that unit's latest public pose. Require a living enemy still in the
picture, travelling, with a report at least as recent as the last snapshot
and newer than the delayed view time. Use the existing Track delay and the
match clock. Compare the same physical owner with that position using faces
and inRange. Do not extrapolate or consult later messages.

If both tests pass, submit once as uncertain. Keep the press feedback and
request number for Escape. Wait for authority before predicting any outcome.
Visibility, range and earlier failures retain their priority. The server
still checks sight, resources and combo points after facing, and owns queue
admission. An ordinary local success still predicts immediately.

In the Court chase (seed 1007, lines 31 and 32, both seats), the tick 30
Bind press saw the enemy at x = −1.125 and the owner physically at −0.133332.
At view tick 97 the client already had the enemy's travelling tick 99 report
at −0.0625. The reliable end at 101 was still absent. The old client sent
nothing. Request 2 now reached the gate before server step 121. The server
checked a three-yard gap and launched at fixture tick 41. The root applied
then, the owner received the answer at 47 and the recorded HUD showed the
root at 48. Direct play predicted normally. Either Dash alone still failed
locally. See Studio's travelfacing tests for the two sets and both seats.

### A press behind confirmed travel

A reliable owner point proves launch and coverage. It carries no path to
simulate. A gap of 34 yd can already be closing while the caster still sees 34.
After Beam, a Dash confirmed at frame 196 precedes the first full active
report at 199. Shard pressed on 197 can reach the server on 203. In the
reverse 26-yard case the old picture can still be in reach. In either case
ask once through normal CastSpell without predicted action, cost or impact.
The relevant owner uncertainty ends with a covering restore or the path end.

For a centre-range press use the same permission to ask if the selected
enemy is travelling on a newer report or is still travelling in the delayed
view and a newer pose contradicts it. The server alone knows intervening
controls, collision and position at execution. No new direction, range,
request retry or extension of acceptance.

The recorded link has Hello at the gate at zero. At frame 197 both
directions arrive on 203. Check the retreat at 26 + 12 × 8/15 = 32.4
yards before movement. Starting the simulated link at zero instead shifts
login and retry alignment. Delivery on frame 208 then finds 34 yards,
rightly out of range. Test both schedules with seats swapped independently.

## The global cooldown sweep across other actions

In the 3.3.5a client, `Ui/ActionBarFrame.cpp` (`CGActionBar::GetCooldown`)
asks for the start and duration together. `Ui/CGCooldown.cpp`
(`SetCooldown`, `OnLayerUpdate`) measures elapsed time from that start.
Our button also needs both ends of the interval. The server reports time
remaining. A reply with the same end tick carries no new starting time.

At three yards on b556010, Slash on frame 62 started a one-second sweep.
Dash or Harden on 92 left 0.5333 seconds visible at the press. Accepting
the action replaced the start in `CastPrediction.answer` but retained the
deadline. Frame 94 showed 0.4833 out of 0.5333 instead of 0.4833 out of 1.
Keep the earlier origin across a press without a global cooldown. Keep
normal confirmation, server tick limits and pending predictions independent.

Two replies can describe the same new global cooldown. At three yards, press
Slash on 62 and 107, then Harden or backward Dash on 122. On tick 123 the
off-global answer already carries tick 183 as the deadline. The queued Slash
answer follows. Its paused prediction has no running sweep to restore. Keep
the reported interval, even when the newer action was answered first. At
input 127 the last picture has 57 of 60 ticks left. Using the queued key time
as the origin had added 17 ticks to the total.

On the delayed control, frame 107 is outside the local queue window. Keep
that refusal and repeat with 114 to exercise the queue. Tick 128 starts
Slash, both answers arrive on frame 135 and the reported deadline is 188.
The existing clock sees one tick already elapsed and shows 983 ms, as it
does for either adjacent press. No clock or queue rule changes.

The Studio Pair regression uses a separate schedule. Pair creates its delayed
match six frames into the session. The same release on frame 128 is tick 122
in that match. For the simultaneous replies the owner learns the result at
frame 140 with tick 128 already known, leaving 54 ticks or 900 ms. The timer
must be visible from that reply through frame 193 and expire at 194.

### Forced movement

Use a full report even without a request. Jump results precede reliable boundaries.
A forced ground start can resolve a disputed grounded sample. An airborne start
cannot. Preserve the flight's identity and residual fall during owner replay.
Only newer reports can restore position. A late start can still supply historical
jump evidence. Use the reported tick for owner freshness and lastSnapshot only for
movement acknowledgements and snapshot pages. Area changes reset both histories.
No interpolation of the owner for cast validation and no new range exception.

In the isolated force build before combining the input work, Studio Pair
started 4.75 yards apart at x = −5 and −0.25. The delayed
victim went directly to x = 4.75 in frame 102 (first frame after the press
numbered zero). Before 103 the server was at 2.75, owner body and picture
at 4.75 and observer at −0.25. Beam on 103 reached the server on 114. At
the partial wall the same press worked from x = 21.6667 with the owner still
shown at 20.6042. The attacker's first Lunge after open server settlement
failed locally even direct, with a displayed gap of 6.75 and physical 9.75.
Under delay the displayed gap was 4.75. No packet in either case in that build.

In the combined build the existing travel evidence permits a single
submission for that disputed minimum range. Check the first key through
receipt, answer and final position in forceonline. There is no retry or
extra displacement clock. The late picture can still skip the visible shove.

### Combined playtest controls

Against b556010 the 42,000 server movement records, 528 submission cases and
80 ordering cases match. Of 254 file controls, 238 match byte for byte.
Eight traces match after substituting just the independently calculated
eight layout bytes in each of two Hello messages. The two offline rematch
changes are the old text and fourth picture after R, identical to the
separate practice correction. For each set both picture streams of Impale
and the victim's audio change with the shove, matching the isolated force
recordings. The other 34 streams are identical. Keep the original references.

In Studio script, an event at (t − 0.5) / 60 follows t complete frames.
The rematch test resets on frames 280, 560 and 840. The last reset at
840 gives a dodge on the third Slash. The next one lands and lights the
button. Resetting at 839 would seed a different round. The test also
checks a paid Lash before the wind-up and a refused Lash during it.

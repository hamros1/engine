# What made the fighter move like a ninja?

[Research guide](../guide.md) · 20–21 December 2026 · Movement studies, separate from gameplay approval

The player's complaint was specific. The backward Lunge looked like a fast backward walk. The forward charge covered the distance but lacked an obvious source of force. A player should recognise ordinary footwork, a self-directed Dash, a tendril pulling the body, and a hit carrying a victim away. Someone watching should be able to say which escape the opponent still has.

## What to preserve

- Input, contact, collision, facing, and the moment control returns belong to the simulation. An animation cannot buy a longer jump, a turn delay or a later hit.
- Ordinary strides follow travel actually achieved after collision. A wall should stop the legs. A reconciliation offset, correction or replay must never count as a new stride. Keep the existing [grounded stride evidence](../../audit/audit-7-animation.md#grounded-stride-in-fights).
- The [shared control sketch](controls.md) explored air steering and wall kicks. Read [the jump investigation](../../audit/movement-investigation.md) and [the movement audit](../../audit/movement-foundation.md) before changing either. An airborne collision, an ordinary fall and a voluntary takeoff need distinct evidence. Landing association across server steps remains deferred.
- Keep a separate combat pose over the moving legs. Test an instant attack on the reversal frame and a wind-up interrupted before contact. Preserve sound, target selection, action markers and the view from behind. Keep [equipment and visual anatomy](anatomy.md) replaceable.

## What the prototypes showed

These are observations from isolated previews. Distances are in yards. The measurements compare particular runs, poses and rig geometry. They do not set new game constants.

| Study | Finding | Decision |
|---|---|---|
| Jog, crouch, sprint, jump | Speeding up the crouch made the cadence implausible. The Quaternius NinjaJump start lasted 967 ms, longer than ordinary flight. The compact airborne shape and stationary compression read well. In the first running landing the sole was 0.0035 above ground at contact and crossed it a frame later. | Keep the compact silhouette as a candidate. Align preparation to physical contact. Revisit moving landings and retargeted KayKit strafes. |
| Compact arms against swept arms | In the exchange on `943c940`, the closest measured forearm to lower-back axis was 0.303 compact and 0.263 swept. The sprint alone ranked them differently. Forward support slip at the 95th percentile rose from 0.0078 to 0.0229 with the candidate legs. | Prefer compact opposition for combat. Try swept arms in sustained travel only. Check actual blades and lower-back tendrils before accepting either. The rig proxies cannot certify clearance. |
| Terrain and observers | Ramp soles reached −0.121 and −0.044 at contact. A glancing wall left the sole 0.031 high. The observer heard 17 steps against 11 in the control while the owner had 14 with either candidate. | Test ramps, ceiling strikes, partial stops and interpolation. A cue needs real support. More markers alone prove little. |
| Custom left and right reversals | On ten cuts the pair held four samples from first support in ten cases, versus three for compact. Continuous support from before the reversal survived in only four. Some airborne feet came back too quickly. | Retain separate support-side poses for study. Reject the pair for production. A stable landing can hide a gap during the exchange of feet. |
| Shorter catches and independent settling | The largest approach step on cuts 35 and 60 fell from 0.218 to 0.148. The median peak stop slip fell from 0.1713 to 0.0027. Only four cuts kept continuous support. | Keep the measurements. The stop alone looked convincing until the next movement. |
| Restart and strafe | At cut 75, forward restart after five still frames produced a sole step of 0.409. A left strafe kept both feet low for all 49 samples. A pillar changed the direction of actual travel. | Reject the stop. A forward projection alone misses lateral movement. Include starts after one, five and twenty frames and a fresh Slash. |
| Actual travel with immediate release or blending | All 90 restarts responded immediately. Blending repaired some forward transitions but a fresh plant slid 0.351 in one frame and the left knee moved 0.441. Nine right runs hid the player for part of the shot. | Reject both releases. Check shared support intervals and camera visibility before treating lower average slip as progress. |

A test should include a player reversing either foot at full speed, a strafe through a glancing collision, a jump with a moving landing, a second change during recovery, and a real attack overlapping each. Compare at gameplay distance and normal speed before close inspection. A visible delay, lost attack, duplicate footfall, or apparent extra reach disqualifies a candidate.

## Dash, Lunge and knockback

Use [the current controls and comparisons](../../ROADMAP.md#dash-and-lunge). Dash takes the direction at key-down. Lunge commits to an enemy's position at launch. Show the difference in the source of the push, the torso and the catch on arrival. For Impale, the **victim** travels. Neither a retreating caster nor a sliding victim should appear to be sprinting backward. Both versions of Impale currently shove. A shortened shove near a wall changes the pursuit opportunity.

The queued Dash experiment on `b556010` illustrates why a visual fix can change combat. In a 60 Hz delayed replay, Beam ended and the server launched Dash on 190. The server first travelled on 191. The owner received the launch on 196 and the first covering snapshot on 199. The reviewed owner moved on screen from x = 6 to 14 in one picture. At that point the server was at 10.8 and the observer still showed 6.

An earlier forecast moved the owner before Beam ended. In a refusal case Bind stopped the server Dash entirely while the owner travelled 7.467 yards and returned. Across the changed attack schedules the forecast lost eight legal requests, avoided eight server refusals and recovered four legal requests. Reject the forecast. [Paired cases](../dash-after-d5a833d/Review.md) and [misleading combat feedback](duel-feedback.md) explain why individual requests matter.

### What the client can prove

The subsequent measurement pass left playback unchanged. The 312 schedules and 112 picture and audio hashes matched in that experiment. The extra history used 97,840 bytes per predicted owner before allocator overhead in the measured build. That history is an experimental cost estimate.

- At 196–198 the owner knew the launch but lacked authoritative positions for its first two steps. At 199 the snapshot covered input 177. Only inputs 178–190 reproduced the remaining 13 travel steps. Inputs 191 and 192 resumed control, and 193 was fresh. A later overlapping report cannot count those steps twice.
- With left held from 191, playing the old rightward path on receipt would cover the player's reversal. With Shard pressed at 197, the forecast would imply a 34-yard gap and discard a request the server accepted at 32.4. A visual history must preserve physical eligibility and submission.
- Review an unobstructed path, an opposing direction, a fresh attack, a wall, a refusal, a replacement, a stale report and re-entry for both owner and observer. Identify the path by lifetime and travel serial. Abandon stale evidence when a newer action contradicts it. Never replay a hit, landing, cue or displacement to make a gap look continuous.

The [combined playtest](../../audit/audit-14-prediction.md#combined-playtest-controls) resolved a separate first-key problem. In open space a 4.75-yard gap can become 9.75 after the shove, permitting Lunge while the displayed distance still looks too short. The first request gets one server decision. With 1.25 yards of room the gap reaches 6 and Lunge remains unavailable. Under delay a whole shove can still appear in a single picture. No new smoothing policy follows from these studies.

## Finding better motion

Read [the supplier survey and commission brief](animation-sourcing.md), [the library comparison](animation-shortlist.md) and [the test sheet](animation-evaluation.md). Request a paired pivot and an interruptible running landing at our actual speed before buying a full set. Recheck availability, prices and licence terms at the point of use. Keep the temporary sword and dagger for compatibility tests. No purchase, asset import or new animation is authorised by these notes.

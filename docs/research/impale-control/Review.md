# Impale and Harden · Control results

**Use the [blind viewing sheet](Watch.md) before reading the [answer key](evidence/key.csv).** The existing wind-up gives a real response window. The earned instant can be anticipated from the hand lights and approach. The first visible difference between spending and withholding arrived too late to defend reactively in every filmed pair. Whether people can use the earlier information remains untested.

## When a defence could land

Each number below is a frame within an 11-second clip at 60 fps, starting at zero. The server column is the frame in which the server applied damage or absorption. Hit means the attacker's animation marker in the specified client's view. These are separate clocks. Inputs are sampled before drawing the same numbered frame. The first key that could use a newly drawn cue is on the following frame.

| Opening, attacker first | First defender cue | Last useful Harden key | First failed key | Harden active on last success | Server hit | Defender trail | Hit, owner / defender |
|---|---:|---:|---:|---:|---:|---:|---:|
| Ordinary, direct | 211 | 300 | 301 | 301 | 301 | 295 | 301 / 301 |
| Ordinary, delayed | 223 | 301 | 302 | 307 | 307 | 307 | 313 / 313 |
| Instant, direct | 211 | 269 | 270 | 270 | 271 | 271 | 276 / 276 |
| Instant, delayed | 223 | 268 | 269 | 275 | 277 | 283 | 288 / 288 |
| Held to a later instant, direct | 211 | 599 | 600 | 600 | 601 | 601 | 605 / 606 |
| Held to a later instant, delayed | 223 | 599 | 600 | 605 | 606 | 612 | 612 / 617 |

The first cue is the ordinary draw and bar, or the larger three-stack lights. The ordinary controls above have no early shield. In the delayed early-shield recording the defender's ordinary contact moves to 316. The last useful key comes from separate trials with Harden available and no earlier use. The key must actually reduce Impale damage. The next key may still protect against other damage.

On the delayed line 78 frame intervals separate the ordinary cue and last successful input, about 1.30 seconds. The third stack comes 45 intervals before the last successful input against immediate spend, about 0.75 seconds. This is time to predict. It says nothing about hidden intent. At key 268 the shield reached the server on frame 275. At 269 it arrived on 282 after damage on 277. A single fixed latency subtraction would miss that boundary.

**Matched prefixes.** The instant spend and the hold without Harden match through frame 270 directly and 282 with delay in the defender's uncompressed image checksums and stereo audio. The spend and later release with the same early Harden match to those same frames. On the attacking client the first pixel difference is at its own press on frame 270 in both cases. The defender's first difference on 271 or 283 cannot inform a successful press at 269 or 268. See prefix measurements. Video compression can introduce small differences.

## What the shield actually bought

Start with 100 Energy. Both select each other. The defender sidesteps to keep the hands visible. Rend on input 30, Slashes on 90 and 150. The ordinary route plants on 210 at 4.642 yards. The instant routes land Slash on the third beat, advance on frames 246–259 and stop at 3.214 yards. The shared approach applies to spend and hold. There is no new pose or hint. The measured critical and normal rolls are outcomes of this sequence, not a balance comparison.

| Input after the opening | Server outcome, attacker first on both links |
|---|---|
| Ordinary Impale at 210 | Started at tick 252 and landed at 342 for 7,912 critical. Harden pressed at 255 blocked 5,700, broke and left 2,212. |
| Instant at 270 | 35 Energy at tick 312. The 5,177 hit was fully absorbed with the same early defence. Swings took the last 154 and 369 before the shield broke. |
| Withhold while in range | Three stacks persisted. No ordinary bar, thrust or Impale impact. Auto swings and Rend continued. |
| Fourth Slash at 270, try Impale at 330 | At tick 372 the shared cooldown had cleared. The server refused the 35 cost at 20 Energy. Both views kept the three-stack lights. Only the owner saw the Energy error. The defender cannot infer a rejected press from an absent thrust. |
| Withhold through Harden, press at 600 | Harden expired after 300 ticks, at tick 597 directly or 596 delayed. Main hand 998, off hand 154 + 189 + 171 and Rend 638 saved 2,150. Unused capacity was 3,550. A later bleed tick dealt 638. The thrust landed 45 ticks after expiry for 5,102, with 100 Energy before spending, still in reach and 210 or 211 ticks before bonus expiry. Harden was still on its 30-second cooldown. |

The attacker gave up 5.5 seconds between possible and actual presses and stayed in reach. The defender did not retreat or force a different choice. Early Harden still prevented useful damage. Saving it for the later hit prevented 5,102 in the matched late-defence trials. The 2,952 difference concerns this fixed exchange. No claim follows about which strategy wins in free play.

## Why same-step inputs differ

The server collects commands in seat order in area.d. In step.d commands run before updateCast. In cast_.d an admitted instant launches immediately. At simultaneous key 288, both commands reached frame 289 directly or 294 delayed. Attacker first gave 5,177 lost health. Defender first gave 5,177 absorbed. For ordinary start 231 and Harden 321, both reached the finishing frame 322 directly or 327 delayed. Both orders absorbed all 5,108. These shifted probes give actual ties on both links. Equal key times alone do not guarantee simultaneous arrivals.

With seats reversed, the ordinary and instant deadlines were 300 and 270 directly, 299 and 275 under delay. The later instant deadline was 600 on both. Swapping seats also swaps which seeded stream each role gets. The reversed delayed ordinary roll was 5,108, so compare to its own unshielded run. [All deadlines](evidence/deadlines.csv) · Timing sweeps

## Limits and decision

**Drop the guard experiment** if blind viewers distinguish the held bonus, ordinary draw and actual thrust at game speed from both cameras and live defenders can adapt Harden timing on rematches under delay. Look for an ordinary reaction that changes damage and an informed choice to save or spend against the instant. Never score a correct guess at identical hidden intent as recognition. A useful early shield, late transport or already resolved instant gives no independent reason to change a pose.

Human judgement is outstanding. In live rematches, let both players vary their timing and position, switch roles and explain what they saw and gave up before replay. Check actual presses against server activation and damage. Recognition from footage alone cannot establish that the player could act in time. No recommendation for a new pose follows from these recordings alone.

**Timing caveat.** All filmed Impale hit markers and impact flashes coincided in each respective view. In 42 additional delayed view traces the flash followed the marker by 1–7 frames. For example, in m-pair323-323 the owner marker was at 335 and the flash at 342. These logged fields do not establish the cause. The server ruling remains the deadline. Differences

## Evidence and scope

Detached 943c9407ab215d25d3e3527e70f26f2a4419e2e2, stock free assets, original held equipment, camera, inputs, contacts and server rules. A disposable archive used Movement 2's stock recorder approach with two real Studio fights, Gate, Matches and a memory link. The simulated connection uses 100 ms each way, no added jitter, 2% loss and 100 ms retry with seeds 31 and 32. The 868 timing runs are related deterministic probes. The 14 filmed scenarios each have two synchronized 960×720 perspectives and separate game audio. Each camera was rendered in a separate pass and checked against the same events and both client traces. The films cover the attacker-first order. Both orders have per-view measurement traces. No human play, live internet, monitor delay or alternative assets were measured.

[Answer key](evidence/key.csv) · [Both camera cues](evidence/cues.csv) · [All damage and absorption](evidence/damage.csv) · Harness, exact inputs and logs (external) · Frozen checks (external)

The frozen check suite passed. Its comparison with origin/main flagged the baseline's existing reductions to the animator and area line limits in tools/approved.txt. The checkout and production files stayed untouched.

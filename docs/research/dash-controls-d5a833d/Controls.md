# Directional Dash · frozen no-Dash side

[Five-minute solo route](Solo.md) · [Decision rows](Decisions.csv) · Paired inputs · [Trace and replay notes](Methods.md)

**Run the delayed pillar pair first on A’s build.** Verify its no-Dash pass, then add only the real Dash at the movement press in each branch. Keep the same direction, release and Lash key. Look for two distinct results, a sight denial preserving Lash and a successful interrupt costing Lash. Check the first cast's outcome before judging the final position. Continuing to hold forward after a burst can cause an overshoot. No Dash appeared in any control.

Frozen main `d5a833d`, free Court, 60 steps/s. For each client path the two seats agreed on the events below. Direct and delayed use one battle seed. Delay is 100 ms each way, 2% simulated loss, 100 ms retry. “Seen” means the client model at the start of the named tick. A key, a local refusal, a server start and a launch are different events.

## 1 · Pillar

Melee (10, −2) faces 135°, caster (2, 6) faces 315°. Gap 11.314 yards. Neither uses Lunge. Both retain it, so this controls for **withholding** it. Caster presses Infest 0, Shard 74/148/222, Harden 200, Beam 300. Three successful Shards prepare the 61-step cast. Melee starts 15 steps after the first enemy bar and releases 69 steps later. **W+E** runs north. **W** closes with a single Lash key 45 steps after the cue.

| Event | Direct | Delayed |
|---|---:|---:|
| Server Beam start → visible to melee | 301 → 302 | 306 → 313 |
| Movement press → first server movement → seen by caster | 317 → 318 → 324 | 328 → 337 → 348 |
| North, first blocked sight | 358 | 377 |
| North, distance run by cast resolution | 5.25 yd | 3.62 yd |
| North, server result | 362 refused, sight lost | 367 hit for 5,822 |
| Close, Lash key | 347 locally out of range | 358 locally out of range |
| Close, gap at Beam hit | 6.06 yd at 362 | 7.70 yd at 367 |
| Close, first Lash range shown → first server reach after movement | 372 → 372 | 384 → 391 |

North clears the direct deadline by four steps and misses the delayed deadline by ten. Direct refusal retains all three stacks. Caster may turn the corner and try again once sight returns. A fired Beam starts eight seconds of cooldown, nominally through 842 direct or 847 delayed absent reset. The closing route takes 5,885 direct or 5,822 delayed. Neither Lash request reached the server. At first reach Lash is unspent but this Beam is over. The delayed range indication leads physical reach by seven steps. A new press would still need delivery. No claim about its exact admission tick.

## 2 · Three-yard chase

Melee (−10, −3) faces east and holds **W**, caster (−7, −3) faces north and holds **E**. Both run east from 0 to key release at 60. Reach exists at 0. Opposing movement first shows at 6 direct and 21 delayed. After the Bind input step 30 both have gained 3.50 yards direct or 2.68 delayed. The gap stays three. **4** is accepted and roots at 31 or 42. The first step with the root ends at 2.88 yards. Melee sees the root at 32 or 50. Bind's one-second global gives a nominal next ordinary action at 91 or 102. Caster can still cast while rooted. A full undisturbed root would expire at 271 or 282, beyond the recording.

For the comparison, use the same matched directions, then check whether the root still lands and who has an answer left. At the delayed press the melee picture shows just 0.68 yards despite three on the server. Avoid inferring extra ground gained from that picture.

## 3 · Saved lateral exit

[Original recatch](../depth-design/Dash.md) reproduced with all 400 original event rows identical across both orders. This is the deterministic game step. There is no separate client or delayed packet trace for this route.

Seed 801, melee (−14, 1) east and caster (−5, 1) west before steering. Caster-first order. Both Lunges fire at 252. Pin lands 1218, caster recoils at 1260, stun expires 1338. At 1344 melee launches from 18.43 yards. The first displaced sample reaches the controller's delayed observation at 1360. Its next steering pass is 1362. These are derived observation times, **not** screen timestamps. At 1366 the gap reaches 4.62 and a swing deals 691. Rend lands at 1368 for 222 at 4.10 yards. Caster moved 2.80 yards from the pursuit key through step 1367. Shard fired at 1356 and lands at 1374, earning the prepared bonus. Next nominal caster global opens at 1429, melee’s at 1428. On the next attempted exchange at 1434 Beam starts and a lethal Slash ends it the same step. The next Lunge deadlines, 2160 and 2244, are never reached.

Keep anticipation separate from reacting at 1362, just four steps before contact. In melee-first order, melee already spent the second Lunge at 900. Do not copy the other order's catch into that replay.

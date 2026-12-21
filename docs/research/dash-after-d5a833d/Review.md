# Directional Dash · two answers and a lost Bind

> Historical Dash test, before the facing correction. Check [current travel rules](../../audit/audit-14-prediction.md#directional-dash) before reproducing a refusal.

**Keep the independent Dash for playtesting. Reproduce the delayed facing refusal before interpreting chase results.** Both specs gained an actionable choice here. The exact timing of the movement release can reverse the result. These are scripted tests of A's actual uncommitted build, with its own no-Dash controls.

[Facing failure](Facing.csv) · [Pillar](Pillar.csv) · [Chase](Chase.csv) · [Recatch](Recatch.csv) · [Inputs, versions and limitations](Methods.md)

## 1 · Pillar against prepared Beam

Melee (10, −2), caster (2, 6), pillar (6, 6). Same keys including the release, adding F at movement start. Both Lunges withheld. On the delayed link the server starts Beam at 306, melee sees it at 313, presses movement at 328 and predicts motion immediately. Dash actually starts at 334. Both seat orders agree.

| Route | No Dash | Add F |
|---|---|---|
| Delayed north | Hit for 5,822 at 367. Cover at 377. | Sight blocked 342–375. Beam fails at 367. Keep Lash. |
| Delayed close | Lash refused locally for range. Hit for 5,822. | In reach 345. Lash key 358, server interrupts 364, **three steps before release**. |
| Direct north | Cover at 358. Beam fails at 362. | Blocked 326–359. Sight reopens 360. Hit for 5,885 at 362. |
| Direct close | Lash refused locally. Hit for 5,885. | In reach 329. Lash key 347, interrupts 348, 14 steps early. |

The direct north Dash ended exactly at (10, 6) on tick 332. Continuing to hold W+E carried melee out of cover to (10, 9.5) by release. Delayed movement ended the burst at the same place at 348. Melee was still screened at (10, 8.22) at release. The benefit here came from occupying the right place **at the check**. There is no dodge effect. A shorter hold could help directly but was not tested.

Breaking sight preserves Lash and leaves the caster's preparation intact. The close interrupts Arcane for five seconds and costs 25 Energy and ten seconds of Lash recovery. Both spend Dash for 15 seconds. The opponents never faked, changed angle or used Lunge in this pair.

## 2 · Three-yard chase

Melee holds W east. Caster strafes east with E. Both press F at zero for the matched pass, Bind stays at 30. Both Dashes launch at 1 direct or 7 delayed. **The server gap is three yards at the key in all four matched cases.** Direct Bind roots at 31 with or without Dash. Delayed walking roots at 42.

**Delayed matched Dash loses the key in both seats.** At tick 30 melee sees its own x = −0.173 and caster x = −1.125, about 0.95 yards behind. The server has −1.067 and +1.933, three yards ahead. The local result is `56 notFacing 0`. No request reaches the server. The displayed ordering recovers at 34. No retry was added. This is a local spatial check failure under mixed view timing. It gives no evidence that the caster legitimately beat Bind. [Adjacent samples](Facing.csv) · Full events

Caster alone opens 9.25 yards direct or 9.37 delayed by the Bind press. Melee alone goes past the target. Holding until 15 steps after the first visible burst sample restores facing reach at 34 direct or 52 delayed, too late for the fixed key. Saving is viable as pursuit, with no demonstrated Bind on that schedule. One repeated route and link cannot establish a failure rate.

## 3 · Save the sideways escape

Replay of seed 801, caster first, through the real game step. Melee Lunges at 1344 after the second Pin and recoil. Gap is measured at the end of 1368. These are **fixed opponent commands**.

| Caster action | Gap | Server result |
|---|---:|---|
| Original strafe | 4.10 yd | Swing 1366, Rend 1368 |
| Same strafe plus F at 1345 | 10.31 yd | Neither connects |
| Same strafe plus F at 1362 | 6.93 yd | Neither connects |
| Turn due south at 1345 and run | 3.59 yd | Swing 1364, Rend 1368 |
| Same south turn plus F | 9.36 yd | Neither connects |

In all three Dash branches the Shard at 1356 still fired. The caster began Beam at 1434 with 2,388 HP while the fixed Slash failed for range. Without Dash that Slash killed the caster. The replay ends there. No claim about finishing Beam or winning. Melee-first had already spent Lunge at 900 and offers no equivalent recatch.

**This corrects the earlier estimate.** Even a launch only four steps before the original swing disrupted contact. But 1362 is the controller's next steering pass after the first changed sample reaches its observation buffer at 1360. There are no clients or packets in this replay. A hypothetical 250 ms response plus 100 ms each way from 1344 reaches 1371, after the original Rend. Treat 1345 as anticipation and 1362 as a scripted opportunity. Neither proves unaided reaction.

**First human check.** With F, compare releasing the direction in cover against holding it through Beam. Then choose the closing route and check whether Lash actually locks the school. Use the [solo route](../dash-controls-d5a833d/Solo.md) for feel only. Switching windows cannot reproduce the timing above.

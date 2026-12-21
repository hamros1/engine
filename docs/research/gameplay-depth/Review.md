# Living Weapon duels before mobility

**Keep the timing and positioning tests for human play.** Melee gained 89 wins in 840 matched starts by changing only the Lash decision. The caster could punish both an early interrupt and a predictable wait. Holding Impale paid off when melee kept the opponent in reach. The clearest weakness was the number of moving fights that ran out of test time with neither player dead.

This is evidence from scripted play on merged main `5649513`, level 80, real free-set rows and Court collision. The stationary duels and route tests used the game step directly. The short timing tests ran two actual clients through the server and used their displayed bars. All comparisons reversed player order. No balance or mobility changes. [Methods and replay](Methods.md) · [Decisive ticks](evidence/Moments.csv) · Harness and raw records (external)

## Does reading the opponent pay?

At three yards the caster began first. Melee opened one second later. Seven caster plans crossed with two Harden timings, both seats and 30 new seeds gave 840 starts per strategy. Both fixed and responsive play could check their own cooldowns, Energy and earned stacks. The fixed player had no opponent cues. A win required the other player dead and the winner alive within 25 seconds.

| Confirmation on seeds 131–160 | Melee wins | Caster wins | Neither won | Melee wins first / second |
|---|---:|---:|---:|---:|
| Spend instant, Lash at tick 405 | 663 | 177 | 0 | 341 / 322 |
| Same, retry for one second from 348 | 670 | 170 | 0 | 334 / 336 |
| Same, retry from 405 | 678 | 162 | 0 | 349 / 329 |
| Spend instant, Lash after 250 ms of reaction time | **767** | 73 | 0 | 386 / 381 |
| Spend instant, require another 500 ms of Beam | 681 | 157 | 2 | 344 / 337 |
| Same longer wait, bank for Lash and respect Harden | 775 | 61 | 4 | 391 / 384 |

The quick response beat the best fixed confirmation result in 124 matched starts and lost the reverse comparison in 35. Across seeds it led 21 times, tied six and trailed three. It gained most against the genuine prepared Beam (106 vs 62 wins out of 120), barely gained against Pin (112 vs 109) and lost against early Beam priority (92 vs 98). A longer wait alone barely beat the timer. The combined strategy changed several decisions. Its narrow lead over quick Lash reversed in the earlier sample.

**One decisive exchange.** Seed 101, melee first, caster Harden at 200. Both spent Impale at 300 and pushed Beam back at 325. Reacting to the bar let melee interrupt at 375 as Energy recovered. On the fixed line Beam landed at 386, broke Harden, and Lash went off at 405. The first line won with 3,304 HP. The fixed line lost with the caster at 5,838. Later rolls diverged.

[Policy search](evidence/Policies.csv) · [Confirmation by opener and shield](evidence/Confirmation.csv) · [By seed](evidence/Seeds.csv) · [First matched set](evidence/Matched.csv)

## Can the caster bait Lash?

Yes. The table counts **server interruptions per 24 windows**, direct / delayed. Each pair used the same six combat seeds, seats and two link schedules. Direct schedules repeat identical conditions. Delay was 100 ms each way, 2% simulated loss. Melee preserved 25 Energy for Lash. The reaction model commits to a cue seen 15 ticks earlier. It can act after the bar disappears. No model could read the cancel decision.

| Caster key sequence, ticks after first Beam key | 250 ms | 500 ms | 750 ms |
|---|---:|---:|---:|
| Genuine prepared Beam | 24 / 24 | 24 / 24 | 24 / 24 |
| Cancel 10, retry 43 | 0 / 0 | 24 / 18 | 24 / 24 |
| Cancel 24, retry 43 | 24 / 6 | 0 / 12 | 24 / 24 |
| Cancel 24, retry 70 | 24 / 6 | 0 / 0 | 24 / 24 |
| Cancel 40, retry 70 | 24 / 24 | 24 / 6 | 0 / 0 |
| Pin, then prepared Beam 62 ticks later | 24 / 2 | 24 / 2 | 24 / 2 |

The last two fakes isolate cancel timing. On delayed seed 1 the patient player saw Beam at 313. With the earlier cancel the bar cleared at 337 and the second cast was interrupted at 438. With the later cancel, melee pressed at 358, the bar cleared at 359, Lash launched at 364 into empty space and Beam dealt 5,910 at 459. Both recast keys were at 370. Quick Lash beat that late fake before Escape. The subsequent recast could be locally refused under lockout. People may recognise or anticipate different timings.

**Energy makes the same cue worth different things.** Spending the earned Impale at 300 reduced quick interruptions against genuine Beam to 22/24 direct and 16/24 delayed. It also kept melee from biting on the 10-tick fake and caught the recast 24/24 on both links. Banked quick Lash failed against that fake even without a single delayed Lash miss. Direct included four avoided Lashes. Early pressure can also push Beam back. Neither tactic guarantees a fixed deadline.

**Follow-up Impale refusals depended on the tested setup.** With a 500 ms response against genuine Beam, banking Energy interrupted all 24 delayed casts. The server refused **0/12** follow-up Impales with melee first (swap 0) and **12/12** with melee second (swap 1). The harness assigns link schedules by seat (`line + i`). Swapping seats also moved melee from schedule 31 to 32 or from 59 to 60. These records cannot separate player order from link timing. The pooled 12/24 does not estimate a general failure rate.

On schedule 32, seed 1, melee second, the HUD showed 49 Energy at the key press on tick 358 while the server had 26 after Lash. At 364 the server had 28 and required 35. Single attempts make this costly. A human can account for the pending spend or retry. Separately, attempted Impales during Pin often failed locally. [Link results](evidence/Link.csv)

## Can a player recover?

- **Wasted Lash.** Harden on seeing the second bar after spending Lash saved 5,700 HP on average through the short window on each link, including damage from Infest. It commits a 30-second cooldown. On delayed seed 1 the second bar appeared at 358, Harden was pressed at 373 and Beam took 336 HP at 472.
- **Pinned.** In the separate 16 delayed runs on one link pair, Beam landed every time. Harden during Pin cut mean Beam damage from 5,992 to 292. Seed 1 saw Pin at 313 and Beam at 375, pressed Harden at 390, gained it at 396, left stun at 426 and took 163 at 429. Lash pressed at 433 was late. Direct, all 16 interrupted and the shield caught only later periodic damage. The link changed the cost of waiting.
- **Lost opener.** Giving the caster two uncontested seconds cut combined-strategy wins from 269 to 216 out of 280. The original fixed timer won 133 with that handicap. Four further fights ended in double deaths. Opening ordinary Impale with responsive Lash won 233. This tests lost time, HP and resource cycles together. It does not isolate a pure HP deficit.

## Spend, bank or hold?

On seeds 101–130, with the longer Lash wait, reserving 60 Energy before spending while Lash was ready raised wins from 690 to 730 out of 840. With quick Lash the same rule lowered wins from 765 to 704. Waiting out visible Harden alone raised longer-wait wins from 322 to 359 out of 420 with early Harden and tied 368 each with late Harden. Ordinary Impale pressure also had a place. It beat building first against Burst then Beam (116 vs 55 out of 120) but trailed against real prepared Beam (96 vs 112). [By opponent](evidence/Against.csv)

At rest with no Beam, 32 short windows per decision gave the following means. Each row had two avoided Impales. The shield can absorb swings and Rend instead.

| Decision | Impale damage through shield | Total shield used | Caster HP at tick 554 |
|---|---:|---:|---:|
| Spend at 300 | 2,889 | 5,700 | 17,028 |
| Guess expiry at 500 | 4,557 | 5,700 | 17,241 |
| Wait for visible removal plus 15 ticks | 5,438 | 4,819 | 16,360 |

Only about 668 extra HP came off the caster from the visible hold. Blind waiting actually left the caster healthier. Against Burst and backpedal, immediate spend launched 32/32 with one avoidance. The follow-up Bind could hit the global cooldown. Holding while standing, chasing straight, or continuing past a bound target launched **0/32** each.

Reacting to the slow with forward movement and Bind, then releasing forward 15 ticks after seeing Bind, restored **30/32** held Impales. Two direct Burst misses gave no slow cue and the script never chased. A person could see the retreat anyway. Adding Pin at 450 after seeing the root cut launches to zero by 554, but all 30 returned by 595 (direct at 573, delayed 589–595). Pin delayed this spend. The caster kept backpedalling and never tried another escape. Peak displayed versus predicted position separation reached 1.53 yards in the longer moving windows. The figures use authoritative distance and results.

## Can melee force contact?

From 20 yards with Pin saved until close and Bind enabled, leading a circling caster by up to 0.9 seconds reduced median first reach from 17.35 to 1.90 seconds and first damage including absorbs from 18.40 to 4.10 seconds. With a direction reversal eight seconds into the fight, following the last visible point got **zero damaging contacts in 40**, despite a median second in reach. In seed 1 Bind failed facing at 768 and Pin landed that tick. Leading found damage 40/40 and won 32. Reversing instead at 4.5 seconds left all 40 unresolved even with that lead.

Bind reversed value. Leading without Bind won 39/40 on the continuous circle versus 1/40 with it. On the eight-second reversal it won zero versus 32 with Bind. Straight retreat into a wall gave melee 37 wins. Stationary casting gave melee nine. Pursuit omitted Lash and moving casters skipped Beam. Many facing and range errors, exact steering and 1,786 unresolved fights out of 5,760 limit the conclusion. Melee can intercept these routes. A forced engagement against arbitrary kiting remains unproven. [Pursuit](evidence/Hunt.csv)

**Nine-yard Court rematch.** Reading the route and stopping behind the north pillar except when chasing south denied 228/324 qualifying Beams. Always stopping north denied 168, continuing north 108 and pre-aimed chase 60. On the northeast route sight broke 35 ticks after Beam began. Running on restored it at +116 before ordinary release at +122. Stopping held cover. South, adaptive Lash at +118 just beat ordinary Beam but lost to the earned +61 release. East and south both beat this defence with a short Beam. That four-tick margin is a direct simulation result only. [Court](evidence/Court.csv)

## Playtest priorities

1. **Before mobility**, randomise real Beam, early and late cancels with the same recast, and Pin. Swap players and links. Ask what cue prompted Lash or Harden immediately after each exchange. Record second attempts, the displayed Energy and actual outcome. See if players can punish a habitual wait, then adapt back.
2. Repeat the shield retreat with Burst misses and voluntary direction changes. Score usable contact, wasted Bind, total health after shield expiry and whether keeping Harden matters in the next exchange. Repeat the nine-yard south and northeast routes with real client delay.
3. **After mobility is independently available**, replay the same starts and steering choices. Track first damage, sustained reach, escapes, return to contact, failed casts and unresolved duels. Check whether path choice and defensive timing still change outcomes. No mobility variants were simulated here.

No ability is shown to be universally dead or dominant. The weakest habits were following stale positions, holding through uncontrolled separation and interrupting on a single predictable delay. Human reaction, learning, camera visibility and how often players choose these routes remain open.

# Strain and Overgrowth · three isolated playtests

**Keep the equal-credit version as the comparison. Hold all three out of main for review.**
Waiting helped in some openings and lost the fight in others. The shorter attack phase
changed melee mirrors without changing a single caster result in this sample. Paying the
attacker more made the resource less predictable from the opponent's meter and allowed
a nearly unanswered attack to fund an ultimate while the victim was still alive.

These tests used the combined playtest at `2923396`. See [the proposal](plans/B-strain.md)
and [references, alternatives and engine boundaries](plans/B-strain-evidence.md).
Only the baseline and two separate trials were built. None added Open Core, Last Stand,
Clash, a setting, movement presentation or changes to Pin.

## What was playable

- Both specs start empty. Actual hostile health removed counts once per victim,
  including auto attacks and periodic damage. No shield credit, overkill or stored
  excess over 100. Fractional points carry. Death clears stock.
- The owner sees confirmed whole points. Others see quarters at 25, 50, 75 and 100.
  Stored stages use lower-back tendrils or shoulder crystals. Activation uses a raised
  red fan and a chest glow, existing ground effects, and the Slice and Dice sound and
  icon. No dedicated crack. The caster cannot yet spend.
- At 100, melee can press 8 for an instant self cast. Pay 100 and start a 1.5 s global.
  No voluntary cancellation, extra cooldown, immunity or movement lock. A second paid
  activation replaces the first. The baseline raises damage dealt by 50% and damage
  taken by 20% for 12 seconds, including the global. A bleed keeps its outgoing snapshot.
- The isolated builds passed the full project checks, including tests on both asset
  sets, real health pools, two views, delayed replies, re-entry and periodic snapshots.
  The three sets of 960 scripted fights used the free set.

## Paired results

[All 2,880 observed fights](Strain-trials.csv) · [60 additional shield comparisons](Strain-guard.csv) · [Reading the columns](#reading-the-columns)

Each cell gives wins by the first melee policy out of 160. Parentheses give unresolved
fights with both alive after 1,800 observed steps. They are excluded from wins.

| Separate build | Opponent | Never spend | Try after 0.2 s | Try after 3.2 s |
|---|---|---:|---:|---:|
| Equal credit, 12 s | Caster | 29 | 37 | 52 |
| Equal credit, 8 s offence | Caster | 29 | 37 | 52 |
| 1.2 / 0.8 credit, 12 s | Caster | 29 | 34 | 47 |
| Equal credit, 12 s | Melee | 52 (48) | 79 | 93 (4) |
| Equal credit, 8 s offence | Melee | 52 (48) | 56 (5) | 77 (9) |
| 1.2 / 0.8 credit, 12 s | Melee | 53 (47) | 80 (3) | 89 (3) |

**Two delayed fights that disagree.** Three yards, equal credit, caster tries Harden
0.2 s after activation becomes visible. With seed 2 and melee in seat 1, immediate
activation left the caster on 6,278 HP. Waiting left melee on 1,268 HP instead. With
seed 5 and melee in seat 0, immediate won with 221 HP, waiting lost to 930 HP. The
first cast in each pair launched at step 578 or 758. Harden began at 603 or 783. Across
160 caster pairs, waiting turned 25 losses into wins and 10 wins into losses.

**The answer matters.** Against immediate baseline activation the caster lost 11 of
40 when continuing attacks and 5 of 40 when trying Harden on the cue. Across both
opponent types and spend policies, all 320 delayed launches presented the sustained
effect after 6–12 steps, median 6. Of 80 delayed Harden attempts in that policy,
78 launched within the activation global. The other two received no credit. Direct
gave 73 launches in the global from 78 attempts. Seeing client state is an upper
bound on how early a person might identify it. A 200 ms response was scripted.

## Test 1 · keep the liability and shorten only the attack

At 60 Hz a critical ordinary Impale landing 479, 480 and 481 steps after activation
dealt 11,787, 7,858 and 7,858. The incoming multiplier remained 1.20. A Rend applied
before the boundary retained 957 per tick after expiry, compared with 638 unboosted.
The raised fan disappears at 8 s and the chest glow remains through the vulnerable
phase. Both clients on both sets showed the two states. A human must still identify
that the remaining red light means exposure and decide whether to attack.

All 480 caster records matched the baseline. In mirrors the first side lost 29
previous wins and another 10 remained unresolved at the cutoff. With delayed seed 1,
seat 0, three yards and a Harden reply, activation on step 931 went from winning by
2,173 HP to losing by 747 HP. **Reject shortening as the default.** Try it again only
if people can recognize the boundary and deliberately exploit it. Simply extending
a fight beyond observation is weak evidence.

## Test 2 · change only who earns credit

The baseline gives both players one point per percent removed. The alternative gives
the attacker 1.2 and victim 0.8. Both effects again last 12 seconds. With 29,434 melee
and 26,953 caster maximum HP, dealing 13,477 and taking 14,717 reaches 100/100.
Dealing 16,172 and taking 10,302 yields 100/90 after clamping and displaying whole
points. One less damage dealt gives 99/89. On a matched practice replay, 8,661
dealt and 22,574 taken gave 99.91535 for melee. Pressing 8 was correctly refused.

With immediate melee activation in mirrors, the earlier meter won 46 of 56 when
the tested side filled first. Those same openings already won 48 times on equal
credit. Earlier access and a lead correlate. The extra reward did not reliably
turn a lead into a win. In the delayed seed 5 caster example above, activation moved
from step 578 to 537 and Harden from 603 to 562. The 221 HP win became a loss to
1,839 HP. **Reject changing credit now.** Test the lead from a second attacker
before giving the side already dealing damage faster access.

## Refill and defence

Pure damage with no return can fill the attacker at 22,461 of 26,953 HP in the
weighted trial. The victim has 66 stock. Equal credit would require the whole bar.
A separate server fixture dealt 5,391 to each of five enemies twice, paid twice and
renewed the effect after the first global. That checks the accounting risk. It
does not demonstrate that a legal attack sequence could do this in 1.5 s.

**Should melee eat the next hit to charge sooner?** Repeat the three-yard caster
fights with immediate activation and a cue-based caster shield. Change only one key.
Melee presses Harden at step 420. In 18 of 20 baseline pairs the shield began before
full stock. Forgoing it accelerated activation in six of those 18, yet never turned
a loss into a win. Shielding turned seven losses into wins in that subset. In delayed
seed 2, seat 1, shielding absorbed 5,700, moved activation from 578 to 667 and turned
a loss to 6,278 HP into a win by 5,562 HP. The other two cases were already full.
The shorter phase gave the same results. Weighted credit gave three earlier
activations when forgoing protection and no new wins from taking the hits.
[All 60 pairs](Strain-guard.csv) use the same caster response. This does not test
whether saving Harden for a later burst is better.

## Reproduce the comparison

Level 80, Court, first match mode. Start melee at (−5, −3), opponent east by 3
or 9 yards, facing each other. Both Tab. At nine yards melee tries Lunge at step
3. No continued pursuit after losing range. Step 0 follows 40 setup steps. Use
seeds 1–5, both seats, direct and 100 ms each way with 2% simulated loss. Keep
the link schedule attached to each role when seats change. Use the same input
policies in each build. Different attacks can consume different random draws.

- Melee starts Rend at step 6 then attempts Slash every 66 steps. At 12 or 192
  steps after confirmed full, spending policies pause competing globals, try 8
  and retry every 15 steps until confirmed. These are attempts, not cast times.
- A melee opponent uses the same opener. Caster starts Infest at 6, then uses
  78-step intervals, Beam on the first of every five intervals and Shard otherwise.
- Repeat with four replies. Keep attacking, Harden 12 steps after seeing the active
  effect, Harden 12 steps after own full, or try Pin or mirror Overgrowth 12 steps
  after the effect. Each reply is one key. An own-meter reply can anticipate spending.
  When the opponent never spends, two policies never trigger.

Both clients and the server used real commands. No controller consulted a future
input or hidden cooldown. The observation records health, stock, effect, attempted
reply and actual launch separately. Repeated inputs are possible. Neither these
counts nor the human questions establish a balance verdict.

An incremental build failed to load spell 2 when switching layouts for the extra
Harden comparison. All three builds were rebuilt with `dub build --force`.
The shield results come from those successful runs. Six independently rebuilt
samples per build matched the original matrix on final health, launch, timing
and replies. Those 18 checks cover the recorded fields only.

## Reading the columns

Match the same seven inputs across builds. `baseline` is equal credit with 12 seconds of both effects, `short` changes the outgoing window alone and `initiative` changes credit alone. Each build has 960 rows.

| Fields | Interpretation |
|---|---|
| `delay`, `swap`, `mirror` | 1 means delayed link, reversed seats, or a melee opponent respectively. A is always the tested melee. |
| `seed`, `gap` | Battle seed and starting yards. |
| `choice` | A never spends (0), tries after 12 steps (1), or tries after 192 (2). |
| `reply` | B keeps attacking (0), tries Harden after the cue (1), tries Harden after its own meter fills (2), or answers the cue with Pin or mirror Overgrowth (3). |
| `fullA`, `fullB`, `visibleA` | First full meter on the server for each fighter and first full meter on A's client for A. |
| `activated`, `observer`, `cue` | A's active effect on the server, its presence in B's client world and the sustained visual state on B's client. |
| `replyPress`, `shield`, `acceptedReply` | B's attempt, first active Harden and first actual reply launch. A press alone does not count as a launch. |
| `hpA`, `hpB`, `finalServerTick` | Remaining health and absolute server tick. If both have health left, the observation ended without a winner. |

Event columns use local step indices after warm-up. −1 means the event was never observed. The shield comparison uses `lag` for delay and pairs a run without the extra shield (`Bare`) with one that tries Harden (`Guard`). The endpoints are the remaining health of each fighter. `blocked` records absorbed damage.

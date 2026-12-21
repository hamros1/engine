# Delayed Pin • isolated rules comparison

**Reject this replacement for play. Keep the current stun.** A fighter already pursuing a stationary caster from nine yards escaped without changing direction, even through Burst. Staying still at nine instead of advancing left Lash out of reach, so there is a real penalty for waiting. At three, even successful control allowed Lash and ordinary Impale. The strongest new decision I found was whether to abandon a committed cast or risk losing it. A cast finishing exactly on eruption could still cost its owner an entire queued travel cooldown for zero movement. That is a reason to block activation independently of tuning.


## Reproduction and limits

Branch `codex/step-4d1-delayed-pin`, base `b556010a3e8f3a6916c8ada83f80de53d0c6d092`. Run `source ~/dlang/dmd-2.114.0/activate` then `tools/check.sh` from the attached worktree. Focused run from apps/studio uses `dub --skip-registry=all --vquiet test`. Numbers below are checked by assertions in delayedpin.d or calculated directly from those checked positions and deadlines. These are deterministic shared game steps. No packets, prediction, marker, client reaction, tendril changes or playable activation. No conclusion about human recognition, the best possible route, or match balance.

- In each gameplay block use both free and wow, level 80, first match mode, seed 1, both permutations of the two main actors and corresponding command order. Additional allies in team fixtures follow them. Movement uses normal Move commands and retained steering. Begin at (−5,−3) facing east with the opponent facing west at (+4,−3) or (−2,−3). Both start still. N is actual instant launch. T = N+60 at 60 Hz. Immediate placement samples before movement. T includes that step's movement, completed casts and queue launches. Aura expiry follows impact.
- Control loads the real tables. Candidate loads them independently and alters only Pin in memory. Change the stun mechanic and aura to root in Bind's DR group 3, keep 2,000 ms, add a 1,000 ms fixed delay and two-yard inclusive horizontal radius, append a target interrupt using the existing Lash effect definition with the school lock disabled. One payment of 882 Mana, 60-step global and 1,200-step own cooldown in both. The pursuit checks assert no second RNG advance or damage. Fast Beam uses three triggered real stack auras as setup. Ice Block and sanctuary are deliberately applied via trigger to test effects, outside a Living Weapon player's normal options.
- Matched control and candidate inputs cover pursuit, the slowed follow-up, stationary reach, ordinary Impale, Beam finishes and queued travel. The remaining boundary and failure fixtures isolate candidate rules. No alternate solver, ability ID branch in game, changed shipped row, or adjusted controls.

## Decisive steps

| Situation | Shipped stun | Fixed mark |
|---|---|---|
| West from N at nine, caster stays | No progress by T | 61 advances, 7.1167 yd gained, 1.8833 gap |
| Same, Burst legally launched N−73 | No progress by T | 3.5583 gained, 5.4417 gap. Outside reach after advance 68, inside after 69 at N+68 |
| Same slow plus fast Beam at T, Lash at N+69 | Beam completes N+121 and starts 480-step cooldown | Successful Lash 52 steps before finish, Arcane locked 300 steps. No mobility used |
| Stand still, Beam at T, Lash at T+1 | Stunned at both ranges | Rooted and able to turn. Three yards interrupts and locks. Nine yards fails range without paying |
| Ordinary Impale at three | No surviving cast from N or fresh start at T+1 | Cast from N survives T and launches N+90. Fresh start T+1 launches T+91 |
| Beam against Pin, normal 122 or fast 61 steps | Stun prevents completion | Due T deals damage and starts cooldown. Due T+1 stopped at T without lock or Beam cooldown. New Beam starts T+1 while rooted |
| Caster at nine finishes normal Beam on T, queues Dash or retreat Lunge T−1 | Stunned, no travel spend | Both launch after movement, then stop under root at original position. Serial 1, remaining 0, cooldown T+900. Still there T+121 |

The queued result follows phase ordering in both seats. Nothing here changes priority, refunds, or admission. A player could withhold the travel input, but the lost cooldown buys no displacement. The underlying decision at a Beam finish is real. A committed caster may accept a root to finish, while one tick later they lose the cast. Whether a player can distinguish that boundary is untested.

## Boundaries and failure cases

- First westward movement N+42/+43 clears, +44 stays. Under Burst +25/+26 clears, +27 stays. The last clearances require 18 × 7/60 = 2.10 or 35 × 3.5/60 = 2.04167 yd. One fewer gives 1.98333 for each. These are server advances, never reaction budgets. With Dash, four immediate steps clear and three fail. With forward Lunge, three clear and two fail. Late launches stop at the attained position.
- Eight backward and twelve forward steps to the west land exactly two yards away and are caught. Leaving and returning before T is caught. A different unit on the original spot is unaffected. At pillar centre (6,−6) free or (0,0) wow, start at offsets (−4,2) and (+4,2). Moving 1.4 yd south breaks head sight inside the mark. Return before T restores eligibility.
- With zero to three other Bind sources hitting the step after N, Pin's own durations are 120/60/30/blocked steps. Even the blocked case stops a running Beam without locking. Reset follows the last root by 900 steps. Allied repeated suppression remains a risk outside this single-eruption test.
- Immunity at launch then removed, or first gained before impact, prevents root and DR. Harden remains alongside the root. Sanctuary removes the pending shot. Shard kills the one-health source after 15 steps while a teammate keeps the match live. The pending mark disappears. Current hostility, life, sight and detection are checked again on delivery. No new facing or range check. Stealth alone and a same-due-list kill were not separately exercised.

**Review boundary.** The open chase disproves a need to change input on that route. It does not exclude other ways a moving caster could force a choice. Cover and already committed actions gave stronger interactions than pursuit. Do not spend on a marker or replace the stun on these results. Any reconsideration needs a repeatable advantage against active pursuit, a fair response to queues, then separate human and delayed-client evidence.

## Verification

Untouched and final full checks exited 0 with “all checks passed”. Log difference shows 251 → 252 files and 30 → 31 Studio test modules. Same 8 game and 7 server modules. Both end with the pre-existing tools/approved.txt notice from living_weapon_dash on b556010 relative to origin/main. No tools, data, existing tests, server transport, protocol or client edits. No replacement baselines. External instrumented client recording suites were outside this shared rules run. The first focused test compile passed a spell ID in place of its definition. This was corrected in the new test only. Subsequent focused runs and the full build passed.

The patch includes the untracked test. It matches the working diff byte for byte and passed a reverse applicability check. Eleven files, +597/−7 including 497 new test lines. Unstaged. Checksums (external).

# Directional Dash · what can change before a second tester?

[Original proposal](Proposal.md) · [Unmodified duel study](../duels-e951ef1/Review.md) · [Selected trace](Dash-trace.csv)

**Revise my deferral. I would test the agreed independent Dash next in isolation.** The strongest reason is a choice between taking cover and closing to interrupt during the same Beam. The strongest objection is that the caster can manufacture retreat range while melee is obliged to match every escape. Keep Lunge-only as the control. No result here establishes that Dash belongs in the final kit.

**Boundary.** Main `d5a833d` still matches the recorded `e951ef1` gameplay. Dash is absent. The agreed draft in `docs/DESIGN.md` and `docs/audit/living-weapon-numbers.md` gives both specs eight yards along movement in 0.25 s, off global, 15 s recharge, no stun break. Calculations assume clear, level, unconstrained travel at 32 yd/s over 15 steps, separate from Lunge. No immunity, overlapping travel, root escape or special cast permission assumed. A shared cooldown is a hypothetical later comparison only.

## Four ways to try to break it

**1 · Chase from three yards.** In [216 scripted starts](../duels-e951ef1/evidence/Melee.csv) with immediate pursuit, Bind and reactive Lash, melee regained reach after all 76 qualifying separations. Walls and imperfect routing matter. On an open line both can already sustain equal seven-yard/s travel. If caster Dashes straight away against a running melee, the gap grows to 3 + 8 − 1.75 = **9.25**. Both Lunges become legal by distance. If both Dash the same way together, the gap stays **three**. Both are spent for 15 seconds. That is the null case.

If the caster plants immediately, the runner is back inside eight about 0.43 s after departure and reaches five around 0.86 s, before a fresh fast Beam finishes. Melee can save Dash and threaten Lash. Caster can instead recoil after Dash, fake the plant or turn a corner. A pursuer expecting recoil can hold Lunge until the destination is clear. Test whether any read beats matching every time. A hypothetical 250 ms response plus 100 ms each way already misses that short Lunge window.

**2 · One cast, two exits.** Paper Court setup. Caster at (2, 6), melee at (10, −2), both Lunges spent, unobstructed facing, no control. Prepared Beam takes 61 steps. Suppose a decision reaches the server 27 steps after start. The remaining 34 steps buy just 3.97 yards of running. Reaching Lash requires 6.31. Even the shortest path into the sight shadow of the north-east pillar needs about 4.42 yards or more. The pillar at (6, 6) fits inside a radius-1.5 circle. Its tangent gives the lower bound 8 × (√(1 − 0.375²) − 0.375).

Dash north to (10, 6) and the pillar blocks release. Or Dash toward the caster, ending 3.31 yards away with 19 steps left to attempt Lash if funded and facing. A feint can strand the attacker. The caster can cancel to change angle or Pin the incoming attacker if still in sight and available. Mirroring north during Beam would require abandoning the cast. Compare against starting closer to cover and pre-moving. This is the best case for genuinely different play.

**3 · Control and targeting.** Full Pin lasts 120 steps. Earliest prepared Beam after it finishes at +121. A one-step margin cannot deliver eight yards of escape. Even one ideal Dash step is only 0.53 yards. A defender already on a sight edge might anticipate the boundary. Keep Harden during stun as the honest comparison. Against an ordinary Impale, leaving five-yard reach before the finish can work, while Bind can prevent an ordinary exit. Test whether running already suffices.

Beam and ordinary Impale recheck target, range, facing and clear sight at completion. Sideways motion in clear view gives no dodge roll. Turning can track a crossing. Burst checks its circle and sight at launch. A launched Shard retains its target through cover. Dash can deny the next shot, never outrun that one by distance alone.

**4 · Save Dash for the second pursuit.** [Recorded rows](Dash-trace.csv), seed 801, swap 1, case `r0m0c96b1p1f1k-1`. Both Lunges launched at 252. Pin at 1218, caster recoil at 1260, stun expiry at 1338, melee pursuit at 1344 from 18.43 yards. A swing landed at 1366 and Rend at 1368.

**Counterfactual.** Once pursuit fixed its destination near (−9.98, 11.26), moving south eight yards from (−11.55, 11.01) would leave about 8.4 yards to that endpoint if the caster stopped there. This assumes Dash was saved or last used by 444 and may cost the Shard fired at 1356. Running for 24 steps gains only 2.8 yards, insufficient even added to the 1.5-yard stop distance. A saved Dash could deny that Rend. Melee could save its own to follow or wait for the sidestep before committing. The caster would need to anticipate pursuit on the delayed budget above. Swap 0 had already spent melee Lunge at 900. Do not transplant this branch into that fight. A shared cooldown would forbid the late caster Dash after recoil.

## Decision gate

- **Now, solo or scripted.** Inspect the two pillar sight lines in separate windows. With existing tools check normal running, cast completion, a Shard already in flight and the same chase with earlier starting positions. Review both seats and the [false close at step 22](../duels-e951ef1/evidence/Moments.csv). Window switching cannot establish simultaneous responses. No new gameplay checks ran here.
- **Future playable version.** Compare no Dash, both matching, and either side saving it on identical routes and seeds. Swap seats independently of links, direct and 100 ms each way with 2% loss. Measure accepted keys, first visible warning, useful interrupts, lost shots, ground held, actual recatch and remaining answers at 15 seconds. Reject if earlier walking preserves the same decisions, matching wins across routes, reliable pressure permits endless escape, saved escapes are always erased, or only prediction errors create a benefit.
- **Humans later.** Can each player identify the opposing commitment, punish the wrong exit and change that answer on rematch? No trace can settle that.

Source trail on main · `data/maps/court/map_solids.txt`, `data/baseline/movement.txt`, `game/source/engine/game/{mapdata,space,travel,cast_,launch,step}.d`. The CSV contains unmodified selected rows from Replay.zip (external), `out/confirm-events.csv`. These moving cases used the game step. Delay estimates are illustrative. No Dash simulation or new game run.

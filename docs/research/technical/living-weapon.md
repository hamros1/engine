[Technical review at d5a833d](README.md#coverage) · [Current roadmap](../../ROADMAP.md) · Historical proposals, 21 December 2026

<a id="build"></a>

# Living Weapon · movement, power and combat

**Proposed implementation sequence**  ·  11 entries

Steps 4d1.4–6. The first design supplies distances and rules. Protocol choices, edge cases and implementation boundaries below are recommendations for approval. Start with Dash and test it separately from knockback.

<a id="M01"></a>

### M01 · Directional Dash · intent and key

**Server and rules**  In game.rules decouple target requirement from displacement. In cast_.whyNot keep target validation conditional, then run the first-step travel trial for every displacement. Resolve the requested horizontal vector without mutating state. Validate a nonzero, canonical input. Reject mismatched payloads and derive speed, duration and endpoint on the server.

**Client and delivery**  Read direction and quantised facing at key-down without taking the next movement sample. Freeze this world direction in the request, queue and prediction history. Target zero. Turning later changes facing only. Show cooldown on a movement indicator sourced from the same clock, with a matching rejection reason.

**Proof to request**  Queue strafe while facing east, turn north before admission. Confirm original vector, new facing and a fresh path from the launch position. Reverse packet order with walking and retry after focus loss. No extra jump or launch.

**Review decision**  Follow-up decision on 21 December. Hampus approved F, grounded movement, refusal without direction, no resource cost, a separate 15 s cooldown, the ordinary queue retaining direction and temporary Sprint feedback. No extra cooldown widget in the approved build.

**Evidence**  [Travel, steering and reconciliation](evidence.md#ref-motion) · [Index](README.md#coverage)

<a id="M02"></a>

### M02 · Directional Dash · movement and combat

**Server and rules**  Encode the optional direction with CastSpell and carry it through UseSpell and queued Cast. Validate in server translation and game admission. Reuse beginTravel, stepBody and sweep. Check current control, ground and first progress at execution. Charge once. Preserve ordinary replacement and cancellation. The first admitted voluntary path owns the body.

**Client and delivery**  Use the same calculation with Feedback and Mover. Include untargeted movement in the uncertainty test. Preserve eligible submission when prediction is withheld. Anchor matching starts and ends by request and serial. On re-entry restore remaining path. Remotes use TravelPoint and Track.

**Proof to request**  8 yd over 15 ticks at 60 Hz. At tick 6 expect 3.2 yd. Diagonal components each 5.656854 at completion. Try opposing keys, a wall at zero versus partial progress, ledge, water, jump, root, Lash during travel and both orderings with Lunge. Start both moves ready. Against Beam compare dashing to cover, closing for Lash and using Lunge to keep Dash. In an open chase compare matching Dash with saving it for a sideways escape. Repeat after Impale gains knockback. Record ground held and the next legal interrupt or escape.

**Review decision**  Recommend grounded travel with no steering, new immunity or automatic evasion. Preserve ordinary instant legality and the active wind-up. Test crossing sight before Beam completes and after a Shard already left. Separate local refusals and position corrections from weak choices. Reconsider the two buttons if they still serve the same purpose across those fights after the V03 motion comparison and knockback. One mirrored chase is insufficient.

**Evidence**  [Travel, steering and reconciliation](evidence.md#ref-motion) · [Index](README.md#coverage)

<a id="M03"></a>

### M03 · Throwing another unit · collision and priority

**Server and rules**  Lunge’s self-only launch branch returns before normal impact. Put the victim displacement on the landed-impact path instead. Freeze a direction at contact, validate the outcome once, apply damage once, then resolve surviving targets. Use shared sweep for grounded motion. Treat cast pushback in damage.d as an unrelated cast-time delay.

**Client and delivery**  A victim receives a server-originated path, independent of any local cast request. Current grounded-start reconciliation assumes a voluntary request. Add a typed forced origin and an authoritative movement boundary for the victim. Cancel matching obsolete predictions only. Never expose a hidden source through the packet.

**Proof to request**  Test the fixed 5 yd Impale and 10 yd Open Core distances, walls, lethal, immune, full absorb, zero separation, simultaneous pushes and landing during travel. No wall damage. Verify local controls resume immediately at stop.

**Review decision**  Decide ground versus arc, speed, root and stun, victim already airborne, competing travel, immunity and absorb. Recommend one deterministic winning forced path and explicit rules for interrupting voluntary travel. Do not silently drop a throw on an airborne victim.

**Evidence**  [Travel, steering and reconciliation](evidence.md#ref-motion) · [Index](README.md#coverage)

<a id="M04"></a>

### M04 · Impale knockback · spacing proof

**Server and rules**  Use one outcome group so damage and movement consume the same hit result. Preserve instant and wind-up contact and costs. Original design applies the throw to both versions. Resolve a surviving victim from its actual position when the hit resolves.

**Client and delivery**  Show the same hit and a separate displacement onset only when movement really occurs. Stop prediction of range on the corrected body. Refresh facing, legal range and cast advice independently of any hit flash.

**Proof to request**  Flat, motionless targets at 2 and 4.75 yd become 7 and 9.75 after a straight 5 yd push. The former is inside the Lunge minimum, the latter qualifies by range alone. Repeat into a pillar, during Bind and with Lunge spent.

**Review decision**  Reject a throw rule that moves twice on critical or miss processing. Test whether involuntary separation habitually punishes the successful melee player before trying the conditional alternative.

**Evidence**  [Spell admission, impact and queues](evidence.md#ref-cast) · [Index](README.md#coverage)

<a id="M05"></a>

### M05 · Strain · independent resource and thresholds

**Server and rules**  Add a typed secondary pool beside primary power. Calculate both gains from actual health removed and the victim’s maximum at damage time. Accumulate fractions deterministically, cap at 100 and debit once on ultimate launch. Batch outward display updates, preserve exact per-hit state for subsequent checks.

**Client and delivery**  Keep the current primary bar. Send a reliable owner baseline plus changes for the new pool. Send visible stages 25, 50, 75 and 100 to permitted viewers on change and entry. Reconcile tentative spends against a resource revision. Do not infer the final value by replaying particles.

**Proof to request**  With max health 10,000 a loss of 250 grants each eligible participant 2.5 before caps. Four such events total 10. Test split damage, overflow, periodic, hidden source, full absorb, overkill, simultaneous crossing and spend, and reconnect at 75.

**Review decision**  Propose fixed-point accumulation with carried remainder. Decide self hits, attribution after source death, respawn persistence and denominator changes. Exclude absorbed damage under the agreed first rule.

**Evidence**  [Resource accounting and health](evidence.md#ref-power) · [Index](README.md#coverage)

<a id="M06"></a>

### M06 · Overgrowth · transformation

**Server and rules**  Spend full Strain through the same launch transaction. Represent the 12 s window using timed damage-done and damage-taken modifiers. Invalidate modifiers on removal. Validate ordering relative to DoT snapshots and projectiles. Use a distinct form appearance bound to the aura.

**Client and delivery**  Display the authoritative active form even though the meter drains. Transition within the agreed half second. Persist ordinary equipment anchors, targeting volume and action clock. Restore in the middle of the form without replaying the launch sound.

**Proof to request**  A standalone 1,000 test amount before other defences becomes 1,500 outgoing or 1,200 incoming. With both sides transformed the multiplicative proposal gives 1,800. Check death during transition, expiry, dispel policy, aura replacement and joining late.

**Review decision**  Resolve snapshot versus live scaling on already launched attacks. Never apply the outgoing factor again during victim mitigation.

**Evidence**  [Resource accounting and health](evidence.md#ref-power) · [Index](README.md#coverage)

<a id="M07"></a>

### M07 · Open Core · targeted ultimate

**Server and rules**  Use the existing target, facing, range and sight rules for the base 35 yd, 5 s cast. Require 100 Strain at eligibility and launch. Pay only when it fires. Apply the audited doubled formula once, then the 10 yd victim throw on its approved contact. Exclude this spell family from Clash through data.

**Client and delivery**  Show a readable preparation, interrupt feedback and aim connection. The victim must see time left on re-entry. Keep target identity through launch. Distinguish cancellation, interrupted charge, miss and wall-limited knockback.

**Proof to request**  At a raw 5 s expect 300 steps before modifiers. With ordinary ranged reach, 35 + 2 × 1.5 gives 38 yd. Test just below, at and beyond this edge, plus the 35 yd centre-range alternative. Repeat with movement, loss of sight, Clash and failed final validation.

**Review decision**  Use normal modified times and school restrictions. The lane that can be dodged is an experiment with a different target contract.

**Evidence**  [Spell admission, impact and queues](evidence.md#ref-cast) · [Index](README.md#coverage)

<a id="M08"></a>

### M08 · Last Stand · a once-per-round threshold

**Server and rules**  Compare exact integers before and after each health loss. Require previous health at or above one quarter, positive new health below it and an unused round entitlement. Apply a timed gain modifier for 10 s. Store the entitlement at match-participant scope so swaps cannot farm it.

**Client and delivery**  Show an active aura, remaining duration and one onset tied to the activation. Restore from the baseline on reconnect. Keep the warning distinct from full Strain and lethal feedback.

**Proof to request**  For 1,000 maximum health, 251→250 does nothing, 250→249 triggers, 251→0 does nothing. Heal above threshold and recross. Test two hits in one step and swap under active effect.

**Review decision**  Recommend the triggering loss grants ordinary gain, then subsequent events are doubled. Decide outgoing and incoming scope and what counts as a round in respawn modes. Play independently before Clash.

**Evidence**  [Resource accounting and health](evidence.md#ref-power) · [Index](README.md#coverage)

<a id="M09"></a>

### M09 · Clash · atomic resolution of two casts

**Server and rules**  Insert a pair decision immediately before a qualifying cast would launch, after movement and legal completion checks. Inspect the live reverse cast by stable ID and reciprocal target. Require a positive wind-up and eligible tags. Resolve both resource and cooldown obligations together before either launch mutates the world. Mark both resolved once.

**Client and delivery**  Send a correlated outcome for both actors and end both bars. Keep original admission answers intact. Trigger one centre cue and the two server-forced paths. No fake damage, school lockout, ordinary launch cue or replay of spent procs.

**Proof to request**  At 60 Hz, compare separations 0, 14, 15 and 16 ticks. Reverse the rotating unit order. Test instant Impale, fast Beam, Open Core, a third interrupt, out-of-range completion, unavailable funds, two concurrent duels and simultaneous death.

**Review decision**  Decide precise inclusive edge, whether the second must be legal now, roll semantics, bonus consumption, GCD and queue disposition. Do not call stopCast twice as a substitute for settlement.

**Evidence**  [Spell admission, impact and queues](evidence.md#ref-cast) · [Index](README.md#coverage)

<a id="M10"></a>

### M10 · Round finish and audiovisual impact

**Server and rules**  Use terminal match state and the actual decisive event when one exists. Provide a cause identifier only to eligible recipients. A draw, timeout or objective score is distinct from a final blow. Never suspend simulation for the finish.

**Client and delivery**  Schedule the brief pose hold and dedicated sound only on confirmed terminal elimination. Apply accessibility scale. Stop on next area, keep UI input live and skip the flourish for an ordinary 6v6 death.

**Proof to request**  Check multi-kill, periodic lethal, no visible attacker, draw, repeated terminal delivery and joining after the result. Verify the match clock, requeue and input latency are identical with presentation disabled.

**Review decision**  A dramatic cue is acceptable only if it cannot misrepresent how the match ended.

**Evidence**  [Feedback and presentation](evidence.md#ref-view) · [Index](README.md#coverage)

<a id="M11"></a>

### M11 · Apparent contact, stun and Energy under latency

**Server and rules**  Keep immutable diagnostics for simulation step, action, handled movement, target, vitals change and reason. Distinguish the server’s state at the key from the state at evaluation. Report an actual cost revision with the launch if existing observations cannot disambiguate pending spends.

**Client and delivery**  Annotate likely stale proximity on visible departure evidence. Do not teleport an observer to the latest packet. Associate pending Energy with request and fold it when the authoritative debit is covered. Apply confirmed control to local eligibility promptly. A control event alone supplies no precise movement anchor.

**Proof to request**  Retain the 9 yd double-Lunge, Pin at 18 and 20 yd and Lash on lines 31, 59 and 97. Assert no valid press lost. Compare last rendered frame, button, request, rule evaluation, server answer and observer.

**Review decision**  Investigate independently. A smaller reversal bought by discarding a legal attack or a second hidden combat position fails the review.

**Evidence**  [Travel, steering and reconciliation](evidence.md#ref-motion) · [Index](README.md#coverage)

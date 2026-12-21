[Technical review at d5a833d](README.md#coverage) · [Current roadmap](../../ROADMAP.md) · Historical proposals, 21 December 2026

<a id="experiment"></a>

# Experimental roadmap · 19 independent comparisons

**Research only · unapproved**  ·  19 entries

Research branch 1b98009. No experiment is approved. Every card starts from the named control and changes one rule. Run the same positions and legal inputs before reversing roles. A surviving idea still requires approval. The source index preserves every original test and rejection condition.

<a id="X01"></a>

### X01 · Readiness and feints

**Roadmap comparison**  Compare the existing bonus cue with a compact blade at three stacks. Approach, then spend the bonus or hold it to draw Harden. Repeat without enough Energy. Give the ordinary wind-up its own shoulder draw.

**Server and rules**  Reuse the observed stack series, cast acceptance, launch and expiry. Send no false start. Expose a bonus only to recipients allowed to see its aura.

**Client and delivery**  Compare the present cue with the compact blade at three stacks. Drive shoulder draw from a real wind-up. Keep the instant contact marker and truthful affordability separate.

**Proof to request**  Approach with the bonus and insufficient Energy, hold, spend or let it expire. Ask the defender whether the hit was actually committed before showing the log.

**Review decision**  Reject confusion between ready and launched, any extra instant latency or a design requiring fake gameplay messages.

**State and delivery review**  Use current public stack transitions if visible. A new readiness packet is unnecessary. Derive compact versus committed pose from different evidence. Clear the first on expiry even when the ordinary cast continues.

**Counterexample**  The third stack can exist below the required Energy. Record how often the defender treats readiness as an incoming guaranteed hit. Use identical input and command traces in the visual control.

**Original rejection test**  Players mistake the bonus for a committed thrust or guaranteed ability to fire, the instant gains a delay, or the feint needs a false bar or hit cue.

**Evidence**  [Feedback and presentation](evidence.md#ref-view) · [Index](README.md#coverage)

<a id="X02"></a>

### X02 · Impact and the recipient

**Roadmap comparison**  Give Slash, Rend and Lash distinct gestures. Compare a clean hit, absorption, armour breaking and an interrupted Beam from both gameplay cameras. Repeat with sound muted and with another enemy casting.

**Server and rules**  Correlate hit, absorbed amount, shield removal reason and interrupted cast by ordered outcome. Add an explicit event relationship only if same-tick ambiguity survives trace review.

**Client and delivery**  Select distinct gesture and sound roles for Slash, Rend and Lash. Blend a brief local response without changing facing, feet or input. Preserve the next cast warning.

**Proof to request**  Compare clean contact, partial and full absorbs, break, interrupt and simultaneous second enemy cast with and without sound. Verify attack timing and target selection.

**Review decision**  Reject loss of control, hidden cues, unreadable outcomes or extra input delay. Do not equate every absorb with a broken shield.

**State and delivery review**  Use impact identity plus a typed cause on shield removal if the stream cannot distinguish depletion from expiration. Preserve the order of the hit relative to the interrupted cast. Suppress stale predicted reactions on refusal.

**Counterexample**  A fully absorbed hit can deplete the last shield point while a second player lands an interrupt. Allow both facts to be legible. A single “strongest reaction wins” animation can erase the critical distinction.

**Original rejection test**  Players still confuse the outcomes, a reaction implies control loss, or the effect hides the next warning, delays an input or masks another interruptible cast.

**Evidence**  [Feedback and presentation](evidence.md#ref-view) · [Index](README.md#coverage)

<a id="X03"></a>

### X03 · Light and heavy recovery

**Roadmap comparison**  Compare the current global cooldown with a shorter recovery after a light attack and a longer one after a heavy attack. Keep the pair's total time fixed. Try repeated lights, a missed heavy, a target switch and a chase.

**Server and rules**  Resolve action recovery from shared effective data where GCD is started. Keep the sum of an agreed pair constant in simulation ticks after rounding. Keep spell cooldown and off-GCD rules independent.

**Client and delivery**  Derive wheel and queue eligibility from the same deadline. Use existing acknowledgement widths only after checking ranges. A motion’s length cannot release the next attack.

**Proof to request**  Compare repeated lights, heavy miss, target swap, queue edges and haste. If the control pair takes 2G ticks the variant takes G−d and G+d with positive legal durations.

**Review decision**  Reject a dominant repeated light or fixed pair, accelerated full cycle through rounding, or a recovery that varies by animation set.

**State and delivery review**  Use one effective recovery deadline in queue admission, owner prediction and UI. Express any proposed redistribution in ticks after effective haste and floors. Check the actual pair total for each speed, including proc changes.

**Counterexample**  If the current minimum clamps the light half, the heavy surcharge alone slows the pair. Calculate both before selecting a trial value. Include light-light-light, missed heavy and duration rounding near the floor.

**Original rejection test**  Repeating lights wins regardless of defence, the same pair always wins, or the new timing changes which inputs work when a different animation plays.

**Evidence**  [Spell admission, impact and queues](evidence.md#ref-cast) · [Index](README.md#coverage)

<a id="X04"></a>

### X04 · Early Impale

**Roadmap comparison**  Use an earned instant Impale during the third Slash’s recovery at the usual Energy cost. Add exactly the time saved to recovery after the thrust. Compare an escaping target, a target holding Harden and a caster threatening Beam.

**Server and rules**  Tag one qualifying post-third-hit recovery with a source and original deadline. An eligible instant may consume that window once at normal cost. Extend its next recovery by exactly the borrowed ticks. Other actions cannot borrow them.

**Client and delivery**  Show the early option and actual later lock. When the third hit is uncertain, send eligible intent without inventing a confirmed stack. Restore the original deadline on refusal.

**Proof to request**  Illustration with GCD 60 and 18 left. Launch now and wait 78. Waiting 18 then acting and waiting 60 ends at the same tick. Test duplicate, interrupt, off-GCD and queue replacement.

**Review decision**  Reject if empty Energy makes the choice fictional, early always wins, or swapping target, cancelling or reconnecting erases the debt.

**State and delivery review**  Store the original recovery end, granting hit series and unused entitlement. Resolve eligibility through current cast and queue logic. If the owner predicts, confirm the revised end with the ordinary cooldown evidence or a single explicit delta.

**Counterexample**  At 60 ticks per recovery, a press with 18 left may end no earlier than old end plus 60. A queued ordinary action must not inherit the exception. A repeated packet consumes no second entitlement. Track third Slash plus Impale affordability at the exact press.

**Original rejection test**  Firing early always wins, no realistic opening can afford it, the time can be borrowed twice, or the next ordinary attack can start sooner.

**Evidence**  [Spell admission, impact and queues](evidence.md#ref-cast) · [Index](README.md#coverage)

<a id="X05"></a>

### X05 · Planted finish

**Roadmap comparison**  Compare stationary Beam with a mobile opening at the same total duration. Require a stop to finish, allow Lash throughout and keep the final warning readable on fast Beam. Isolate this from the stored Shard cost.

**Server and rules**  Define an absolute mobile-phase boundary at accepted duration. Keep the bar running and the spell interruptible throughout. Check movement at the boundary, every later step and completion. Never force a stop.

**Client and delivery**  Give owner and opponents a phase marker from start, duration and elapsed ticks. Reconstruct mid-cast. Resolve stop input evidence under delay separately from extending any deadline.

**Proof to request**  Compare baseline, ordinary and fast casts, a late pushback, landing, strafe and release one step either side. Preserve total duration. Check that the warning can still lead to an accepted Lash.

**Review decision**  Decide rounding and whether pushback extends only the end. Reject if moving always wins, players are auto-stopped or the visible fast window is unusable.

**State and delivery review**  Compute the transition from authoritative accepted cast ticks. If pushback moves it, publish the revised boundary. Otherwise the observer derives it from the original start and duration. Adopt one equality rule before experiments.

**Counterexample**  For a midpoint illustration, a 61-tick fast cast could allow 30 full steps then require 31 stationary. Test stopping one step before, exactly at and just after the transition. A local bar finishing before a buffered stop is inconclusive.

**Original rejection test**  Movement always wins, the game stops the player automatically, or an opponent who saved Lash loses the chance to act because the fast warning arrives too late.

**Evidence**  [Spell admission, impact and queues](evidence.md#ref-cast) · [Index](README.md#coverage)

<a id="X06"></a>

### X06 · Air steering

**Roadmap comparison**  Allow a limited turn during a voluntary jump. Try landing beside cover, reversing input and hitting a wall. Compare chasing on foot with repeated jumps.

**Server and rules**  Enable a bounded change of horizontal velocity only in a voluntary airborne episode. Carry the cause, remaining steering entitlement and collision constraints in replayable state. Derive a turn per simulation tick and preserve the collision-reduced speed cap.

**Client and delivery**  Predict via the same fly path. Store the start heading, accepted takeoff and known restriction boundaries. Reconcile from a covering snapshot without reconstructing a new leap from current keys.

**Proof to request**  Isolate the 3.695 yd late-direction case before changing steering. Try opposite key, wall, slide, zero speed, root release, fall, forced knockback and repeated jumps. Check for gain in open pursuit.

**Review decision**  Reject reversal of launch, velocity restored after impact, inherited steering on a fall or a universal bunny-hop advantage. Extra snapshot state has a real wire cost.

**State and delivery review**  Replay needs cause, original heading and remaining turn bound in addition to velocity. A heading and budget encoded as two u16 values already exceed the two-byte spare under worst travel if always included. Compare a typed alternative to lowering the mover count.

**Counterexample**  A per-tick turn cap alone permits cumulative reversal. Bound total deflection from launch too. Resimulate a late-authorized jump using its executed heading. Collision can remove steering authority and must not become a fresh launch.

**Original rejection test**  A turn reverses the launch, restores speed lost on contact, or repeated jumps beat grounded pursuit and escape without sacrificing control.

**Evidence**  [Travel, steering and reconciliation](evidence.md#ref-motion) · [Index](README.md#coverage)

<a id="X07"></a>

### X07 · Wall kicks

**Roadmap comparison**  Use a fresh press against a blocking wall to redirect one jump. Repeat on a seam, corner, glancing contact and forced knockback.

**Server and rules**  Have the collision query return eligible blocking contact, time and normal with deterministic ties. Require a fresh press in an eligible episode. Consume its allowance on the server. Distinguish scrape, seam, moving away and unsupported corner.

**Client and delivery**  Predict from the same contact evidence and action identity. Keep a single occurrence through recovery, focus and correction. Show genuine contact and launch at the wall. Remotes need the actual bend.

**Proof to request**  Replay glancing planes, seams, concave corner, repeated held press, rejected jump, late recovery, inaccessible roof, missing surface and forced movement. Prove a blocked kick cannot consume a later jump.

**Review decision**  Reject passive triggers, repeat climbing, routine knockback cancellation or unintended cover bypass. The existing deepest penetration alone cannot prove eligibility.

**State and delivery review**  Use a sampled press identity, collision contact generation and one used marker per voluntary flight. Report the accepted new velocity and first effective input. Do not overload a normal ground jump result if the owner cannot restore the spent marker.

**Counterexample**  The hardest case is a press sampled on a seam, then recovered late at a second wall. Reject resetting the budget on each normal. A collision correction can remove the qualifying contact and must unwind the cue exactly once.

**Original rejection test**  A scrape or held key triggers a kick, a single jump permits repeated climbing, or a player can routinely erase knockback or bypass cover.

**Evidence**  [Travel, steering and reconciliation](evidence.md#ref-motion) · [Index](README.md#coverage)

<a id="X08"></a>

### X08 · Shared tendril

**Roadmap comparison**  Bind occupies Lash until release or a Slash on the bound target. Try a real Beam, a fake, Lash before Bind and a second enemy casting.

**Server and rules**  Experiment A. A successful tether owns a capability lock on Lash by source, victim life and aura instance. Explicit release or qualifying Slash removes the matching hold and lock atomically. Only one grip may own the lock.

**Client and delivery**  Show the occupied limb and exact victim. A target swap retains the binding. Use an approved release action through normal requests. Clear a missing owner on baseline replacement.

**Proof to request**  Try a failed Bind, Slash on another enemy, first Lash then Bind, simultaneous release, death, dispel, breaking range and a second incoming Beam.

**Review decision**  Reject a universally superior reverse order or frequent accidental releases. Do not combine with X16.

**State and delivery review**  Use only the original grip’s application series for lock and release. A qualifying Slash is a transaction on that target, while a voluntary release requires its own approved control. A late removal for a prior series cannot unlock the new one.

**Counterexample**  An ordinary damage-break removal and a retrieval may both occur on that hit. They must free one hold only. Test a cancelled or missed Slash separately. Decide whether legal launch or successful contact retrieves before building.

**Original rejection test**  Lash before Bind sidesteps the trade in every matchup tested, or ordinary attacks repeatedly free a target the player meant to hold.

**Evidence**  [Builds, conditions and talent changes](evidence.md#ref-rules) · [Index](README.md#coverage)

<a id="X09"></a>

### X09 · Partial mobile casting

**Roadmap comparison**  Spend a stored Shard to move through Beam's opening half, then stand to finish. Compare full, partial and empty stores against a saved interrupt and cover.

**Server and rules**  Experiment B after X05. Define a distinct, deliberate mobile intent. Check and spend one stored shot atomically at the chosen activation moment. Preserve serial regen and Lash eligibility. Keep stationary opt-out free.

**Client and delivery**  Preview shot availability and phase. A request reserves at most once. Restore on refusal and show actual next charge. Do not debit from a key merely held across a tick.

**Proof to request**  Compare 0, 1 and 3 uses, last instant of recharge, regeneration proc, fake cast, interrupt, repeated input and crossing cover. Calculate remaining shots at the next real decision.

**Review decision**  Choose commitment point and refund policy first. Reject an invisible payment, a cost that always regenerates in time or no credible stop at the finish.

**State and delivery review**  Represent an explicit requested mode in a validated action variant. Hold a pending debit by request if predicting. Check availability at acceptance. A model that charges only at finish must reserve the shot during the mobile portion or it can be spent twice.

**Counterexample**  A stationary Beam must never buy movement because a direction packet arrived late. Test walking after a normal start and refusing a mobile start at zero uses. Count the restored shot arriving just before the next Shard.

**Original rejection test**  The moving start always wins because the shot replenishes before it matters, a saved interrupt cannot threaten the finish, or an unintended moving start spends a shot.

**Evidence**  [Spell admission, impact and queues](evidence.md#ref-cast) · [Index](README.md#coverage)

<a id="X10"></a>

### X10 · Situational Impale

**Roadmap comparison**  The wind-up pushes the victim away. The earned instant keeps them close. Compare a chase, a rescue and a wall with Lunge ready and spent.

**Server and rules**  Condition the impact throw on the launch’s captured wind-up variant. Use the same damage and hit determination. Never inspect a bonus that has already been consumed at impact.

**Client and delivery**  Show a readable wind-up throw versus a quick close strike. Carry the minimal variant with the impact if the cast record may be gone. Clear stale effects on a miss.

**Proof to request**  Compare chase, wall, peeling for an ally and a saved escape at both 2 and 4.75 yd. Repeat when Lunge is on cooldown. Check shield and control cases.

**Review decision**  Reject a single best variant across chase and rescue or automatic re-engagement against a saved escape.

**State and delivery review**  Carry the accepted wind-up variant in the execution record, including queued casts. Only a qualifying contact creates a forced path. Ordinary travel events can communicate the resulting push.

**Counterexample**  Stacks can expire, be consumed or be gained between start and contact. Querying the current aura would invert the variant. Repeat against a victim standing close to cover so no visible motion does not look like the wrong rule.

**Original rejection test**  The same version wins both pursuit and rescue regardless of spacing, or the throw guarantees another engagement even when the victim saves an escape.

**Evidence**  [Spell admission, impact and queues](evidence.md#ref-cast) · [Index](README.md#coverage)

<a id="X11"></a>

### X11 · Delayed Pin

**Roadmap comparison**  Warn at the target's position before a crystal erupts, interrupting and rooting a victim still there. Compare an alert runner, a slowed runner and a caster choosing whether to finish.

**Server and rules**  Lock a permitted ground point at the specified phase. Allocate a short-lived area event with owner, expiry and shape. At resolution test actual position, relation, collision and control eligibility, then attempt interrupt and root. Keep the normal Pin as control.

**Client and delivery**  Replicate the warning at creation, with remaining time on re-entry. Never follow the target after lock. Draw ground-conforming warning, then distinct miss or root and interrupt outcomes.

**Proof to request**  Run free, slowed, rooted and casting targets, corners, late visibility, expiry and caster death. Count server-valid exits from the first displayed warning. Test whether a moving target is ever meaningfully threatened.

**Review decision**  Choose original target only versus all eligible occupants, root break policy and warning duration. Reject inevitable hits on a free runner or passive evasion by every slowed runner.

**State and delivery review**  A warning needs an instance, origin, shape reference, lock and expiry ticks with a cancellation path and a current-area baseline. Use the same height and obstruction rules for warning and impact. Emit separate root and cast-interruption evidence.

**Counterexample**  A target can be standing above the marked point on another floor or immune to a root while casting. Resolve each eligibility explicitly. Count runners clear by the authoritative deadline, including the last movement step.

**Original rejection test**  An alert, free runner cannot clear the warning in live play, or even a slowed target escapes routinely without changing its intended action.

**Evidence**  [Geometry, effects and legal recipients](evidence.md#ref-zones) · [Index](README.md#coverage)

<a id="X12"></a>

### X12 · Stored casting progress

**Roadmap comparison**  Leave a vulnerable crystal after abandoning a partial Beam. Return and spend a Shard for a shorter cast, or let a pursuer crush it. Compare holding ground with relocating.

**Server and rules**  Turn a permitted voluntary cancellation into one bounded, vulnerable placeable with earned progress, owner and expiry. Consume it atomically with a stored shot on valid resume. Cap progress across cancellations and clear on match or life change.

**Client and delivery**  Show the object to allowed enemies, with a destruction affordance and owner resume availability. Rebuild remaining state on entry. Render the shorter cast from an acknowledged time.

**Proof to request**  Race destroy and reuse in the same step. Repeat cancel cycles, interrupt, relocation, simultaneous shards, target loss, hidden owner and reconnect. Verify conservation of time saved.

**Review decision**  Reject infinite banking, a mandatory camping strategy or a crystal nobody can see and contest. Requires a real world-object lifecycle first.

**State and delivery review**  First choose a destroyable unit, interactable or contact-triggered object. A real hit-point target also needs target selection, eligibility and destruction attribution. Prefer a single bounded contact object if the design is simply to step on it. Send create, remove and current state.

**Counterexample**  Race a valid return with destruction and cooldown expiry. Resolve one winner in the agreed order. No debit for an absent object. A resumed cast cancelled again must not preserve newly compounded progress.

**Original rejection test**  Repeated cancellations bank progress, camping the crystal always beats moving, or the opponent cannot see and destroy it before reuse.

**Evidence**  [Geometry, effects and legal recipients](evidence.md#ref-zones) · [Index](README.md#coverage)

<a id="X13"></a>

### X13 · Caster without Mana costs

**Roadmap comparison**  Track refusals and voluntary saving in a duel, prolonged pressure and, when available, successive fights with healing. Keep Shard recovery unchanged.

**Server and rules**  Evaluate a build variant removing only caster Mana costs, including percentage costs. Retain the pool and other interactions initially to isolate spending. Preserve stored uses, regeneration order, cooldowns and damage.

**Client and delivery**  Share effective zero cost with admission, tooltip and slot tint. Avoid showing a useless spend warning. Removing the meter itself would be a separate presentation question.

**Proof to request**  Count previous power refusals and voluntary saving across bursts, sustained pressure and healer-supported consecutive fights. Compare winning action sequences at low resources.

**Review decision**  Reject if strategic conservation disappears or sustained damage becomes unanswerable. A short duel cannot resolve this experiment.

**State and delivery review**  Use the existing cost evaluation for every server, queue, owner and tooltip query. Keep Max Mana, spend-related effects and regeneration visible in diagnostics. Remove no primary-power packet fields in the study.

**Counterexample**  A local affordability check can hide the only interesting refusal. Compare legal attempts at low Mana with commands actually sent. Track what the player voluntarily withheld in longer fights before judging.

**Original rejection test**  Removing Mana erases a useful reason to conserve, retreat or exhaust the caster, or makes sustained pressure unanswerable. A short duel alone is inconclusive.

**Evidence**  [Resource accounting and health](evidence.md#ref-power) · [Index](README.md#coverage)

<a id="X14"></a>

### X14 · Predictable crystal regrowth

**Roadmap comparison**  Remove only the random Infest refill. Compare a real rush with a feint as the next crystal matures. Repeat with multiple infections and a death transfer.

**Server and rules**  In a separate comparison revision, remove only the random Infest restoration. Keep serial recharge and cap unchanged. Document the removed RNG draw and any downstream stream divergence. No duplicate data tree or special mode.

**Client and delivery**  Owner sees the actual recharge clock. Do not silently publish hidden resources. Compare legibility of the existing cues before separately testing visible crystals.

**Proof to request**  Try a real rush and a feint before a refill, concurrent infections, transfer and full store. Compare distributions and matched input prefixes. Do not claim identical later rolls.

**Review decision**  Reject forced idle time or fixed volleys with no improved response. Never install dummy production draws to make a comparison look identical.

**State and delivery review**  Disable the specific refill relation in a single test revision. Leave ticks, spread, recharge progress and other random effects unchanged. Use existing charge updates. Separate results into matched prefixes and post-divergence distributions.

**Counterexample**  A dead original caster can still own a transferred infection. Verify the removed refill is absent on both the original and the inherited aura. A change in the next random critical is not evidence that the resource choice worked.

**Original rejection test**  Forced waiting or a fixed volley replaces target choices, or opponents still cannot judge when to advance.

**Evidence**  [Resource accounting and health](evidence.md#ref-power) · [Index](README.md#coverage)

<a id="X15"></a>

### X15 · Pay for Pin

**Roadmap comparison**  Compare the existing stun with one or two stored Shards spent at launch. Try firing all three shots, holding two for a rush and rescuing an ally. Keep delayed Pin and mobile Beam separate.

**Server and rules**  Define a typed cost referencing the existing stored-use pool owned by the actor. Resolve affordability with Mana and queue rules, then debit all costs once at launch. Compare one and two shots in separate tests.

**Client and delivery**  Synchronise both buttons. A correction restores the request’s pending debit without erasing a simultaneous proc. Preview the real price even while Pin is on cooldown.

**Proof to request**  Fire the last shot, recharge and launch on the same step, interrupt a rush, protect an ally and test a miss. Observe what the caster can actually fire before contact.

**Review decision**  Reject if saving always wins, spending leaves no credible defence or the next choice is unchanged. Keep delayed Pin and mobile Beam disabled.

**State and delivery review**  Reuse one account of stored shots. Atomically validate Mana, Pin cooldown, target and shot count on the same actor. Spend once against the pool at launch. Check all due restorations in the existing recharge phase. Do not restart a partly complete recharge.

**Counterexample**  Start with two shots and one tick left to refill. The same expenditure just before versus on the refill can look identical a moment later. Record the first legal follow-up, next recharge end and lost alternative shot, not just the icon count.

**Original rejection test**  The price never changes the next decision, saving two always wins, or firing the last shot leaves no credible answer. Check the recharge timing.

**Evidence**  [Resource accounting and health](evidence.md#ref-power) · [Index](README.md#coverage)

<a id="X16"></a>

### X16 · Redirect Bind into Lash

**Roadmap comparison**  A Lash launch frees the bound victim and spends the grip's existing investment, even on a missed interrupt. Compare independent buttons and the earlier Slash retrieval idea separately. Try a fake Beam and a second caster in reach.

**Server and rules**  While this caster’s grip is live, Lash uses the 25 Energy already paid for Bind. No pool refund, extra debit or capacity reduction. Revalidate grip and normal Lash eligibility at launch. A miss still frees the original victim even if Lash targeted someone else. If already released, charge ordinary cost.

**Client and delivery**  Make the identity of the released victim and resulting cost visible. Key the change to the authoritative tether, not the current selection. Handle unrelated expiry and re-entry.

**Proof to request**  Try a fake Beam, second caster, changing target, a missed kick and broken grip between key and admission. No negative cost, duplicated credit or release from a stale request.

**Review decision**  Reject a mandatory opening Bind, an automatic Lash-first order or ambiguity over the freed victim. Compare normal-cost release separately. Never combine with X08.

**State and delivery review**  Make the effective additional Lash cost depend on the exact live Bind at launch. A confirmed release and the associated cost result must refer to the same series. Natural expiry retains the previously paid cost. Slash does not release in this variant.

**Counterexample**  At less than 25 Energy, a queued Lash may become unaffordable after an unexpected grip break. Refuse without fabricating a refund. At sufficient Energy, distinguish ordinary payment from release. A second caster in range need not be the bound enemy.

**Original rejection test**  Lash before Bind always avoids the choice, the saving makes Bind the routine opener, or players cannot tell which victim they freed.

**Evidence**  [Builds, conditions and talent changes](evidence.md#ref-rules) · [Index](README.md#coverage)

<a id="X17"></a>

### X17 · Visible commitments

**Roadmap comparison**  Show mature shoulder crystals or an occupied tendril, one cue per comparison. Use ordinary cameras, partial cover, another fighter and Pin on cooldown. Ask what the defender changed before revealing the replay.

**Server and rules**  Derive a public cue only from approved observable stages or occupancy. Send no hidden owner, private cooldown or exact resource balance. Remove the cue on loss of visibility.

**Client and delivery**  Map mature shoulder growth or a busy tendril to one role at a time. Show a distinct state for unavailable Pin even with full crystals only if that state is public. Read at normal zoom and muted audio.

**Proof to request**  Test another nearby fighter, both sets, partial cover, Pin on cooldown and a spent grip. Ask for the defender’s predicted action before revealing the recording.

**Review decision**  Reject if players must count pixels, mistake readiness for certainty, miss a higher-priority warning or never change a decision.

**State and delivery review**  If stages are public, send only a discrete count or occupied state on change and entry. Reuse an observable aura where sufficient. Do not infer a hidden opponent’s cooldown or disclose another unit’s location via a tether.

**Counterexample**  Show a full crystal count while Pin is cooling down. If observers call a guaranteed Pin, the cue overpromises. Ask opponents to describe the decision they changed and corroborate it against input timing.

**Original rejection test**  The cue hides another threat, implies guaranteed readiness, requires counting tiny details or never helps an opponent choose when to act.

**Evidence**  [Feedback and presentation](evidence.md#ref-view) · [Index](README.md#coverage)

<a id="X18"></a>

### X18 · Directional ultimates

**Roadmap comparison**  Compare targeted Open Core with a visible lane that locks before release. Try a sidestep, cover and an ally holding the victim in place.

**Server and rules**  Split aim, lock and release. At lock persist a server origin, direction, width, reach and end tick. At release intersect eligible bodies with the fixed lane and map. Specify tie order and the wall cutoff. Keep ordinary targeted Open Core independently playable.

**Client and delivery**  Broadcast a visible wind-up and locked path to relevant recipients. Update pre-lock aim only. Use server time for the fixed warning and release. The picture never determines hits.

**Proof to request**  Move before and after lock, circle, sidestep, enter behind cover, root a victim and arrive during warning. Compare first warning to last effective exit on the server under delay.

**Review decision**  Decide origin when caster moves, cap, target count, cover and interrupted lock. Reject tracking after lock or a lane that is either unavoidable or inconsequential.

**State and delivery review**  Separate pre-lock projection from immutable lock. Send the quantized shape actually used by authority, approved lifetime, ID and cancellation. Define whether the underlying target must remain legal after lock. A genuine free lane needs geometry-based completion.

**Counterexample**  If ordinary final target validation still follows the selected victim, stepping behind cover can cancel a shot that should hit a second occupant. Test target loss, interrupted wind-up and occlusion of just one candidate. Check visible and calculated edges.

**Original rejection test**  The lane follows a dodge after locking, an unrestrained target has no time to leave, or casual movement avoids even a well-prepared shot.

**Evidence**  [Geometry, effects and legal recipients](evidence.md#ref-zones) · [Index](README.md#coverage)

<a id="X19"></a>

### X19 · Body interception

**Roadmap comparison**  Compare the same shot with and without a single ally stepping into its path. Repeat with an accidental crossing, overlapping bodies and cover.

**Server and rules**  Only after X18. At the single release step intersect allowed protecting bodies along the unobstructed segment. Pick the earliest valid entry, tie by stable identity. Resolve the shot once against the chosen recipient.

**Client and delivery**  Show the actual block and its cost on each allowed view. Do not give the client authority to nominate a blocker or reveal concealed bodies. Clarify when line of fire is obscured.

**Proof to request**  Test overlapping capsules, body starting inside the lane, a wall just before a body, a dead or immune defender, simultaneous rescue, predicted crossing and accidental teammate crossings.

**Review decision**  Specify whether protection must be intentional, whether it redirects or splits and how immunity behaves. Reject routine accidental saves, unreadable recipients or cost-free permanent protection.

**State and delivery review**  Add interception only to the same locked lane variant. Order candidate parameters measured on one segment. Decide whether body contact precedes a coincident wall and whether the rescuer must intentionally commit. One recipient and one result in the first comparison.

**Counterexample**  A rescuer leaving sight and an incidental passer-by can be first at release. Exclude ineligible participants before ordering, then test exact ties, a dead blocker, multiple levels and a wall closer than every body. Block without a cost can erase the defensive choice.

**Original rejection test**  The rescuer cannot tell who will be hit, accidental blocks routinely decide fights, or standing in front protects the team without a meaningful cost.

**Evidence**  [Geometry, effects and legal recipients](evidence.md#ref-zones) · [Index](README.md#coverage)

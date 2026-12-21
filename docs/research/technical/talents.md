[Technical review at d5a833d](README.md#coverage) · [Current roadmap](../../ROADMAP.md) · Historical proposals, 21 December 2026

<a id="builds"></a>

# Specs and talents · all twelve choices

**Agreed choices with unresolved details**  ·  13 entries

4d1.7. A loadout is a small, immutable set of grants and overrides. Three pairs produce eight builds per spec. Prove the baseline without a chosen build before testing the eight combinations. Public choices can change tactical expectations.

<a id="T00"></a>

### T00 · Replace temporary classes with validated specs

**Server and rules**  Derive a stable class, spec and selection from the match roster. Load allowed spell grants, fixed stats, passives, bar and appearance from rows. Validate exactly one option per offered row, ownership, level and duplicate grants. Resolve into per-actor capabilities without mutating shared rules.

**Client and delivery**  Send a build revision, accepted choices and public spec at preparation, entry and swap. Preview locally, commit only after acceptance. Rebuild bar, tooltips, caster reconstruction, model and equipment together. Reject stale actions at the transition.

**Proof to request**  Replay both temporary profiles through the new resolver with empty overrides. Compare damage, RNG, icons, stats, button order and all timing. Enumerate 8+8 builds and 64 pairings, then reverse seats.

**Review decision**  Recommend one activation path for first spawn and swap. Decide defaults and when choices lock. Scope match actions to the active build to stop delayed commands reaching a different kit.

**Evidence**  [Builds, conditions and talent changes](evidence.md#ref-rules) · [Index](README.md#coverage)

<a id="T01"></a>

### T01 · Melee movement · two Lunge charges

**Server and rules**  Modify effective max uses and serial recharge using stored-use machinery. Resolve a charge spend through launch only. Remove duplicate gating by the ordinary single cooldown when extra charges are available.

**Client and delivery**  Render count and next recharge on the existing Lunge slot. Deny a second overlapping path independently of remaining charges. Rebuild the recharge deadline on reconnect.

**Proof to request**  Spend twice after distinct paths. A third press waits for the first 15 s recharge. Test wall refusal, queued recharge, full store and swap away and back.

**Review decision**  Both double-charge talents use one mechanism. Decide whether a class swap preserves or maps remaining time.

**Evidence**  [Builds, conditions and talent changes](evidence.md#ref-rules) · [Index](README.md#coverage)

<a id="T02"></a>

### T02 · Melee movement · Lunge slows

**Server and rules**  The current self movement exits before effects. Add a validated follow-up at an explicit trigger with the captured target and origin action. Require actual successful movement. Route the 50% slow for 3 s through the normal aura and hostile interaction rules.

**Client and delivery**  Show a target debuff only on confirmed application. A wall-limited attempt must not display an imaginary contact. Read the talent before the round.

**Proof to request**  Move the target beyond reach mid-flight. Compare launch, interrupted path and arriving in reach. Check cleanse, overlapping slows and whether combat starts.

**Review decision**  Recommend applying on arrival in valid contact. Hampus must choose launch versus arrival and the hit and combat-link policy. Base Lunge stays non-hostile.

**Evidence**  [Builds, conditions and talent changes](evidence.md#ref-rules) · [Index](README.md#coverage)

<a id="T03"></a>

### T03 · Caster movement · ally anchor

**Server and rules**  Introduce a typed legal relation and direction rule per variant. Validate a live non-self teammate, range, visibility, line and start. Ally case moves only the user toward a captured anchor. Hostile case retains escape behavior.

**Client and delivery**  Enable friendly frame targeting and show toward versus away before action. Freeze selected identity per request. Refusal preserves the previous valid target where appropriate.

**Proof to request**  Swap allies, lose sight, change team or kill the anchor before queue admission. A healer moving after launch must not steer the caster. Test in 2v2.

**Review decision**  Resolve destination stand-off and whether hostile targeting remains available. Do not silently use the nearest ally in 1v1.

**Evidence**  [Builds, conditions and talent changes](evidence.md#ref-rules) · [Index](README.md#coverage)

<a id="T04"></a>

### T04 · Caster movement · two Lunge charges

**Server and rules**  Reuse T01 with the existing away vector, 15 yd budget and serial 15 s recharge. Verify a separate target and eligibility for each use.

**Client and delivery**  Distinguish unused charges from current legal range. Recompute target geometry after the first escape. Keep movement key cooldown separate.

**Proof to request**  A retreat can exceed maximum range for the second use. Test another valid enemy, both charges against a wall, and moving targets. A refusal cannot burn the second use.

**Review decision**  Reject a design that bypasses the anchor or the movement lock because a charge remains.

**Evidence**  [Builds, conditions and talent changes](evidence.md#ref-rules) · [Index](README.md#coverage)

<a id="T05"></a>

### T05 · Melee attack · faster Impale

**Server and rules**  Apply the audited 0.5 s reduction via effective cast-time modifiers. Compose in a defined order with instant overrides. Use one effective result for movement legality, progress and Clash eligibility.

**Client and delivery**  Use shared timesOf for the action, tooltip and bar. Scale preparation to the contact marker without stretching the strike or delaying an instant.

**Proof to request**  Unmodified 1.5 s becomes 1 s before other changes. At full stacks time remains zero. Verify expiry during a cast and interruption on the last moving step.

**Review decision**  Do not infer eligibility from base duration. Test all movement and defence row combinations.

**Evidence**  [Spell admission, impact and queues](evidence.md#ref-cast) · [Index](README.md#coverage)

<a id="T06"></a>

### T06 · Melee attack · stronger against bleeding

**Server and rules**  Resolve the +20% modifier against a typed bleed predicate at the designated hit stage, before mitigation and crit. Keep the current proc’s own-caster requirement separate from this talent.

**Client and delivery**  Display a conditional amount or wording. Avoid guaranteeing a bonus for an unobserved, expired or foreign bleed. Cache key includes build and relevant visible aura state.

**Proof to request**  Try no bleed, own Rend, ally bleed, expiry on contact and an absorbed critical. A base amount of 1,000 becomes 1,200 at the modifier stage.

**Review decision**  Decide any bleed versus own, and which of weapon and bonus components scale. Record the check point relative to damage removing auras.

**Evidence**  [Builds, conditions and talent changes](evidence.md#ref-rules) · [Index](README.md#coverage)

<a id="T07"></a>

### T07 · Caster attack · mobile Beam

**Server and rules**  Resolve an effective movement restriction for the entire accepted cast. Apply it in needsMovementDecision, whyNot, updateCast, stop waiting and queue retry. Preserve school interrupts, pushback, target and final sight checks.

**Client and delivery**  Use the same predicate before starting or stopping a predicted bar. Blend locomotion with upper-body casting. Tooltip describes movement and the visible bonus accurately.

**Proof to request**  Full and fast Beam, turn while moving, interrupted last tick, leave sight, expire bonus and stop moving. Ordinary builds must still stop when movement begins.

**Review decision**  The agreed talent is full mobile casting. A planted finish, shot cost or retained progress are separate unapproved experiments.

**Evidence**  [Spell admission, impact and queues](evidence.md#ref-cast) · [Index](README.md#coverage)

<a id="T08"></a>

### T08 · Caster attack · stronger against Infest

**Server and rules**  Use the same conditional modifier path as T06 with the audited +10%. Freeze the predicate at the agreed event. A friendly or enemy transfer cannot relabel a DoT owner.

**Client and delivery**  Expose the condition and spell endpoints from shared arithmetic. Rebuild target advice when the target or relevant Infest changes.

**Proof to request**  With a 1,000 base, expect 1,100 before defence. Test two infections, expiration during the charged shot, transfer, crit and a missed attack.

**Review decision**  Define any versus own infection and timing. Never make this bonus accidentally grant a new stack.

**Evidence**  [Builds, conditions and talent changes](evidence.md#ref-rules) · [Index](README.md#coverage)

<a id="T09"></a>

### T09 · Melee defence · Harden heals

**Server and rules**  Compose a self heal at successful shield application through the shared healing route. Resolve 5% of maximum, clamp to missing health and preserve overheal separately. No resurrection or damage-gain recursion.

**Client and delivery**  Emit distinct shield and heal feedback. Show effective healing only once with zero-gain policy explicit. Do not derive it from a predicted shield bar.

**Proof to request**  Maximum 10,000 and missing 200 yields 200 actual and 300 excess. Exercise stun, full health, repeated button, refresh and simultaneous incoming hit.

**Review decision**  Approve the trigger and rounding. Build the minimum reusable heal operation here and extend it for friendly targets at 4e.

**Evidence**  [Resource accounting and health](evidence.md#ref-power) · [Index](README.md#coverage)

<a id="T10"></a>

### T10 · Melee defence · broken shield readies Impale

**Server and rules**  Hook the absorber’s removal cause. Grant one 10 s instant-cast entitlement only for depletion by an opponent. Track series and cause even though absorb currently removes the aura before emitting Damaged.

**Client and delivery**  Distinct readiness source, shared button state. Show both sources if both exist, with actual expiry. Rebuild if an interruption preserved the grant.

**Proof to request**  Expire, purge, self-remove, replace or break two shields in one hit. Test a simultaneous third Slash and an existing Impale cooldown. No free new grant on re-entry.

**Review decision**  DESIGN says ready, the numbers audit says no wind-up. Recommend no cooldown reset and spend one deterministic source at launch. Approval needed for precedence and stacking.

**Evidence**  [Resource accounting and health](evidence.md#ref-power) · [Index](README.md#coverage)

<a id="T11"></a>

### T11 · Caster defence · Harden blocks interrupts

**Server and rules**  Use an active aura capability checked inside the interrupt effect before stopping a cast or adding lockout. Keep damage absorption independent of school and stun immunity.

**Client and delivery**  Show protected cast state while shield lasts. Distinguish blocked interrupt from cancellation. Clear the marker on shield loss, expiry or re-entry.

**Proof to request**  Harden then Lash, Lash then Harden, and another hit breaking the shield that tick. Test an existing school lockout. No retroactive unlock.

**Review decision**  Decide whether an attempted blocked interrupt still spends its cost. Recommend normal spend, no applied lockout.

**Evidence**  [Spell admission, impact and queues](evidence.md#ref-cast) · [Index](README.md#coverage)

<a id="T12"></a>

### T12 · Caster defence · Burst roots

**Server and rules**  Replace the slow effect through the effective build while preserving the original instant damage. Apply the audited 8 s root through the existing root diminishing category and damage-break accounting.

**Client and delivery**  Display root outcome and actual shortened duration per target. Refresh tooltip, dispel label, icon and movement correction on early release.

**Proof to request**  Hit three targets with distinct prior roots and immunity. Check whether the opening damage breaks its own new root. Repeat with a periodic tick and a second caster.

**Review decision**  Order damage before application. Record break budget and school from the reference rows before committing the replacement.

**Evidence**  [Builds, conditions and talent changes](evidence.md#ref-rules) · [Index](README.md#coverage)

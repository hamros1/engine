[Technical review at d5a833d](README.md#coverage) · [Current roadmap](../../ROADMAP.md) · Historical proposals, 21 December 2026

<a id="roster"></a>

# Fighters, healing and counterplay

**Agreed themes and unapproved sketches**  ·  13 entries

The first two specs have agreed kits. For the other eight, the contracts test the feasibility of the themes and sketches in DESIGN. They confer no ability choices, extra names or numbers. Build a capability only with its first approved consumer.

<a id="R01"></a>

### R01 · 4d2 · Living Weapon melee

**Server and rules**  Keep Slash, Rend, Impale, Bind, Lash, Harden and shared moves on the normal cast path. Trace current Energy, bleed ownership, timing and legal interrupt targets. Separate paid, on cooldown, refused and never submitted.

**Client and delivery**  Show own bleed and instant readiness. Compare spending the finisher with preserving Lash at identical starting Energy. Distinguish an interrupt with school lock from an intentional stop.

**Proof to request**  At nine yards on Court run straight, turn around cover and stop short. Compare a held Lash against a real and a feigned Beam. Repeat after throwing from both gaps in M04. Count legal replies actually visible in time.

**Review decision**  Fail the kit if the same automatic spending order beats both commitment and bait across position changes. Fix false reads and denied inputs before changing costs.

**Evidence**  [Spell admission, impact and queues](evidence.md#ref-cast) · [Index](README.md#coverage)

<a id="R02"></a>

### R02 · 4d2 · Living Weapon caster

**Server and rules**  Trace Shard charges, each Infest owner, hits toward fast Beam, cooldown reset, Pin control and Burst slow separately. Use the actual end ticks of interrupts, control reductions, Harden and retreat.

**Client and delivery**  Show stored shots separately from fast Beam and interrupted school. Explain unavailability during Pin. Preserve Harden during stun. Record first visible control and earliest response that could finish.

**Proof to request**  Cross fast Beam ready or absent with early or saved Harden, lateral cover or stationary defender and immediate or withheld Lash. Compare solo pressure to three attackers on one target. Measure deaths before an answer could complete.

**Review decision**  Reject guaranteed control-to-kill across all these states. Identify extra damage from teammates or defects first.

**Evidence**  [Spell admission, impact and queues](evidence.md#ref-cast) · [Index](README.md#coverage)

<a id="R03"></a>

### R03 · 4e · Ally selection and healing

**Server and rules**  Separate target relation from effect polarity. Validate self, ally and hostile eligibility at admission, completion and delivery as appropriate. Replace the universal friendly-target rejection and hostile area filter with shared predicates. Cap healing on living recipients with attribution, effective amount and overheal. Emit a distinct heal result.

**Client and delivery**  Use the selected ally or an explicitly addressed party frame. Preserve the chosen stable identity. Display range and sight from shared checks, provisional casting and confirmed restoration. Frame health changes on authority. Do not feed damage reactions or Strain from heals.

**Proof to request**  At 830 of 1,000, a 300 heal restores 170 with 130 overheal. Test full health, lethal first, heal first, dead source, disappearing ally, enemy misclick, self restrictions, party outside visibility and simultaneous damage triggers.

**Review decision**  Decide criticals, modifiers, interrupted healing and whether a harmful target is retained for a friendly frame cast. Reject any path that resurrects, procs a damage response or picks another ally on release.

**Evidence**  [Builds, conditions and talent changes](evidence.md#ref-rules) · [Index](README.md#coverage)

<a id="R04"></a>

### R04 · 4e · Living Weapon healer and 2v2

**Server and rules**  Use R03 for threads. If a link is approved, store endpoints by life, invalidation conditions and periodic ownership. Refresh or break once on range, sight, death or swap according to the agreed rule. Healing power and costs require separate design.

**Client and delivery**  Show both endpoint and patient only when each can be seen. Give the healer a clear broken-link reason. Permit mouse and keyboard ally selection. Distinguish outgoing aid from enemy tendrils even without colour.

**Proof to request**  Fight with one healer per side. Compare actual and feigned switches, pillar breaks, interrupt first or pressure first and overlapping defences. Track effective healing, time without a legal heal and patient survival after rescuing.

**Review decision**  The user must first choose the kit. Reject a permanent attachment that automatically solves target switching or a healer who cannot be pressured.

**Evidence**  [Builds, conditions and talent changes](evidence.md#ref-rules) · [Index](README.md#coverage)

<a id="R05"></a>

### R05 · 4f · Heat and shared Machine Body rules

**Server and rules**  Use the resource ledger with heat generated by approved actions, evaluated threshold, finite overheat penalty and explicit cooling. Order gain, penalty and ultimate payment in one settlement. Reboot removes eligible slows and roots, preserving stun and other sources.

**Client and delivery**  Show the next action’s heat and authoritative danger band. Distinguish protection from overheating from ordinary cooling. Reconcile a refused spend without locally removing control.

**Proof to request**  Hold at the edge, act twice on one step, spend at threshold, interrupt an attempted spend and cleanse two overlapping controls. Compare early vent to staying hot under pressure.

**Review decision**  The tension between punishment and ultimate fuel is unresolved. Reject if spending always bypasses danger or inactivity always wins. Decide trigger and capacity before work.

**Evidence**  [Resource accounting and health](evidence.md#ref-power) · [Index](README.md#coverage)

<a id="R06"></a>

### R06 · 4f · Machine Body melee

**Server and rules**  Strike adds heat per defined hit group. Blur uses a validated through-target route with blocked exit handling. Launcher uses ordinary wind-up and impact. Hamstring applies slow. Vent debits once then samples nearby targets. Overdrive schedules immunity and exhaustion separately.

**Client and delivery**  Fast hits share a readable beat. Afterimages have no selectable body. Telegraph exit and wind-up, show Vent reach and distinguish exhaustion from a network stop. Playback never multiplies contacts.

**Proof to request**  Test Blur at a wall, death mid-route, haste at the action floor, Vent against zero and multiple victims, overheat at Overdrive expiry and interrupting Launcher under loss.

**Review decision**  Reject a faster copy of the first melee or extra visuals that conceal real attack windows. Speed must leave a punishable commitment.

**Evidence**  [Travel, steering and reconciliation](evidence.md#ref-motion) · [Index](README.md#coverage)

<a id="R07"></a>

### R07 · 4f · Machine Body caster

**Server and rules**  Wire uses normal range. Virus has source-owned periodic state. Overload consumes eligible remaining ticks once with a policy for an already due tick. Glitch targets an ability family through a temporary lock. Blind spot needs a visibility decision. System crash applies a bounded area restriction.

**Client and delivery**  Display remaining setup, which action is locked and who was affected. An approved sight change must alter selection and server visibility together. Do not send hidden positions to the renderer.

**Proof to request**  Trigger detonation on the last tick, simultaneous dispel, multiple casters and target swap. Try a queued locked action, an unlocked action and a ready interrupt as the area lock ends.

**Review decision**  Reject total denial chains without a readable counter. Defer concealment until selection, observer and re-entry rules exist.

**Evidence**  [Builds, conditions and talent changes](evidence.md#ref-rules) · [Index](README.md#coverage)

<a id="R08"></a>

### R08 · 9 · Psychic ranged

**Server and rules**  Debris uses a deterministic origin and projectile. Crush needs a retained cast with bounded growth and explicit release or cancellation. Throw and Shockwave submit victim moves. Grip needs a control state with a defined landing. Collapse separates inward moves from its explosion and resamples survivors.

**Client and delivery**  Use cosmetic debris independent of map physics. Show channel growth, release, actual landing and a distinct explosion deadline. Reconstruct the active phase for someone entering sight.

**Proof to request**  Try opposing radial moves, shared centres, steep cover, release and interrupt on one tick, a held victim dying and a late entrant during Collapse. Compare unit orders.

**Review decision**  Space is the agreed theme. Pressure income and airborne control are undecided. Reject a kit that chains control through immunity or relies on client rigid bodies.

**Evidence**  [Geometry, effects and legal recipients](evidence.md#ref-zones) · [Index](README.md#coverage)

<a id="R09"></a>

### R09 · 9 · Psychic support

**Server and rules**  Pulse needs explicit damage and aid recipients. Shield is a unit absorb. Pull and Push use the common displacement resolver with friendly permission. Calm selects eligible harmful effects by deterministic priority. Front Barrier and Dome require directional and boundary tests separately.

**Client and delivery**  Differentiate a shield on a body from a blocked ray. Show the rescue destination, allowed response, facing, and which side of a boundary an attack can cross. A support must not learn hidden occupants.

**Proof to request**  Rescue on a contested point while a third attacker arrives. Try allied refusal, opposite pushes, a missile already inside the dome, teleports, friendly filters and two simultaneous cleanses.

**Review decision**  Set ally consent, escape, objective and line-of-effect rules first. Reject an unavoidable allied grief tool or a domain that silently blocks all counterplay.

**Evidence**  [Geometry, effects and legal recipients](evidence.md#ref-zones) · [Index](README.md#coverage)

<a id="R10"></a>

### R10 · 9 · Curse User melee

**Server and rules**  Cut builds marks by caster and target life. Execute atomically consumes a defined set. Chain uses victim movement. Guard checks facing at contact and emits one non-recursive counter. Feint is a cancelable commitment with an observable cost. Cursed blade gates repeated detonations by original hit identity.

**Client and delivery**  Display own marks and permitted opponent cues. A decoy can intercept a qualifying hit by rule without changing selection. Keep the true target stable. A feint must end before a real impact or damage number.

**Proof to request**  Two attackers mark the same victim. Race Execute with dispel, two Guards, reflected damage and a launched projectile at Decoy expiry. Record what the opponent could distinguish before committing.

**Review decision**  Reject fake confirmations, forced retargeting and free feints that should always precede a cast. Decide mark ownership and whether Decoy is a unit or redirection.

**Evidence**  [Builds, conditions and talent changes](evidence.md#ref-rules) · [Index](README.md#coverage)

<a id="R11"></a>

### R11 · 9 · Curse User caster

**Server and rules**  Hex and Detonate share the scoped mark store. Seal is a persistent slow area. Silence is a timed restriction. Domain selects a bounded rule set on enter and exit. Beast requires a server unit with ownership, lifetime, targeting, collision and deterministic pursuit or failure plan.

**Client and delivery**  Represent areas with owner and phase. Render a real creature only after its baseline. Provide a clear target and expiration cue. Do not infer inside-state from a decal.

**Proof to request**  Test overlapping seals, an owner dying, loss of a route, a creature leaving sight and re-entering, a second Domain and a projectile crossing on expiry.

**Review decision**  Start with marks. Defer Beast to an explicit creature decision. Reject arbitrary per-zone scripts that bypass targeting, control or the movement solver.

**Evidence**  [Geometry, effects and legal recipients](evidence.md#ref-zones) · [Index](README.md#coverage)

<a id="R12"></a>

### R12 · 9 · Curse User healer

**Server and rules**  Mend uses R03. Ward reacts once per qualifying hit. Cleanse removes a selected effect. Transfer and Soul thread need ordered redistribution with original source, capped portions and a no-reentry rule. Return reserves one lethal interception before committing death and its triggers.

**Client and delivery**  Show effective healing and redirected amounts separately. Indicate the linked recipient and spent rescue. Reconnect restores remaining protection. Never show a death and then retract it.

**Proof to request**  Split 100 into 70 and 30 before any separately approved mitigation. Test a cycle of links, simultaneous lethal events, Ward and Return together, Infest transfer and a dead partner.

**Review decision**  Require a decision on marks, Malice, redistribution versus copying, mitigation and kill credit. Reject infinite loops, double resource rewards or a saved target still counting as dead.

**Evidence**  [Resource accounting and health](evidence.md#ref-power) · [Index](README.md#coverage)

<a id="R13"></a>

### R13 · Unsettled additions in DESIGN

**Server and rules**  Keep Break free, absorbed damage feeding Strain and Overgrowth grabbing separate. First requires usable-under-stun payment plus scoped removal and displacement. Second feeds the absorb ledger once. Third needs per-target crossing history and an activation-local consumed set.

**Client and delivery**  Show eligible escape, actual spend, shield contribution or visible tether only in that isolated study. A ground warning uses X18. Death review uses S11.

**Proof to request**  Test multiple stuns, insufficient payment, the same absorbed point entering twice, movement oscillating around a boundary and a target leaving sight then returning. Compare with the original kit.

**Review decision**  These are adjacent proposals. Pursue one only if the corresponding failure appears in R01–R04. Do not add a tank, new talent rows or an additional class by implication.

**Evidence**  [Builds, conditions and talent changes](evidence.md#ref-rules) · [Index](README.md#coverage)

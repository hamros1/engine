[Technical review at d5a833d](README.md#coverage) · [Current roadmap](../../ROADMAP.md) · Historical proposals, 21 December 2026

<a id="match"></a>

# Objectives, lives and proof of depth

**Match planning and decision gates**  ·  10 entries

Step 4g needs a match that survives deaths. Build one complete objective on the existing match loop. Use the same composition model to prove a second map can move the point without changing code.

<a id="G01"></a>

### G01 · 4g · Team creation and spawn layout

**Server and rules**  Resolve mode, roster, legal side counts and team assignment before allocation. Replace implicit arrival-order seating and one spawn per side with explicit seat-to-marker assignment. Validate unique open starts, geometry, sight and return routes at load. Keep role and duplicate policy in match data.

**Client and delivery**  Send a roster baseline with membership, relation, build revision and phase deadline. Resolve self by participant ID. Freeze commands before the start and restore the current phase after a late connection.

**Proof to request**  Start twelve clients in permuted connection order, omit a participant, reconnect one, reject a map missing a legal spawn. Exercise a nonstandard synthetic roster in structural validation without making a new mode.

**Review decision**  Require an explicit no-show policy and a decision on duplicates and roles. No assumption that party, side and visibility are the same set.

**Evidence**  [Teams, objective rows and area lifecycle](evidence.md#ref-match) · [Index](README.md#coverage)

<a id="G02"></a>

### G02 · 4g · Capture, contest and progress

**Server and rules**  Use GAMEPLAY’s match objective rows and a named volume. Evaluate all eligible live bodies at a single post-combat boundary. Reduce counts by side before applying capture, contested and empty behaviour once per objective. Use integer progress and bounded rates. No order-dependent incremental ownership.

**Client and delivery**  Reliably send objective ID, owner, contest state, progress, rate, effective tick and next boundary. Interpolate the bar between transitions. Wait for confirmation to award a point. Share objective state without leaking the occupants.

**Proof to request**  For a proposed freeze rule run A alone, A+B together, B alone, nobody and a death on the edge. Reversing unit iteration preserves the ownership trace. Test height, stairs, knockback and entry on a scoring tick.

**Review decision**  Decide eligibility of stealth, summons, airborne bodies, ties, abandoned progress, capture speed and scoring during contest. Test against a second marker layout with only row changes.

**Evidence**  [Teams, objective rows and area lifecycle](evidence.md#ref-match) · [Index](README.md#coverage)

<a id="G03"></a>

### G03 · 4g · Score, time limit and overtime

**Server and rules**  Compose objective transitions into score rules with an explicit order for capture, periodic credit, cap, regulation expiry, overtime and draw. Preserve elimination rules by mode. Freeze outcome once and stop scoring. Per-side death counts cannot represent team score history.

**Client and delivery**  Send a revisioned scoreboard, phase, effective end tick and final reason. Distinguish regulation and overtime with a label and sound. Rebuild from current state on re-entry. Never declare a winner from a local countdown.

**Proof to request**  Reach cap on expiry while an opponent steps in. Swap side indices, kill the contestant on that tick, disconnect the last defender, then resend the final state. One decision and one reward transaction.

**Review decision**  Choose contested expiry, empty grace, maximum overtime and ties explicitly. Reject indefinite stall loops or additional credit after finality.

**Evidence**  [Teams, objective rows and area lifecycle](evidence.md#ref-match) · [Index](README.md#coverage)

<a id="G04"></a>

### G04 · 4g · Respawn and life boundaries

**Server and rules**  Separate participant, unit incarnation and current connection. Death settles once, emits its triggers and schedules an eligible return. Recreate transient state from the agreed build at an approved spawn. Scope casts, projectiles, links and old inputs to their life. Keep explicit exceptions such as already transferred effects.

**Client and delivery**  Show death, remaining wait and eventual spawn from authoritative state. Flush obsolete prediction and selection at the life boundary. Ignore an old motion or hit delivered after respawn. Look up connected players by participant rather than render index.

**Proof to request**  Kill and respawn with an incoming missile, a queued cast, a missing jump, Last Stand, an inherited Infest and old packets in flight. Join during the wait. Change build before return.

**Review decision**  Decide waves versus individual clocks, carried power and cooldowns, protection, safe spawn and anti-stall rules. Require a re-entry barrier for stale unreliable traffic.

**Evidence**  [Teams, objective rows and area lifecycle](evidence.md#ref-match) · [Index](README.md#coverage)

<a id="G05"></a>

### G05 · 4g · Swap class, spec and talents

**Server and rules**  Accept a revisioned complete build while dead or at a server-verified spawn. Validate roster constraints again, derive new stats and spellbook in isolation and commit once. Deny invalid swaps without stripping the old build. Preserve participant-level obligations and define pending effect ownership.

**Client and delivery**  Display draft and current build separately. Rebuild buttons, tooltips, bar types, motions, attachments and public choices from the confirmed revision. Cancel only obsolete pending commands. Late asset loads may never replace a newer body.

**Proof to request**  Race a swap against leaving spawn, respawn, damage, an in-flight heal and two teammates requesting the last role. Swap back and attempt a second ultimate or fresh cooldown. Reconnect between revisions.

**Review decision**  Prefer activation on respawn for dead requests. Require an explicit live-spawn combat policy and mapping for spent charges, Strain and old effects. Reject free resets.

**Evidence**  [Builds, conditions and talent changes](evidence.md#ref-rules) · [Index](README.md#coverage)

<a id="G06"></a>

### G06 · 8 · Arena formats

**Server and rules**  Use the elimination path with roster data for 1v1, 2v2, 3v3 and 5v5. Disable respawn and control scoring by mode. Preserve timeout, simultaneous elimination and reconnect semantics. Use a distinct eligibility policy for rating.

**Client and delivery**  Show sides, arena phase, alive state, public choices and outcome. Hide point and respawn controls. Restore any already-running cast after reconnect without assigning it a new request.

**Proof to request**  Play all sizes, including simultaneous lethal periodic ticks, a disconnected survivor and a late leaver. Verify exactly one outcome, no control-point state, no cross-mode rating updates.

**Review decision**  Ship after the main mode. Ranking by format needs a decision. A practice duel does not prove team balance.

**Evidence**  [Teams, objective rows and area lifecycle](evidence.md#ref-match) · [Index](README.md#coverage)

<a id="G07"></a>

### G07 · 9 · More maps and an escorted payload

**Server and rules**  Author path, checkpoints, spawn groups and occupancy volumes in map rows. Bake validated segment lengths. Store integer route distance, allowed direction, checkpoint and contested state. Segment interpolation derives position. Preserve total distance across corners. Decide moving collision separately.

**Client and delivery**  Replicate route revision, distance, rate and phase transitions. Render a continuous path locally, clamp at known boundaries, refresh on stop, reverse and late entry. Keep the HUD and physical model on one path definition.

**Proof to request**  Test repeated vertices, a turn crossing two segments in one tick, a contested checkpoint, rollback, final credit at expiry and differing terrain. Move control-point geometry without touching the escort handler.

**Review decision**  Start with a non-rideable objective if agreed. A solid movable platform requires rider-relative physics, collision and replay. Reject implicit platform support.

**Evidence**  [Teams, objective rows and area lifecycle](evidence.md#ref-match) · [Index](README.md#coverage)

<a id="G08"></a>

### G08 · Maybe later · Crowds and creatures

**Server and rules**  Keep actor ownership separate from unit kind. Introduce creature decisions as legal intents on the same deterministic world. Bound acquisition, route search and summons per owner. Partition large battles by interest and objective visibility before increasing caps.

**Client and delivery**  Reuse unit baselines, health, motion, target relation and effect events. Use distinct player-owner and creature identities. Reduce distant cosmetic detail without dropping urgent warnings.

**Proof to request**  Despawn an owner, block a path, remove a minion in flight, reconnect into a crowd and exceed active mover capacity. Measure fairness of remote updates and critical event delivery.

**Review decision**  No battleground or pet is implied. Reject silent truncation, privileged movement and inability to preserve targeting through churn.

**Evidence**  [Teams, objective rows and area lifecycle](evidence.md#ref-match) · [Index](README.md#coverage)

<a id="G09"></a>

### G09 · Play alone now · repeatable opponent

**Server and rules**  Use the existing test pair or controlled headless peers outside game. Feed a small set of recorded legal input sequences to the opposing seat. Branch on observations that seat could actually see. Keep server time, randomness, collision and refusals intact.

**Client and delivery**  Drive the ordinary live client. Compare identical openers with a late stop, fake cast, interrupt, route change or saved Harden. Record both views plus the command and result timeline. Use separate offline labels for omniscient diagnostics.

**Proof to request**  Replay the same seed twice. Vary one response. Confirm divergent choices have a playable answer under delay. A scenario that reads a hidden cooldown or always reacts in zero time is invalid.

**Review decision**  Useful immediately as a proposed test harness. No new public mode or second rules path. It can disprove a tactic, never certify fun or balance.

**Evidence**  [Playtest, roster and pace evidence](evidence.md#ref-review) · [Index](README.md#coverage)

<a id="G10"></a>

### G10 · 4d2 and 9 · Human decision and balance evidence

**Server and rules**  Collect legal alternatives at commitments, damage sources, control overlap, effective heals, alive downtime, objective changes and match version. Separate client never submitted, server refused, accepted too late and legal but ineffective. Stratify by build, rating, side, party and map.

**Client and delivery**  Capture first usable visible cue, input and confirmed consequence without mixing clocks. Ask the losing player for the cause before replay. Show a short timeline of the actual alternatives. Provide privacy controls before collection outside development.

**Proof to request**  Change a single public talent row. Swap players and specs. Repeat direct and with 100 ms each way and 2% simulated loss. After 20 rounds ask what new adjustment still matters. Repeat target feints and rescue with a late third actor.

**Review decision**  Hampus owns the 4d2 decision. Reject a universal routine, unreadable lethal burst or a spec excluded at equal skill. Report sample sizes and uncertainty. Faster useful actions and shorter lives are separate metrics.

**Evidence**  [Playtest, roster and pace evidence](evidence.md#ref-review) · [Index](README.md#coverage)

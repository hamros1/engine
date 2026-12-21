[Technical review at d5a833d](README.md#coverage) · [Current roadmap](../../ROADMAP.md) · Historical proposals, 21 December 2026

<a id="service"></a>

# Matches for real players and release readiness

**Service and release plan**  ·  14 entries

Keep logical ownership distinct in the single process. Split processes before public tests. Move to multiple machines only after measuring the single-machine limit. The current development login cannot be used with strangers.

<a id="S01"></a>

### S01 · 8 · Concurrent instances and placement

**Server and rules**  Separate queue assignment from Matches creating a running area. Reserve capacity by mode and roster. Activate once per assignment. Keep every area’s world, input numbers, seeds and routing isolated. Use direct typed calls locally and explicit messages across nodes.

**Client and delivery**  Display reservation, connecting, loading and ready as separate phases. Correlate with the current assignment. Never submit to an old instance while a new one loads.

**Proof to request**  Run two full matches on one node with overlapping local unit indices. Create and destroy a third. Stall one client and one allocation. Require no cross-match messages or shared state.

**Review decision**  Measure per-mode CPU, memory, bandwidth and worst tick under load. Reject a universal player cap and starting a second instance on a retried reservation.

**Evidence**  [Social systems, queues and placement](evidence.md#ref-service) · [Index](README.md#coverage)

<a id="S02"></a>

### S02 · 8 · Groups, roles and readiness

**Server and rules**  Give each party a revisioned membership, leader, invitations, offered roles and ready consent. Queue an immutable party snapshot. On mutation invalidate or revalidate its ticket atomically. Preserve party membership across a match.

**Client and delivery**  Show party and temporary team separately. Reset ready status on relevant changes. Show a proposed role and obtain consent before queueing. Rebuild party state on reconnect.

**Proof to request**  Race two invites, leader departure, two players choosing the final role, member disconnect during ready check and a late acceptance after roster change.

**Review decision**  Do not split a party silently. Decide maximum party, duplicates, roles, cross-region rules and compatible swaps at spawn.

**Evidence**  [Social systems, queues and placement](evidence.md#ref-service) · [Index](README.md#coverage)

<a id="S03"></a>

### S03 · 8 · Role queue and match formation

**Server and rules**  Keep one active reservation per participant. Construct feasible team assignments for whole parties, then score for skill, wait and latency. Claim all ticket revisions in one operation. Resolve overlapping proposals once. Expire or roll back the whole reservation on failed placement.

**Client and delivery**  Show queue, cancel pending, offered match and assigned role. A late cancellation displays the actual assignment state. Restore original waiting credit where policy requires it. Do not expose private ratings or opponent lists.

**Proof to request**  Two match proposals share one player. Cancel on reservation and lose the assignment acknowledgment. Test rare roles, parties and low population. Measure wait distributions by role and estimated quality.

**Review decision**  Relax only approved soft constraints after measuring starvation. Never relax consent, version compatibility or reserved roster integrity to fill a match.

**Evidence**  [Social systems, queues and placement](evidence.md#ref-service) · [Index](README.md#coverage)

<a id="S04"></a>

### S04 · 8 · Rating and balance inputs

**Server and rules**  Keep a versioned rating policy by approved competition. Compare a simple team baseline with an uncertainty-aware model offline on time-ordered outcomes. Score predictive calibration and placement behaviour. Apply the chosen update in D04. Keep individual combat metrics diagnostic.

**Client and delivery**  Present provisional and committed rank with a reason for void results. Do not reward damage farming or imply unsupported precision. Separate unranked practice.

**Proof to request**  Compare new and veteran players, mixed parties, swaps, draws, player departure, repeat opponents and a void match. Replay a season from the immutable ledger and reproduce each change.

**Review decision**  Choose seasons, placement and eligibility before launch. Reject if a player can profit from griefing, never switching or losing quickly.

**Evidence**  [Social systems, queues and placement](evidence.md#ref-service) · [Index](README.md#coverage)

<a id="S05"></a>

### S05 · 8 · Chat

**Server and rules**  Authorise each send against current party, team or allowed channel. Enforce size, rate and moderation restrictions before fan-out. Assign a server line ID and sequence. Keep bounded report evidence subject to the agreed retention policy.

**Client and delivery**  Render plain text by channel with composition support, delivery state, ignore and reporting. Never replay a previous team’s messages into a new match. De-duplicate confirmations by line ID.

**Proof to request**  Switch team membership, leave and rejoin group, send during mute, block a participant, paste complex text and reconnect during delivery. Verify recipient set and bounded queues.

**Review decision**  Public chat waits for S06 and S12. Keep message backlog from delaying combat traffic.

**Evidence**  [Social systems, queues and placement](evidence.md#ref-service) · [Index](README.md#coverage)

<a id="S06"></a>

### S06 · 8 · Reports and moderation

**Server and rules**  Bind a report to match, reporter, subject and relevant server event or line IDs. Validate participation. Preserve permitted server evidence and audit moderation actions. Scope mute, ignore and bans to account. Separate staff access from play.

**Client and delivery**  Offer in-context report, mute and ignore with confirmation, status and support route. Disclose no private enforcement detail or identity. Client comments are allegations.

**Proof to request**  Report a hidden or deleted message by legitimate history, retry a complaint, change display name, mute across sessions and review expired evidence. Test staff permissions and redaction.

**Review decision**  Require an owner for reviewing reports, appeal, retention and deletion. Never treat a client screenshot or count of complaints as proof.

**Evidence**  [Social systems, queues and placement](evidence.md#ref-service) · [Index](README.md#coverage)

<a id="S07"></a>

### S07 · 8 · Disconnect, replacement and void matches

**Server and rules**  Fence the old session, preserve the current match participant and hand back a fresh route plus authoritative state. Maintain one ordered ready boundary. Distinguish client loss from area failure. Consult D04 before declaring an unfinished result void.

**Client and delivery**  Rebuild units, choices, scores, active travel, effects, charges and pending cast display. Reset connection-scoped prediction and ownership. An inherited cast can exist without the former request number.

**Proof to request**  Reconnect mid-jump, during a queued action, death wait, ticket renewal, area failure and final commit. Old commands cannot cancel a new action. Compare outcomes under delayed delivery.

**Review decision**  Use SERVER’s arena reservation and void policy. Specify retention, deserter and replacement rules for objective games independently. Reject double entries or penalties for failed infrastructure.

**Evidence**  [Social systems, queues and placement](evidence.md#ref-service) · [Index](README.md#coverage)

<a id="S08"></a>

### S08 · Crowd budget and stress

**Server and rules**  Prioritise self, target, immediate attackers and actionable hazards. Schedule other updates by relevance and age with bounded per-peer bytes. Keep essential transitions reliable. Coalesce only replaceable state. Reserve capacity for effects and admission under saturation.

**Client and delivery**  Interpolate by server time. Freeze or retire stale remote transforms according to explicit bounds. Never invent a victim or hide a gameplay warning to preserve frame time. Expose diagnostics in development.

**Proof to request**  Use headless clients on the real protocol, stacked and spread, all casting. Log age by priority, outbox growth, largest packet, tick tails, frame tails and slow-peer isolation. Exercise churn over 89 remotes.

**Review decision**  If critical entities cannot all fit, reduce admission or design bounded pages with generations. Silent truncation fails even if the average bandwidth is low.

**Evidence**  [Transport, visibility and scheduling](evidence.md#ref-wire) · [Index](README.md#coverage)

<a id="S09"></a>

### S09 · Deployment, process split and drain

**Server and rules**  Put auth and gate in separate processes with authenticated internal links and bounded calls. Fence placement by instance epoch. Stop new assignments, finish active matches and flush durable results before shutdown. Measure before introducing another host.

**Client and delivery**  Refuse incompatible protocol and content before queueing. Show maintenance and resume via a new ticket. Retain the match-compatible build until completion.

**Proof to request**  Run identical end-to-end fixtures locally and split. Lose an area node, gate and service reply. Drain under load. Reopen after rollback with an old client and mixed lobby versions.

**Review decision**  Public testing requires the split test, compatible content, recovery, privacy and moderation. A development server stays on loopback.

**Evidence**  [Social systems, queues and placement](evidence.md#ref-service) · [Index](README.md#coverage)

<a id="S10"></a>

### S10 · Integrity and disputed matches

**Server and rules**  Validate actions against authoritative timing, visibility, power and physical state. Track invalid requests separately from prediction corrections and poor connectivity. Record enough trusted context to reproduce a complaint. Bound retention and access.

**Client and delivery**  Explain refusals consistently and expose a report route. Avoid client-only verdicts. Do not send information that the current player should not see merely to simplify diagnosis.

**Proof to request**  Replay unusual but legal movement, fast input, latency bursts and accessibility-device use. Check false positives before enforcement. Compare server decision traces with the complaint.

**Review decision**  Require human review for uncertain incidents. A large correction or unusually good aim alone cannot establish misconduct.

**Evidence**  [Social systems, queues and placement](evidence.md#ref-service) · [Index](README.md#coverage)

<a id="S11"></a>

### S11 · Watching, replay and death explanation

**Server and rules**  Log match version, initial state, seeds, accepted ordered inputs, external decisions and checkpoints. Verify stable state digests on supported builds. Generate a separate filtered observer stream for viewers. Keep unrestricted records private.

**Client and delivery**  For death review show actual damage, absorption, controls and visible choices. Seek from a checkpoint without replaying prior audio. Use a recorded event stream where exact re-simulation is unavailable. Delay or restrict live viewing by policy.

**Proof to request**  Replay a mid-flight death, simultaneous effects, reconnect and version mismatch. Compare per-tick state on the same supported build. Check the viewer cannot obtain hidden positions or future choices.

**Review decision**  Internal debugging first. Public spectating follows separate approval. Server replay cannot reconstruct the first frame a player actually saw without client timing evidence.

**Evidence**  [Playtest, roster and pace evidence](evidence.md#ref-review) · [Index](README.md#coverage)

<a id="S12"></a>

### S12 · Privacy, age and account lifecycle

**Server and rules**  Inventory data and purpose for accounts, logs, chat, crash dumps, replays and moderation. Assign retention, access, export, erasure and exceptions. Separate public handles from contact data. Document processor and backup flows.

**Client and delivery**  Explain collection before it begins. Provide appropriate participation, account and reporting controls. Avoid collecting raw birth dates by default. Support account closure and reauthentication.

**Proof to request**  Rehearse a deletion across primary records, cached profiles, outbox, diagnostics and backup restore. Exercise different approved age paths and a withdrawn permission.

**Review decision**  Jurisdictions, age policy, retention and legal basis need qualified review before strangers play. This is engineering preparation, not legal clearance.

**Evidence**  [Login, privacy and gate](evidence.md#ref-auth) · [Index](README.md#coverage)

<a id="S13"></a>

### S13 · Launcher, installation and patching

**Server and rules**  Publish compatible build and content manifests through a maintained signed-update framework. Separate test and public channels. Keep the last compatible release and enforce accepted content revisions at handshake. Prevent private test assets entering publication.

**Client and delivery**  Verify trusted metadata and target hashes before activation. Stage alongside the running install, validate space, switch atomically and retain a permitted recovery build. Preserve user settings independently.

**Proof to request**  Test interrupted download, unavailable storage, expired metadata, invalid signature, power loss during activation and incompatible server. Validate clean installation with no developer directories.

**Review decision**  Choose platform distribution and signing operations first. Reject self-written update cryptography, mixed builds or automatic rollback to an unsupported version.

**Evidence**  [Distribution and telemetry](evidence.md#ref-release) · [Index](README.md#coverage)

<a id="S14"></a>

### S14 · Crash reports and production observability

**Server and rules**  Correlate permitted incident IDs with build, route and operational counters. Keep symbols private per build. Separate crash intake from match traffic. Bound storage and apply redaction before retention.

**Client and delivery**  Capture minimal diagnostics outside the failing process where feasible. Show user review and upload choice. Avoid memory dumps by default. Send asynchronously with strict retry bounds.

**Proof to request**  Crash during login, combat, loading and patching. Confirm symbolication, deduplication, offline behaviour, opt-out and absence of credentials or private chat in reports.

**Review decision**  Require a responsible recipient and deletion path. A reporting outage cannot block launch or gameplay.

**Evidence**  [Distribution and telemetry](evidence.md#ref-release) · [Index](README.md#coverage)

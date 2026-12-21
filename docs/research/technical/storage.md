[Technical review at d5a833d](README.md#coverage) · [Current roadmap](../../ROADMAP.md) · Historical proposals, 21 December 2026

<a id="store"></a>

# Durability, accounts and access

**Infrastructure plan**  ·  8 entries

Before step 6 turn the chosen design into audit 15, with a restore rehearsal and measured limits. The existing area stays responsive during outages. PostgreSQL owns durable facts and the simulator owns the current match.

<a id="D01"></a>

### D01 · 6 · Schema and identities

**Server and rules**  Use stable account, character, appearance selection, saved build, match, participation and rating keys. Reference versioned content IDs. Separate identity data from public handles. Enforce unique membership per match and account ownership on changes. Store customization, never improved gear.

**Client and delivery**  Read typed versioned summaries and submit a choice against the revision displayed. Show pending changes and actual confirmed look on reload. Preserve a legal previous choice if a cosmetic is retired.

**Proof to request**  Try duplicate character creation, wrong owner, missing content, a renamed look and a version mismatch. Rehydrate a match with original build references after a balance update.

**Review decision**  Resolve whether one account owns several identities and which preferences are account-wide. No inventory, currency or reward economy is required for equal gear.

**Evidence**  [Durable writes, recovery and migration](evidence.md#ref-store) · [Index](README.md#coverage)

<a id="D02"></a>

### D02 · 6 · Store, asynchronous jobs and pooling

**Server and rules**  Queue typed jobs to bounded workers with reserved capacity for durable matches. Keep database handles in store. Pin a transaction to one connection. Bound total pool use across nodes. Return a correlated result as a later input. Refuse new low-priority work before overload.

**Client and delivery**  Show pending, saved or unavailable without blocking a match. Retry with the same operation identity after an unknown outcome. Re-fetch authoritative state on a version conflict.

**Proof to request**  Exhaust the pool during twelve-player fights. Delay a response past reconnect, abort a transaction and lose the reply after commit. Measure queue age, worst tick, retries and memory.

**Review decision**  Reject unbounded buffering, database calls on a tick and success before durable acknowledgment. Determine pool size from measured service time and total database headroom.

**Evidence**  [Durable writes, recovery and migration](evidence.md#ref-store) · [Index](README.md#coverage)

<a id="D03"></a>

### D03 · 6 · Characters, ownership and transfers

**Server and rules**  Characters is the sole writer. Issue a monotonically increasing checkout epoch. Require contiguous per-epoch sequence and explicit expected version on deltas. Persist receipt and answer with the write. Fence the previous owner before activating a destination.

**Client and delivery**  During transfer stop sending old area commands. Wait for baseline and the existing ready barrier. Discard stale callbacks by route epoch. Rebind the same participant to the new connection.

**Proof to request**  Pause an old area, transfer ownership then replay old writes. Send a duplicate and a gap in both orders. Kill the destination before ready. Verify only one owner can advance.

**Review decision**  Recover a gap through resynchronization. Reject unconditional last-writer-wins and two areas controlling one identity even momentarily.

**Evidence**  [Durable writes, recovery and migration](evidence.md#ref-store) · [Index](README.md#coverage)

<a id="D04"></a>

### D04 · 6 · Match result and rating transaction

**Server and rules**  Use one immutable result envelope per match, roster and rule version. Lock rating records in stable order. Commit result, participant changes, rating inputs and outputs, receipt and any publication row together. Retry the whole transaction on serialization failure. Reject same key with changed facts.

**Client and delivery**  Render the local final outcome immediately. Distinguish provisional and durable rank. Re-read the same committed receipt after disconnect. Delayed notifications carry a version and cannot demote newer state.

**Proof to request**  Kill before commit, after commit before reply and after publish before acknowledgment. Resubmit twice and race two matches for a participant. Expect a single ledger entry and rating application per committed match.

**Review decision**  An in-progress area crash voids the match. Resolve unknown commits with the durable receipt before refund or requeue. Never compute a second reward from a retry.

**Evidence**  [Durable writes, recovery and migration](evidence.md#ref-store) · [Index](README.md#coverage)

<a id="D05"></a>

### D05 · 6 · Migrations and compatibility

**Server and rules**  Record schema migration IDs, checksums and minimum compatible application version. Add optional structure, deploy compatible readers and writers, backfill in resumable batches, validate, enforce constraints, then retire old structure after rollback expires. Budget locking separately.

**Client and delivery**  Version public data, independently of SQL versions. Block incompatible sessions before a match. Recover compatible preferences after updating. A game client never runs a schema migration.

**Proof to request**  Restore a representative previous database. Interrupt every stage. Run compatible processes concurrently, verify counts, constraints and durable results, then rehearse rollback before destructive contraction.

**Review decision**  Reject changes requiring simultaneous client and database cutover without a drain. Irreversible migrations require an explicit recovery plan.

**Evidence**  [Durable writes, recovery and migration](evidence.md#ref-store) · [Index](README.md#coverage)

<a id="D06"></a>

### D06 · 6 · Backups and recovery

**Server and rules**  Schedule protected base backups and continuous WAL archiving, retention and restore drills. Restore to an isolated instance. Verify schema, receipts, publication offsets, rating totals and character fences before a controlled switch. Revoke stale access on recovery.

**Client and delivery**  During maintenance stop new matchmaking. After restoration require a fresh session and fetch committed state. Never upload an old local profile as authoritative recovery data.

**Proof to request**  Remove an archive segment in rehearsal, recover to a point before a faulty migration and compare against known committed results. Measure data loss interval and time to reopen.

**Review decision**  Choose recovery point and time objectives with the operator. A successful backup job alone is insufficient. A point-in-time rollback needs reconciliation of later externally acknowledged results.

**Evidence**  [Durable writes, recovery and migration](evidence.md#ref-store) · [Index](README.md#coverage)

<a id="D07"></a>

### D07 · 7 · Account login and recovery

**Server and rules**  Terminate authenticated TLS at auth. Use a maintained Argon2id password API, bounded workers, throttling and blocked-password checks. Keep verifier material isolated. Define enrollment, reset, revocation and support paths before enabling accounts. Keep local development identity loopback-only.

**Client and delivery**  Use a dedicated login flow with system trust checks and password manager support. Allow paste. Keep secrets out of diagnostic text. Show neutral failure and separate recovery help. Never send the password to the gate.

**Proof to request**  Test valid, invalid, throttled, revoked and recovered accounts, unavailable auth and stale clients. Inspect logs, crash reports and analytics for forbidden data. Measure login resource use at configured concurrency.

**Review decision**  The older audit’s shorter minimum is open. Recommend the current NIST single-factor guidance if password-only. Decide recovery provider and policy before inviting players.

**Evidence**  [Login, privacy and gate](evidence.md#ref-auth) · [Index](README.md#coverage)

<a id="D08"></a>

### D08 · 7 · Sessions, gate tickets and restart

**Server and rules**  Auth stores a revocable session digest. Issue the project’s signed, single-use, gate-bound 60-second ticket with a unique ID and scoped validity. Validate using an established library. Consume once atomically across gate workers before admission. Preserve spent state through the validity window or invalidate prior gate generations.

**Client and delivery**  Keep reusable session material in approved platform storage or memory. Exchange it only at auth. Connect to the assigned gate with a fresh ticket. On disconnect request a new ticket. Scope game requests to the new connection.

**Proof to request**  Race two legitimate deliveries of one ticket. Test wrong gate, expiry boundary, restart, revoked session renewal, key rotation, incompatible build and replacement of a live connection. Verify only one route remains.

**Review decision**  Decide clock tolerance, session lifetime and immediate revocation of outstanding tickets. Complete audit 8 tests and process split before any public listener.

**Evidence**  [Login, privacy and gate](evidence.md#ref-auth) · [Index](README.md#coverage)

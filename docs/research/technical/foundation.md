[Technical review at d5a833d](README.md#coverage) · [Current roadmap](../../ROADMAP.md) · Historical proposals, 21 December 2026

<a id="base"></a>

# What must keep working

**Existing baseline and protections**  ·  12 entries

Steps 1–4c2. These are regression contracts for systems already in use. Each row says how a later change could break them and what to prove before shipping that change.

<a id="B01"></a>

### B01 · 1 · TCP, TLS and packet contracts

**Server and rules**  Keep net responsible for framed delivery. Generate size, rate, direction and allowed-state checks from protocol. Bound send queues and preserve ordered reliable events. Discard superseded snapshots before handing bytes to TCP.

**Client and delivery**  Check the frozen Hello prefix before interpreting a changed layout. Predict without relying on cross-channel arrival order. Rebuild the world after EnterArea and acknowledge AreaReady before commands.

**Proof to request**  Replay partial frames, a coalesced read, final packet followed by close, stale area messages and wrong builds. Deliver a result before and after the matching state. No lost final packet or command in a previous match.

**Review decision**  Keep TLS over TCP. Preserve the two logical channels even though production currently shares a stream. Review every wire migration against both ends.

**Evidence**  [Transport, visibility and scheduling](evidence.md#ref-wire) · [Index](README.md#coverage)

<a id="B02"></a>

### B02 · 2 · Visibility and the world model

**Server and rules**  Area sends a full visible baseline, then filtered changes. Resolve audience per recipient before encoding entity references, damage, sound or auras. Keep private request IDs on the owner route.

**Client and delivery**  ClientState indexes authoritative units by stable network identity. On compaction remap surviving landmarks, tracks, selection and pending clicks. On disappearance drop derived cues and references. Rebuild persistent state on re-entry.

**Proof to request**  Run three actors, drop the middle one during Shard flight and bring it back while an aura is active. The survivor keeps the same hand and trajectory. No hidden target coordinates or prior one-shot cue may appear.

**Review decision**  Audit each new message for audience and re-entry before adding fields.

**Evidence**  [Transport, visibility and scheduling](evidence.md#ref-wire) · [Index](README.md#coverage)

<a id="B03"></a>

### B03 · 3 · Live combat and request identity

**Server and rules**  Gate routes a reliable cast by seat. Area admits, queues or refuses. Keep admission distinct from later launch, stop, miss and impact. Preserve the original request through pending stop, replacement and cancellation.

**Client and delivery**  Submit immediately where legal. Associate answers before splitting events into display lists. Track predicted state by request and strike. Only the matching refusal may undo it. Escape prioritises the visible bar.

**Proof to request**  Repeat the instant Impale press at +4 and +11 steps, batched and split. Require one strike, trail, marker and sound. Keep owner and observer contact at the reviewed frames 13 and 18 for that fixture.

**Review decision**  Any change to answer identity or receive order needs a compatibility test before adding new attacks.

**Evidence**  [Spell admission, impact and queues](evidence.md#ref-cast) · [Index](README.md#coverage)

<a id="B04"></a>

### B04 · 4 · Response, targeting, camera and sound

**Server and rules**  Log accepted input index, authoritative target, cast reason, combat result and step in a diagnostic capture outside the hot path. Rules consume the same sanitized command regardless of input device.

**Client and delivery**  Pick from the displayed camera at button-down. Require a qualifying release and stable target identity. Sample held movement once. Clear unsampled actions on focus loss. Use cue identities to suppress replayed audio.

**Proof to request**  Check held Space across windows, release outside, both focus orders, occlusion, camera turn plus click, rescale and death. Compare key, first motion, server admission, visible hit and audio separately.

**Review decision**  Human response and sound judgement stays with Hampus. Automated checks can establish timings and duplicates now.

**Evidence**  [Feedback and presentation](evidence.md#ref-view) · [Index](README.md#coverage)

<a id="B05"></a>

### B05 · 4b / 4c · Replaceable content and Rogue reference

**Server and rules**  Keep class rules and collision independent of a visual rig. Start the free set without client archives. Preserve the reference spell rows and loadout as controls.

**Client and delivery**  Resolve appearance, item, attachment, motion, icon and sound roles from the set. Handle missing optional attachments explicitly. Report missing required hit markers at validation.

**Proof to request**  Play a free Rogue mirror round, identify all eleven abilities by normal-speed film and then by sound alone. Compare reference outcomes across sets. Test with WoW files unavailable.

**Review decision**  The original Rogue listening and feel judgement remains open. Freeze Rogue and Mage as regression controls.

**Evidence**  [Replaceable content](evidence.md#ref-content) · [Index](README.md#coverage)

<a id="B06"></a>

### B06 · 4c2 · One client path, including offline

**Server and rules**  Feed approved offline scenarios and online commands through the same game functions. The server alone controls live time and outcomes. Keep asset and input dependencies outside game.

**Client and delivery**  Studio translates platform events and presents frames. Shared client handles actions, views, casts and sound cues. An automatic target refresh cannot make a second player-selection sound.

**Proof to request**  Replay a cast with a refusal and a vanished target through both front ends. Compare observable outcomes, selection sound count, startup and end of round. Keep checkdeps import limits.

**Review decision**  Reject a shortcut that only works inside Studio, a second content loader or an offline-only gameplay branch.

**Evidence**  [Feedback and presentation](evidence.md#ref-view) · [Index](README.md#coverage)

<a id="B07"></a>

### B07 · 4d1.1 · Rows, loadouts and knowledge

**Server and rules**  Validate class stats, fixed gear, allowed level, passives, class spells, target rules and typed effects together. Reject unknown references and invalid combinations before creating a match.

**Client and delivery**  Build action bars from known spells and approved slot rows. Present separate availability, resources, target reason and proc readiness. Derive cost and timings from common functions.

**Proof to request**  Load both sets and reject a broken passive, missing effect or unknown action. Attempt an unlearned spell and a valid one from a different slot. Only actual knowledge grants authority.

**Review decision**  Keep shared gameplay data independent of art. Replace temporary class identities via the build plan, preserving stable numeric references during migration.

**Evidence**  [Builds, conditions and talent changes](evidence.md#ref-rules) · [Index](README.md#coverage)

<a id="B08"></a>

### B08 · 4d1.2 · Action, impact and missile presentation

**Server and rules**  Emit wound, absorb, miss, interruption and death facts in resolution order. Preserve existing flight math including minimum distance, discrete rounding and the original random draw order.

**Client and delivery**  Client plays prep, launch and impact separately. Keep confirmed flight alive through expected arrival plus the existing allowance. Maintain landmarks across visibility changes. Stop only the matched strike on correction.

**Proof to request**  At 30 yd and 38 yd/s expect 48 simulation ticks of flight. Recheck documented frames 60 and 61, a missing result and two launches with the first hit delivered with the second launch. No transferred hit.

**Review decision**  When several missiles of one kind can overlap, prove matching or introduce a bounded launch identity for those events. Timestamps alone cannot distinguish simultaneous hits.

**Evidence**  [Feedback and presentation](evidence.md#ref-view) · [Index](README.md#coverage)

<a id="B09"></a>

### B09 · 4d1.3 · Stored shots, procs and inheritance

**Server and rules**  Advance serial recharge before commands. Apply qualifying hits only to the attacking caster’s own status. Resolve maximum-stack transitions once, preserve the current cast’s captured bonuses and consume on the existing launch boundary. Spread on death before teardown.

**Client and delivery**  Drive stacks, glow, cooldown and shot count from acknowledged state plus individually reversible predictions. Reconstruct remaining time and charges on re-entry. Keep target marks separate by caster.

**Proof to request**  Two casters infect one victim. Test simultaneous tick and death, a dead source, tied eligible recipients, full storage, three stacks refreshed and a cancelled fast Beam. Verify amount, owner and count.

**Review decision**  Keep the current nearest living ally within 10 yards in sight, lowest ID for ties and original caster attribution. Reopen transfer semantics before swapping a build or life.

**Evidence**  [Builds, conditions and talent changes](evidence.md#ref-rules) · [Index](README.md#coverage)

<a id="B10"></a>

### B10 · 4d1 · Tooltips, live values and icons

**Server and rules**  Share amount endpoints, cooldown and cost logic. Keep roll selection exclusively in combat. A remote periodic amount can use fixed-build reconstruction only while unique and reproducible.

**Client and delivery**  Recompute hovered content on target, stack, lockout, recharge or view change. Preserve displayed duration, dispel metadata, clipping, focus and click separation.

**Proof to request**  Compare next RNG draw and whole event stream after repeated hovers. Load two valid builds giving different ticks. Fail closed on ambiguous numbers. Recheck small windows and simultaneous click and focus changes.

**Review decision**  Before variable builds ship, replicate the permitted applied amount or use an approved nonnumeric description. Never substitute the viewer’s stats.

**Evidence**  [Player actions and presentation](evidence.md#ref-ui) · [Index](README.md#coverage)

<a id="B11"></a>

### B11 · Grounded stride, jumps and landing casts

**Server and rules**  Preserve guessed movement versus resolved action identities. Keep the 64-slot steering queue separate from late jump receipt. Use accepted takeoff and actual landing for same-step eligibility. Keep verified stop requests and queue replacement rules.

**Client and delivery**  Replay retained inputs with restrictions at known boundaries. Track distinct flights until evidence for each. Derive stride from actual travel excluding reconciliation. Show a landing once, never replay historical markers.

**Proof to request**  Retain input 235 recovered on 239, disputed 1 through 64, both 4.75-yard cases, early stop, both command orders, root and same-step ceiling contact. Reorder reliable results and snapshots.

**Review decision**  The 3.695-yard running-jump case and pre-landing cross-step association remain separate decisions. Never fix them with smoothing or an unapproved delay.

**Evidence**  [Travel, steering and reconciliation](evidence.md#ref-motion) · [Index](README.md#coverage)

<a id="B12"></a>

### B12 · 4d1.4 · Both Lunges

**Server and rules**  Resolve horizontal direction once from the legal enemy at launch. Melee budget is gap less reach. Caster budget is 15 yd away. Sweep first progress before paying. Floor, walls and control may truncate the path.

**Client and delivery**  Predict one body on the request. Match the reliable end to travel serial and owner request. Apply held and turning flags at receipt. Only the full snapshot supplies precise owner position. Remotes use filtered boundaries.

**Proof to request**  Check 8 and 25 yd starts, moving target, wall, repeated interruption, stale end, reconnect and a whole path between reports. Preserve the direct 0.105 yd displayed reversal in its original fixture.

**Review decision**  Keep the temporary Sprint cue separate from acceptance of the mechanics. The recorded delayed 8.836 yd correction remains a limitation.

**Evidence**  [Travel, steering and reconciliation](evidence.md#ref-motion) · [Index](README.md#coverage)

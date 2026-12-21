[Technical review at d5a833d](README.md#coverage) · [Current roadmap](../../ROADMAP.md) · Historical proposals, 21 December 2026

<a id="look"></a>

# Original presentation and parallel technical work

**Presentation and technical studies**  ·  9 entries

Keep both development sets as controlled comparators for now. An original public distribution is a separate acceptance gate. The references and the preview poses do not authorize any asset purchase, import or commission.

<a id="V01"></a>

### V01 · 10 · Characters, equipment and anatomy

**Server and rules**  Keep weapon stats, swing time, reach and spell ownership in the validated build. Publish allowed appearance IDs. Cosmetic form changes cannot move hit volumes, change timing or select attacks.

**Client and delivery**  Resolve anatomy, motion family, emitters, attachment roles and foley independently of gear. Compare forearm blades and rear tendrils against shoulder crystals and a core. Keep the temporary sword and dagger for regression. Preview machine fists or wire, free psychic hands, cursed tools and channels as sketches.

**Proof to request**  Inspect rear recognition and enemy warning at normal distance, both directions, with and without equipment meshes. Exercise moving Slash, Rend, both Impales and emitter loss. Test missing optional bones gracefully.

**Review decision**  Reject sword grip dependency, false reach, hidden warning, clipped tendrils or missing required origin. Decide silhouette before commissioning motion. A carried sword is only a visual proposal.

**Evidence**  [Rig, silhouette and feedback](evidence.md#ref-art) · [Index](README.md#coverage)

<a id="V02"></a>

### V02 · Locomotion · low run, strafe and reversal

**Server and rules**  Keep displacement, turn rate, collision and facing untouched. Derive progress from travelled distance after the solver. Exclude reconciliation offsets, visual smoothing, teleports and platform movement. Preserve a clear action-state signal for scripted travel.

**Client and delivery**  Compare compact opposing arms with swept-back arms over identical legs. Synchronize contact foot through strafes and reversals. Align a planted change to the actual heading change without locking input. Blend into stationary pressure at a wall. Retarget by roles and rest pose.

**Proof to request**  Test 90° and 180° changes on both legs, strafing into a corner, start-stop, wall friction, rapid facing changes and network snaps. Measure stance-foot drift, slip, body clearance and first readable direction.

**Review decision**  Reject extra stopping time, foot movement caused by correction or a pose that loses the weapon line. A new clip is justified only by a specific missing contact.

**Evidence**  [Rig, silhouette and feedback](evidence.md#ref-art) · [Index](README.md#coverage)

<a id="V03"></a>

### V03 · Jump, landing, Lunge and Dash playback

**Server and rules**  Keep physical takeoff, path start, collision end and actual landing distinct. Publish effective phase and identity to visible observers. A landing cue may never admit a cast. Preserve corrections and interruptions.

**Client and delivery**  Resample preparation and airborne intervals separately. Reserve a compressed stationary recovery and an immediate running contact. Use forward commitment and a distinct retreat pose with ground travel suppressed during flight. Recover the correct phase on late entry. Compare explosive ninja footwork on Dash with Living Weapon biology on Lunge. Dash pushes from a planted foot. A taut tendril pulls melee torso-first or drives the caster back into a brace. The enemy stays put. Neither move tracks after launch.

**Proof to request**  Repeat direct and delayed takeoff, late confirmation, refused jump, ceiling, shortened travel, landing attack and direction reversal. Compare sole height on contact and the next step, observer phase and cue counts. Start both moves ready. At gameplay distance, mute the recording and hide the bar. Compare forward Dash with melee Lunge and backward Dash with caster Lunge. Ask which move the opponent used and which remains available, including after a wall stop.

**Review decision**  Reject fast backwards walking, a held pose that hides arrival, a historical landing replay or a changed physics duration to fit an asset. If players make different choices but cannot identify the move, revisit animation first. Preserve the movement clock and immediate control. Any new animation or redesign requires separate approval.

**Evidence**  [Rig, silhouette and feedback](evidence.md#ref-art) · [Index](README.md#coverage)

<a id="V04"></a>

### V04 · Attack choreography, readiness, VFX and sound

**Server and rules**  Keep request, accepted cast, contact, hit outcome and death as separate facts. Emit only visible facts. Coalesce cosmetic density independently of gameplay. Keep a testable order for overlapping casts and interrupts.

**Client and delivery**  Compose body, attachment trail, target compression, shield impact, interrupt sound and optional camera response by outcome. Keep vital warnings above decoration. Give light cuts, heavy commitments, absorbed hits and misses distinct signatures. Respect reduced motion.

**Proof to request**  Compare muted, greyscale, crowded, stationary and moving fights. Inspect both views at normal speed and frame advance around collision. Count duplicate trails and sounds after refusal, re-entry and reconciliation.

**Review decision**  Reject extra control delay, false hit confirmation, motion masking a warning, loudness as the only distinction or six simultaneous effects concealing a rescue.

**Evidence**  [Rig, silhouette and feedback](evidence.md#ref-art) · [Index](README.md#coverage)

<a id="V05"></a>

### V05 · 10 · Maps, names, original content and exit from WoW

**Server and rules**  Use a versioned original content manifest and validated map data. Keep stable internal references through renames. Check server package dependencies as well as client ones. Keep local baseline fixtures isolated from shipping inputs.

**Client and delivery**  Replace models, motion, icons, sounds, typography, strings, maps and fallbacks through the content loader. Track provenance and license for every shipped dependency. Use original branding and class names only when approved.

**Proof to request**  Build on a clean machine without WoW paths or test content. Inspect reachable references, credits, binaries, texts and packaged archives. Play every released action, role, objective, menu and fallback on that install.

**Review decision**  Retire the comparator only once equivalent coverage survives independently. The public gate requires removal of WoW material and names. A working development set alone is insufficient.

**Evidence**  [Rig, silhouette and feedback](evidence.md#ref-art) · [Index](README.md#coverage)

<a id="V06"></a>

### V06 · Parallel · Cooked assets and maps

**Server and rules**  Define versioned typed outputs with source dependency manifest, stable IDs, units, coordinate basis, collision, markers and paths. Validate references and size limits at cook time. Server loads only rules and spatial products it needs.

**Client and delivery**  Use the same content resolution path for cooked geometry, rig, animation, textures and sound. Reject incompatible formats before joining. Resolve dependencies before activation. Keep transient render handles out of content IDs.

**Proof to request**  Rebuild twice, change one transitive dependency, truncate a product, remove a marker, change a scale and load a mismatched client/server pair. Compare movement, sight and ground contact to source fixtures.

**Review decision**  Reject a second content database, divergent coordinate transforms, nondeterministic ordering or hidden dependence on source files in a clean install.

**Evidence**  [Builds, renderer and platform](evidence.md#ref-cook) · [Index](README.md#coverage)

<a id="V07"></a>

### V07 · Parallel · Shadows and map rendering

**Server and rules**  Preserve the same collision, visibility and line-of-sight decisions on all graphical settings. Exclude hidden actors from presentation data. Never make a gameplay check depend on GPU visibility.

**Client and delivery**  First test one light-space depth pass, visible-only caster list and explicit depth-write to sampling synchronization. Stabilize the projection and bias. Verify animated and alpha-tested silhouettes. Treat water, transparent effects, particles and interior portals as separate render proofs.

**Proof to request**  Test grazing light, moving armour, corners, an invisible unit and a control marker. Record GPU cost, frame tails, shimmer and leaks on supported devices. Compare gameplay logs with shadows absent.

**Review decision**  Reject hidden-player shadows, detached feet, warnings lost in darkness or an extra gameplay visibility query. Scope cascades and complex materials only after profiling.

**Evidence**  [Builds, renderer and platform](evidence.md#ref-cook) · [Index](README.md#coverage)

<a id="V08"></a>

### V08 · Parallel · Windows core and game

**Server and rules**  Build core and deterministic game tests on Windows first. Audit widths, byte order, packing, paths, clock assumptions and floating-point flags. Pin toolchains and compare ordered traces. Keep the simulation free of platform APIs.

**Client and delivery**  For a later playable client implement the existing platform contract for keyboard, mouse capture, focus, text, timing, file I/O, audio and graphics. Keep one normalized action stream. Gate native events through U05 and U07.

**Proof to request**  Cross-read fixed wire fixtures, replay identical commands and compare first differing state. Exercise focus loss and repeated keys. Record render and simulation timings separately.

**Review decision**  Do not promise cross-platform bit identity until proved. A successful core build does not establish a playable Windows client. No platform-specific gameplay branch.

**Evidence**  [Builds, renderer and platform](evidence.md#ref-cook) · [Index](README.md#coverage)

<a id="V09"></a>

### V09 · Parallel · Hero-game research before 4g

**Server and rules**  Model time from death back to contest as wait plus route plus regroup. Compare individual and grouped return schedules, composition restrictions, ultimate retention and overtime using identical recorded fights. Track availability of counters alongside time to die.

**Client and delivery**  Compare what teammates can see about return, route cost, ultimates and role vacancy. Record when a player could choose to regroup or swap. Separate HUD omissions from rule failures.

**Proof to request**  Replay staggered deaths, a wiped side, a late support swap and a final defence. Compare return cohorts, uncontested time, repeated late deaths, refill incentives and contest duration.

**Review decision**  Existing hero games supply hypotheses. Choose parameters only from this game’s map travel and combat evidence. Stop if swaps become automatic or a point cannot resolve.

**Evidence**  [Playtest, roster and pace evidence](evidence.md#ref-review) · [Index](README.md#coverage)

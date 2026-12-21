[Technical review at d5a833d](README.md#coverage) · [Current roadmap](../../ROADMAP.md) · Historical proposals, 21 December 2026

<a id="screen"></a>

# Choice, interface and access

**Interface plan**  ·  8 entries

Use the current UI model as a read-only projection of game and session state. The UI emits typed actions through the same command path as the keyboard. It never writes a local version of the rules.

<a id="U01"></a>

### U01 · 5 · Class, spec and talent selection

**Server and rules**  Publish legal choices for the participant and the public confirmed loadouts. Apply the whole choice with a revision and a clear refusal. Validate again at round lock. A stale selection cannot replace a later accepted one.

**Client and delivery**  Separate draft, awaiting confirmation, locked and inspected opponent. Preview the actual resolved spells, changed actions and costs. Preserve bindings by action or slot according to the agreed binding semantics.

**Proof to request**  Choose all eight combinations in each worked spec. Change spec while hovering, submit twice, cross the lock tick, reconnect and inspect the opponent. Check the shown and playable kit agree.

**Review decision**  Decide reveal and locking together so last-second counterpicking cannot be achieved by network ordering. No silent fallback talent.

**Evidence**  [Player actions and presentation](evidence.md#ref-ui) · [Index](README.md#coverage)

<a id="U02"></a>

### U02 · 5 · Score, objective and allies’ health

**Server and rules**  Supply a compact team projection by participant with health, maximum, life, role and availability. Separate permitted party status from spatial visibility. Obtain score and objective from G02–G03. Issue a baseline on roster change.

**Client and delivery**  Build stable party slots, readable health and control indicators, team scores, contest and overtime. Hidden allies with status are not pickable in world space. Bind actions to stable recipients.

**Proof to request**  Swap two fighters, disconnect a healer, change maximum health, cross sight twice, die on the point and resize mid-contest. Check no invisible enemy coordinates and no target shifts when rows move.

**Review decision**  Decide what teammates outside visibility can reveal and whether exact enemy resources may appear. Reject duplicate state in the HUD.

**Evidence**  [Player actions and presentation](evidence.md#ref-ui) · [Index](README.md#coverage)

<a id="U03"></a>

### U03 · 5 · Frames, plates and clickable buttons

**Server and rules**  Validate target identity, life, relation and visibility individually for every click-driven command. Buttons never bypass spell validation. Distinguish stale recipient from an intentional untargeted action.

**Client and delivery**  Use one ordered hit test over displayed widget geometry and world picking. Capture the winning action and identity on button-down. Require valid release, consume once and cancel on drag, focus loss or removal. Preserve camera capture.

**Proof to request**  Try overlapping nameplates, a disabled button, movement between press and release, a despawn and renumber, window focus transfer and a drag across bars. Count outgoing requests.

**Review decision**  Define UI priority and press versus release explicitly per existing action type. Reject click-through and two commands for one physical action.

**Evidence**  [Player actions and presentation](evidence.md#ref-ui) · [Index](README.md#coverage)

<a id="U04"></a>

### U04 · 5 · Remaining tooltips and discoverability

**Server and rules**  Publish enough public modifiers to compute inspected values or deliberately omit unknown numbers. Multiple builds invalidate fixed-build reconstruction for some periodic amounts. Provide authorized snapshot amounts keyed by the aura instance where exact damage is required.

**Client and delivery**  Reuse the current tooltip renderer for altered talents, controls, objective, buffs and settings. Resolve range, costs and charges from live rules. Show source and remaining time without changing state. Reflow on font scaling and keyboard focus.

**Proof to request**  Two casters with different builds apply the same damage effect, one leaves sight and one transfers it. Inspect after joining late. Compare with server amounts and verify no extra random draw.

**Review decision**  A guessed periodic value is a blocker. Prefer a truthful qualitative line to disclosure of a hidden build or an incorrect tick.

**Evidence**  [Player actions and presentation](evidence.md#ref-ui) · [Index](README.md#coverage)

<a id="U05"></a>

### U05 · 5 · Rebinding and input devices

**Server and rules**  Keep the wire expressed as actions, directions and validated targets. Device identity cannot grant faster repetition, extra precision or additional simultaneous commands.

**Client and delivery**  Route hardware events into one action map. Capture and resolve conflicts, including modifiers, reserved navigation and reset. Apply dead zones to a proposed gamepad adapter before quantization. Clear held and pending state on focus changes or remap.

**Proof to request**  Complete a fight without default keys, rebind while held, switch layouts, unplug a device while moving, press during chat and reconnect. Verify releases, prompt glyphs and no stuck movement.

**Review decision**  Gamepad support is a separate scope decision. Every required keyboard action needs a reachable alternative. Do not add a hidden convenience cast path.

**Evidence**  [Player actions and presentation](evidence.md#ref-ui) · [Index](README.md#coverage)

<a id="U06"></a>

### U06 · 5 · Settings and accessibility

**Server and rules**  Keep UI preferences local by default. Validate any later profile sync independently of game commands. A preference must never change match data, target geometry, hidden information or a warning’s timing.

**Client and delivery**  Use versioned values with validation and reset. Apply text scale, contrast, redundant shapes, reduced shake and independent cue levels through existing styles and mixer. Recompute layout and hit regions together. Preview display changes with recovery.

**Proof to request**  Compare scaled text at small and wide sizes, muted audio, greyscale, rapid action, malformed preferences and interrupted save. Require the same actionable warning and keyboard route.

**Review decision**  New settings still require approval. Reject a reduced-effects option that removes a danger tell or a style that communicates through colour alone.

**Evidence**  [Player actions and presentation](evidence.md#ref-ui) · [Index](README.md#coverage)

<a id="U07"></a>

### U07 · 5 · Text entry, composition and focus

**Server and rules**  Validate committed strings by field, encoded length and allowed content. Separate display names, chat and commands. Never interpret player text as a widget template or log directive.

**Client and delivery**  Route composition, committed text, selection, clipboard and editing separately from gameplay. Move and delete by user-perceived characters. Escape closes composition before closing a field. Give focus back without replaying held keys.

**Proof to request**  Test Japanese composition, combining accents, emoji sequences, a long paste, malformed input, Escape during composition and a movement key held through focus change.

**Review decision**  Do not send pre-edit text. Reject accidental spells, split characters or a client-only message length guard.

**Evidence**  [Player actions and presentation](evidence.md#ref-ui) · [Index](README.md#coverage)

<a id="U08"></a>

### U08 · 5 · First playable session

**Server and rules**  Expose existing readiness, unavailable reasons and match state to training prompts. Diagnostics of learning stay local until collection has a purpose and approval. Avoid special tutorial combat rules.

**Client and delivery**  Teach selection, movement, basic attack, cancellation, interrupt and objective through real controls and context. Let players dismiss and revisit. Change prompts after a remap.

**Proof to request**  Without a manual have a newcomer choose a build, locate an ability, target, respond to a cast and explain one death. Repeat after key changes.

**Review decision**  If instruction is compensating for an invisible state, fix the state first. No additional permanent mode is implied.

**Evidence**  [Player actions and presentation](evidence.md#ref-ui) · [Index](README.md#coverage)

# The road from Dash to team combat

**Historical technical review · 21 December 2026 · Planning only**

Read [current gameplay work](../../ROADMAP.md#gameplay-todos) first. This review records the proposals at `d5a833d` and `1b98009`. The playtest at `2923396` subsequently added Dash, practice, shared tendril and Impale knockback. The [Strain comparisons](../Strain.md) have their own scope. The 19 experiments below reflect the earlier list. Use the [current experimental section](../../ROADMAP.md#experimental-gameplay-mechanics) for changes since then.

Each entry pairs the server rule with what the client may show and a way to challenge the design. The links into code refer to the revision examined. No additional development is authorised by this review.

117 entries across 18 roadmap steps, all 19 experiments and supporting work. The entries include completed foundations to preserve, future work and decision gates. No implementation permission is implied.

[Recommendation](#start) · [Roadmap index](#coverage) · [Technical decisions](#contracts) · [What must keep working](foundation.md#base) · [Living Weapon · movement, power and combat](living-weapon.md#build) · [Specs and talents · all twelve choices](talents.md#builds) · [Experimental roadmap · 19 independent comparisons](experiments.md#experiment) · [Fighters, healing and counterplay](roster.md#roster) · [Objectives, lives and proof of depth](objectives.md#match) · [Choice, interface and access](interface.md#screen) · [Durability, accounts and access](storage.md#store) · [Matches for real players and release readiness](services.md#service) · [Original presentation and parallel technical work](presentation.md#look) · [Evidence by system](evidence.md#sources) · [External reading](references.md#references)

<a id="start"></a>

## Review brief

<a id="note0"></a>

### How to use the plan

**A decision document for Hampus · 21 December 2026**

The next build I recommend is directional Dash on the existing Lunge solver. The next comparison is one chase where the defender can choose a pillar or an interrupt. If both sides always Dash together and preserve the same gap, the ability is probably another compulsory key. Keep the foundation and reconsider the button.

The technical spine is small. One simulation owns movement and combat. One effective build supplies prediction, tooltips and authority. One match owns lives and objectives. Durable services receive facts at explicit boundaries. Add each new capability in a playable slice. A class framework, general rules language, universal resource graph and distributed service mesh would all be premature.

This review uses the executable baseline on main at d5a833d and the extra roadmap on codex/anime-research at 1b98009. The latter includes the experimental section and earlier status text. Where they differ, current behaviour comes from main. Rules come from decisions in DESIGN and the numbers audit. Every new policy, schema, example and ordering below is a recommendation for review. No experiment is approved even for prototyping.

Every feature card has a server contract, player or observer contract, falsification case and decision. The evidence key on each card leads to actual code and references. The extra rows on release, safety and later sketches protect the boundaries of the roadmap. They do not enlarge the agreed roster or authorize new work.

<a id="note1"></a>

### Recommended build order

**Small vertical slices with a rollback point**

1. Freeze the current Lunge duel and record the uncertain-contact problem. Separate a key that never left the client, a refused cast, a missed attack and an accepted hit that was absorbed. Make a solo comparison possible with existing test peers. This is diagnostic work alongside Dash, not a requirement to find a second person before building.

2. Dash. First prove direction and collision offline through the existing simulation, then the typed request, owner replay and observer continuity through two clients. Same branch, separately reviewable changes. Leave held movement, charge timing, Lunges and cast ordering unchanged. Remove the proposed row to disable the new action before shipping an unsatisfactory design. A wire change still needs a compatible build on both sides.

3. Victim displacement. Establish impact ownership and forced movement with Impale. Keep damage fixed. Reuse it for Open Core and Clash. Then add Strain, visible stages, the two ultimates, Last Stand and finally Clash. Each consequence needs a playable test before combining them.

4. Build selection and talents. Introduce the minimum shared heal and friendly targeting operations where a talent first needs them. Confirm all sixteen Living Weapon builds. Run 4d2 before multiplying the roster. A failing duel returns to the measured problem. Only the user decides whether the game is fun.

5. Living Weapon healer and 2v2, then Machine Body, then the point with twelve seats, respawn and swaps. Co-develop only the small interface needed to exercise each slice. Finish step 5 as a coherent interface. Research storage, animation, maps and operations in parallel on separate files.

6. Storage, accounts, concurrent matches, groups and the process split. Run an internal evening with twelve players before trusting the public path. Extend arenas, roster, payload and other maps in the documented order. An original distributable build and operating safeguards precede outside access.

For two threads, give the runtime owner the shared contract and its producer and consumer. Give the other thread a read-only reference, opposing traces, design comparisons or independent asset analysis. Never have both invent the same wire format or edit the same live module. Record the reviewed base, files, new names, values, evidence and rollback before each implementation request.

**Reference inputs**  [docs/ROADMAP.md](https://github.com/hamros1/engine/blob/d5a833d903f7ebc776af4190d3baa3b85e3eaa5e/docs/ROADMAP.md) · [docs/ROADMAP.md · research](https://github.com/hamros1/engine/blob/1b98009e2a21b14b85aa297b3b37c30288124f25/docs/ROADMAP.md) · [docs/STATUS.md](https://github.com/hamros1/engine/blob/d5a833d903f7ebc776af4190d3baa3b85e3eaa5e/docs/STATUS.md) · [docs/DESIGN.md](https://github.com/hamros1/engine/blob/d5a833d903f7ebc776af4190d3baa3b85e3eaa5e/docs/DESIGN.md) · [docs/audit/living-weapon-numbers.md](https://github.com/hamros1/engine/blob/d5a833d903f7ebc776af4190d3baa3b85e3eaa5e/docs/audit/living-weapon-numbers.md)

<a id="coverage"></a>

## Roadmap index

Ranges link to the first and last entry. Each ID is a reference in this review, not a proposed engine name.

| Scope | Subject | Cards |
|---|---|---|
| 1 | Transport contract | [B01](foundation.md#B01) |
| 2 | World model | [B02](foundation.md#B02) |
| 3 | Live fight | [B03](foundation.md#B03), [B08](foundation.md#B08) |
| 4 | Response and feel | [B04](foundation.md#B04), [B11](foundation.md#B11), [M11](living-weapon.md#M11), [G09](objectives.md#G09), [G10](objectives.md#G10) |
| 4b | Replaceability | [B05](foundation.md#B05), [V05](presentation.md#V05) |
| 4c | Free Rogue reference | [B05](foundation.md#B05), [V04](presentation.md#V04) |
| 4c2 | Shared client | [B06](foundation.md#B06) |
| 4d1 | Both worked specs and all planned additions | [B07](foundation.md#B07)–[B12](foundation.md#B12), [M01](living-weapon.md#M01)–[M11](living-weapon.md#M11), [T00](talents.md#T00)–[T12](talents.md#T12), [R01](roster.md#R01), [R02](roster.md#R02) |
| 4d2 | Depth gate | [R01](roster.md#R01), [R02](roster.md#R02), [G09](objectives.md#G09), [G10](objectives.md#G10) |
| 4e | Ally combat and healer | [R03](roster.md#R03), [R04](roster.md#R04), [G06](objectives.md#G06) |
| 4f | Machine Body | [R05](roster.md#R05)–[R07](roster.md#R07) |
| 4g | One point, respawn and swapping | [G01](objectives.md#G01)–[G05](objectives.md#G05), [V09](presentation.md#V09) |
| 5 | Interface | [U01](interface.md#U01)–[U08](interface.md#U08), [B10](foundation.md#B10) |
| 6 | Storage | [D01](storage.md#D01)–[D06](storage.md#D06) |
| 7 | Accounts | [D07](storage.md#D07), [D08](storage.md#D08), [S07](services.md#S07) |
| 8 | Matchmaking, arena and services | [S01](services.md#S01)–[S10](services.md#S10), [G06](objectives.md#G06) |
| 9 | Other classes, maps and balance | [R08](roster.md#R08)–[R12](roster.md#R12), [G07](objectives.md#G07), [G10](objectives.md#G10) |
| 10 | Original world, names and release | [V01](presentation.md#V01)–[V05](presentation.md#V05), [S13](services.md#S13) |
| Extra | Weapon silhouettes and movement | [V01](presentation.md#V01)–[V04](presentation.md#V04) |
| Extra | Living Weapon playtests and burst test | [R01](roster.md#R01), [R02](roster.md#R02), [R04](roster.md#R04), [G09](objectives.md#G09), [G10](objectives.md#G10), [M04](living-weapon.md#M04), [M11](living-weapon.md#M11) |
| Experimental | Combat rhythm and impact | [X01](experiments.md#X01)–[X05](experiments.md#X05) |
| Experimental | Movement | [X06](experiments.md#X06), [X07](experiments.md#X07) |
| Experimental | Living Weapon duel | [X08](experiments.md#X08)–[X12](experiments.md#X12) |
| Experimental | Living Weapon resources | [X13](experiments.md#X13)–[X17](experiments.md#X17) |
| Experimental | Ultimates and team defence | [X18](experiments.md#X18), [X19](experiments.md#X19) |
| Parallel | Shadows, Windows, cook, storage and hero research | [V06](presentation.md#V06)–[V09](presentation.md#V09), [D01](storage.md#D01)–[D06](storage.md#D06) |
| Before public | Server separation, integrity, privacy, patching and crash reports | [D07](storage.md#D07), [D08](storage.md#D08), [S05](services.md#S05), [S06](services.md#S06), [S08](services.md#S08)–[S14](services.md#S14), [U05](interface.md#U05)–[U08](interface.md#U08), [V05](presentation.md#V05) |
| Deferred | Larger battles and creatures | [G08](objectives.md#G08), [R11](roster.md#R11) |
| Adjacent | Open DESIGN proposals and death review | [R13](roster.md#R13), [S11](services.md#S11), [X18](experiments.md#X18) |

<a id="contracts"></a>

## Technical decisions and counterexamples

<a id="note2"></a>

### A · Clock and ownership

**What can happen in the same step**

On main, game.step advances time, recharges, scans valid jump intent, executes ordered commands, moves units, processes deferred wind-ups, updates casts, advances projectiles, auras, swings, regeneration and combat, then evaluates the match. Several phases rotate the first unit. An instant can resolve before movement. A queued action may start in the same update as a completion. Consequently “do this on hit” is insufficient to specify a new rule.

Use three identities with different lifetimes. A connection request identifies a press. An actor and execution identity identify the accepted effect even after reconnect. A participant and life identify the valid recipient. Keep existing request, series, jump and travel serials wherever sufficient. Add a life boundary when respawn first requires it. Projectiles and links explicitly choose whether they can outlive a source. No transport slot or display index is a permanent identity.

At button-down freeze the intended action and applicable target or vector. Submit promptly. Predict only with local evidence. Server classification uses the actual modified cast, controls, resources and current physical state. A queued choice has no premature answer. A valid replacement supersedes the older wait. A rejected action leaves it intact. Admission, interrupted completion, launch and impact are separate facts. Escape retains visible-cast priority. A launched action cannot be undone by cancellation.

Separate pure evaluation from mutation at the narrowest seam. Evaluate legality without a random draw or emitted effect. Recheck mutable dependencies at the actual commitment. Commit resources, charges and cooldown once. Emit the real launch only if it exists. Then resolve hit, mitigation, absorb, effective health change, response and death under the existing ordering. Avoid a new all-purpose event bus or reordering ordinary spells.

Replay state and cues separately. An authoritative body plus covered request history drives physics. Client simulation cannot reuse displacement created by drawing corrections. Start with a visible baseline, then process filtered deltas. If a newer snapshot needs a missing reliable fact, keep a bounded waiting state and a recovery baseline. Never send an invisible target’s identity just to complete a visual. Re-entry reconstructs remaining phases without replaying prior impacts.

**Evidence**  [Spell admission, impact and queues](evidence.md#ref-cast) · [Travel, steering and reconciliation](evidence.md#ref-motion) · [Transport, visibility and scheduling](evidence.md#ref-wire)

<a id="note3"></a>

### B · Dash and packet budget

**A concrete review of the proposed extension**

Current travel derives an axis from an enemy. rules.d, cast_.whyNot, travel.displace, server translation, queued Cast, UseSpell and client Feedback all need the same target policy. Separate travel direction from who is moved. Ground progress and collision stay in beginTravel, advanceTravel and sweep. Declare the mode in typed content. Reject a directional move with a hostile target requirement or any unauthorised extra payload.

Proposed CastSpell extension from the Dash study is zero or one existing Input. Absent costs one count byte. Present adds four more bytes for flags, quantized facing and pitch. Canonicalize horizontal intents, require zero pitch and no jump or unrelated flags. Cancel opposite axes consistently, normalize diagonals, reject zero direction. Use target and stopInput zero for this proposal. Capture direction at press. The server owns legal distance, start point and collision. A freely chosen direction does not prove which hardware key was held and grants no free change of facing.

An alternative is a single byte with zero reserved for ordinary casts and a bounded world heading for movement. This saves four bytes per Dash but lowers angular resolution and requires new quantization semantics. Prefer the existing input representation unless measurement justifies the trade. A directional field belongs to the cast, never to every movement sample.

Ignoring TLS and transport, the existing cast body is 18 bytes plus four framing bytes. The proposal is 23 framed ordinarily and 27 directionally. At the existing limit of 20 requests per second the increase is 20–100 B/s per sender. These are bounds, not measured player traffic. Handshake compatibility, maximum encoded sizes and malformed optional payloads need wire tests.

A movement body costs 58 bytes at idle or 78 with owner travel, plus 12 per remote mover. For eleven remotes at 20 reports/s the framed rates are 3,880 and 4,280 B/s per receiver, excluding other packets. The current sender already chunks remotes into groups of 89. At full travel, 78 + 89 × 12 = 1,146 of 1,148 allowed. Adding four always-present bytes breaks the limit. Reducing the chunk to 88 gives 1,138. Verify repeated-owner handling and all same-tick remote pages before changing the cap.

Keep Strain, objective progress and build changes out of that movement packet. Illustrative incremental owner pool message with tick u32, revision u32, pool u8 and fixed-point total u32 costs 13 body bytes or 17 framed given the existing header. That assumes a reliable scoped connection and an unambiguous active life. Add four bytes if carrying a life revision. Exact layout awaits the chosen identity contract. At 60 updates/s that first figure alone costs 1,020 B/s. Send changes only and coalesce the final scalar per step. Preserve threshold events and spending evidence separately.

Test open-line pursuit at three yards. A stationary-start defender covering eight yards while pursuer runs at seven for a quarter second opens 9.25 yd. Matching moves in the same direction preserve three. Both outcomes can be technically correct and tactically empty. Compare saving Dash for a second angle or to interrupt Beam. Check actual recatch and retained options at cooldown return.

**Evidence**  [Transport, visibility and scheduling](evidence.md#ref-wire) · [Travel, steering and reconciliation](evidence.md#ref-motion)

<a id="note4"></a>

### C · Victim travel and Clash

**The two highest-risk gameplay changes**

Today the displacement branch launches self travel and returns before ordinary hit resolution. An Impale throw must be attached to a real impact. Resolve miss, immunity, shield and damage policy before making a movement intent. Freeze destination direction at that event. A dead target cannot inherit travel on its next life. Use no extra hit roll. No distance award or bonus damage when a wall stops progress.

My first comparison would use ground-following throws with explicit failure at unsupported ground. Stage forced requests generated on tick N for a common movement boundary at N+1, including pre-movement instants. This adds one simulation step and must be approved. Resolve competing requests in stable event order. Mark accepted forced ownership before N+1 commands so a voluntary move cannot steal the body. Define whether a pending transition interrupts an existing cast immediately on impact. I recommend immediate interruption only if the approved effect explicitly demands it.

Alternative if takeoff must occur on contact: establish the path at impact and schedule its first integration at the next available movement phase. Instants can then travel one step earlier than impacts produced after movement. Record this difference as gameplay, never compensate with a second collision pass. Held currently cancels voluntary travel. Forced travel needs its own explicit policy for root, stun, existing travel and air, including what happens if control changes before integration.

For Clash, use the first otherwise legal finish before launch. Inspect the reciprocal live cast by stable actor and target life. Verify both wind-ups qualify, both remain stationary where required, both can pay and both pass the chosen current validity checks. Compare absolute completion ticks. My recommendation is inclusive through 15 ticks at 60 Hz. Keep Open Core and instant Impale out through effective data. A failed pair leaves the first action on the ordinary path.

Create a narrow payment operation shared with normal launch. Pair settlement applies both payments and cooldowns as one decision, clears the two live casts and emits one paired outcome with filtered endpoint notices. Spend eligible captured bonuses by an explicit decision. Retain the GCD already incurred. No automatic attack, damage roll, miss refund, fake launch, interrupt lock or new admission answer. Ordinary stopCast resets the GCD, so calling it twice is wrong.

There is a second race. updateCast also retries the unit’s queue. Mark both paired actors as settled and perform their eligible retries together at a defined boundary after the rotating cast pass, in stable order, rechecking control. Preserve the existing queue phase for everyone else. Compare this with waiting one step for both. Pick a policy before implementation. Reverse unit order and include an earlier third-party interrupt, unaffordable partner, expiry that tick and independent simultaneous pair.

Pair a five-yard push on each surviving participant with the settlement ID. A blocked push cannot undo the other payment or generate an ordinary hit. If both endpoints are not visible, deliver only the local outcome and permitted effects. No spectator can infer a hidden opponent’s location from a midpoint flash.

**Evidence**  [Spell admission, impact and queues](evidence.md#ref-cast) · [Travel, steering and reconciliation](evidence.md#ref-motion)

<a id="note5"></a>

### D · Power, builds and triggers

**Keep health, primary cost and ultimate progress separate**

The class primary currently drives regeneration. Unit power uses 60,000 parts per unit and normal gain accepts whole units. Calling that operation once per small hit would lose partial Strain. Use an explicit fractional delta at effective health loss. The proposed numerator is effective loss × 100 × 60,000 × active gain factor. Divide by the victim’s current maximum with sufficiently wide checked arithmetic. Clamp to available room. A full pool banks no overflow.

Counterexample to a single carried remainder: two targets have different maxima. A remainder for the first divisor cannot be reused as though it belonged to the second. For fixed per-spec health, prefer a bounded accumulator by recipient of gain and distinct approved denominator. At a cap clear all remainders for that pool. Bound them by the active content set. If maximum health becomes arbitrarily variable, revisit the representation or explicitly approve a bounded per-hit truncation error. Do not retain dead unit IDs as an unbounded cache.

Example at 10,000 maximum health, a loss of 250 produces 150,000 parts or 2.5. At a maximum of seven, seven one-point losses should yield exactly 100 under the carried-remainder policy. Test overflow, overkill, a shielded hit, one event crossing two stages and threshold activation during a subsequent hit. Compare a single large hit with a split sequence with identical modifiers. If Last Stand activates between hits, different totals can be correct.

Build choices form a validated immutable overlay on spell rules, never global edits. Apply base grants, passive modifiers, chosen replacements, live effects and captured cast qualifiers in a documented order. An interrupt that prevents completion preserves the current bonus rules. A new entitlement cannot refresh an older cooldown unless stated. A visible aura definition alone cannot reveal an actual snapshotted periodic amount once two builds differ.

For every new reaction document trigger, source identity, target selection, once-only scope, amount basis, expiry and whether it can trigger further reactions. Use bounded typed paths. Direct cost → health loss → Strain is meaningful. Strain gain firing another copy of the same gain, linked damage returning to sender and simultaneous lethal rescues are invalid until intentionally specified.

**Evidence**  [Resource accounting and health](evidence.md#ref-power) · [Builds, conditions and talent changes](evidence.md#ref-rules)

<a id="note6"></a>

### E · Testing all nineteen experiments

**What to change and what to hold constant**

Run one comparison per approved change. Use a separate reviewed revision with the existing load path. Keep the corresponding baseline available, with identical seeds, openings and controls. Record when an altered event changes random draw order. Stop claiming identical random outcomes beyond that point. The nineteen exact roadmap comparisons and rejection rules are attached to their individual cards.

Timing control from audit 26 at eight yards. Infest at 0. Shards at 73 and 146 arrive at 86 and 159. Withhold the third shot and start a 122-tick Beam at 238. Or fire at 219, hit at 232 and start a 61-tick Beam at 299. Both finish at 360. The ordinary route can also Burst at 360. The later start’s 73-tick GCD lasts to 372. With the Infest tick, the two noncritical raw windows are 9,406–10,052 and 6,973–7,339. These are controlled arithmetic, not expected damage in a live duel.

A shorter mobile opening, a stored Shard cost and full talent mobility answer different questions. Compare the no-cost planted finish with stationary first. Then compare a paid opening of the same duration against the identical free opening. Isolate channel retention. Avoid combining a new Pin cost with a delayed Pin, or automatic grip retrieval with a redirected Lash. Ordinary instant and slow attacks remain distinct controls.

For Dash, Pin and the locked lane, reconstruct first visible warning, last legal server response, transit and command order. A target needs enough time after input reaches authority to clear the remaining distance to a valid edge, with the body radius and actual speed rule. On clear ground at 7 yd/s, 12 movement steps give 1.4 yd and a 50% slow gives 0.7. A 1 yd required exit divides the two on paper. This is a feasibility example, never a proposed size or warning. Include obstruction, observer interpolation and unexpected movement control.

For interception take the first valid contact parameter along the locked axis, clipped by static obstruction. Resolve tied bodies by a published deterministic order. Specify a tangent rule, vertical test, alive and eligible at release, and whether an ally of the intended victim can opt in. Never choose by packet or renderer order. An ambiguous winner in routine play is grounds to reject the mechanic even if the mathematics work.

Across all timing proposals, add a second attacker and late target switch when supported. Measure health lost between effective chances to respond including periodic damage and in-flight attacks. Record voluntary saving and what the defender could finish. Reject a routine where simultaneous presses consistently beat correct anticipation, or any result that depends on a button that was never legal. Blind the defender to the variant where possible. Ask what changed before showing the replay.

**Evidence**  [Playtest, roster and pace evidence](evidence.md#ref-review) · [Geometry, effects and legal recipients](evidence.md#ref-zones)

<a id="note7"></a>

### F · Point, swaps and durable results

**Three kinds of finality**

One proposed evaluation boundary is after damage, periodic effects and death resolution, before terminal match evaluation. Collect living eligible occupants once. Aggregate into neutral, sole side and contested. Apply the approved progress change, then score, victory, time limit and overtime. Respawn at a specified boundary before the next count. Test the final enemy dying exactly on regulation expiry and re-entry exactly when control changes. Elimination must remain a separate mode rule.

Version the playable body separately from the roster. A swap validates the whole requested build and roster under one state version. Live replacement requires revoking old input ownership and invalidating stale target caches. A new packet that references the prior life or prior unlocked bar fails before any spend. A delayed missile normally keeps its launch facts. Whether it may hit after a live spawn swap is a gameplay choice. Preserve the existing life for an ordinary live swap unless the rule explicitly grants a new one.

Match instance → final result proposal → durable receipt → notifications. Persist the result and all rating updates in one database transaction. A lost reply is an unknown outcome. Re-read by match key and verify the same roster, rules and outcome. If absent, a surviving authorised writer may retry the identical envelope. If the area vanished while the match was still in progress, void it by the project policy. Fence a stale writer before recording a conclusive void. A terminal result and a void cannot both commit.

The outbox and receipt serve different purposes. A receipt answers retries of the originating command. A publication record ensures a committed rank change can still reach another process after a crash. Consumers remember event identity. Use direct calls when colocated. Introduce the durable publication row only when an independently recoverable consumer exists.

Do not scale by starting every service at once. Prove a single-process checkout, handoff and result under kill tests. Prove two areas sharing one service boundary. Load one packed objective with headless peers. Measure allocations, queue ages, bytes, tick median, tail and worst. Run the same fixtures through separate auth and gate processes before any external test.

**Evidence**  [Teams, objective rows and area lifecycle](evidence.md#ref-match) · [Durable writes, recovery and migration](evidence.md#ref-store)

<a id="note8"></a>

### G · Review after the first draft

**Changes driven by counterexamples**

01 · An interface-only Dash fails because server target admission and the queued cast would lose its direction. Carry the intent all the way through. 02 · A generic move-on-hit that reuses Lunge skips damage. Separate self launch from victim impact. 03 · Blindly sending more movement state overruns the largest legal snapshot. Keep the precise per-feature budget.

04 · Two ordinary stops refund the Clash GCD. Two ordinary launches emit attacks and consume rolls. Use narrow settlement and test the queue phase. 05 · A single fractional bucket tied to a changing maximum corrupts Strain. Carry denominator-specific residuals or approve precision limits. 06 · A tooltip computed from a class becomes false when two builds differ. Supply the actual authorized instance amount or omit it.

07 · Correct attack prediction cannot be guaranteed from the displayed gap. In the archived double-Lunge study the button used about 2.204 yd at key-down while authority judged 15.21667 yd at evaluation. Report staleness when there is evidence and keep real submission. Do not snap all opponents or validate combat against a second visual body.

08 · A healer with only negative damage would trigger damage reactions and break lethal accounting. Separate healing outcomes. 09 · Using a team member’s current slot for a delayed effect can hit a replacement. Preserve life scope. 10 · Retrying a failed rating notification as a new match result can double pay. Split durable receipt from publication.

11 · The proposed fixed recovery pair can still accelerate repeated lights. Include loops, misses and switches. 12 · One perfect solo script may prove an opening cannot be answered. It cannot show a human recognised the threat or enjoyed the response. Preserve the human decision point.

Residual decisions include movement binding and stationary policy, forced travel precedence, Clash edge and spend details, shield-break semantics, roster and swap economy, public visibility, score and overtime, data retention and operating policies. The cards identify where each decision becomes necessary. No future branch should inherit an example as a default.

**Evidence**  [Playtest, roster and pace evidence](evidence.md#ref-review)

<a id="note9"></a>

### H · Review and acceptance

**Evidence required of a future implementation**

Before code, refresh STATUS and Continue here on the actual base, review the owning docs and produce a branch plan with exact files, fields, names, options, values and decisions. Recheck the relevant local client functions and emulator disagreements. Research marked incomplete still needs the required repository audit. For example, this package does not create audit 15.

Test pure calculations against real rows, then controlled delivery orders, then two live views in both current sets directly and with 100 ms each way and 2% simulated loss. Check the subsequent frame and the immediate pre-step state. Retain tests for visibility, focus, cancellation, stale acknowledgments, held movement and last-tick interruption. Include independent channel schedules where relevant.

Preserve the applicable 42,000 movement records, 608 casting cases and 254 comparisons for unaffected behaviour. Check differences explicitly on the implementation base. For a wire migration compare only the agreed handshake bytes under the approved procedure. New data or presentation differences need their own expected-change review. Never replace a baseline to get a pass.

Run tools/check.sh without missing prerequisites on the actual branch. Measure live packet sizes, owner corrections and displayed frames individually and net, CPU and render tails, queue delay and the weakest supported load. Have a separate reviewer read the diff, run checks and inspect normal-speed clips. Commit, merge and push only under the user’s instructions.

This document is design research and a first-party adversarial review. Examples were checked arithmetically and coverage checked against the source documents. It supplies neither runtime verification of future features nor the independent branch review required by the roadmap.

**Evidence**  [Playtest, roster and pace evidence](evidence.md#ref-review)

<a id="note10"></a>

### I · Local source notes

**Patterns checked against the installed 3.3.5a client and emulator trees**

Client paths below are relative to the local WoW Source directory. These local readings are technical comparisons. They cannot establish original server timing. No implementation or assets were copied.

Movement. Object/Movement.cpp at RestoreMoveState and SaveMoveState around 639 and 653 retains more than position. ApplyMovement around 5186 connects movement plotting and collision. Object/MovementShared.cpp at Jump around 1739 supplies restrictions. Object/ObjectClient/Unit_C.cpp at OnKnockBack around 12327 receives motion parameters. This supports a distinct forced-motion origin and restorable state, without importing client-authoritative motion.

Presentation. Object/ObjectClient/Unit_C.cpp at PlayFallLandAnimation around 2261 and ChooseMovementAnim around 7851 separates motion choice from travel. Magic/MagicClient/Spell_C.cpp at PendingSpellCast::OnSpellGo around 1745 handles server time and results. Distinguish readiness, contact and hit. UIUtil/InputControl.cpp at OnFocusChange around 1356 informs held-key reset.

UI. Object/ObjectClient/Unit_C.cpp at OnAuraUpdate around 13573 and Packet_SMSG_POWER_UPDATE distinguish aura refresh and typed power changes. Object/ObjectClient/Player_C.cpp around 3516 and 11523 covers talent and group state. Ui/CGWorldStateInfo.cpp at GetWorldState around 57 reads current state by ID. UIUtil/Tooltip.cpp around 3156 and 7776 is a layout and content reference. These inform a projection of authoritative choices, party and objective state, with our own widget data.

Emulator comparison under the local emulator trees. In trinity at 41e42a9 inspect src/server/game/Spells/SpellEffects.cpp around 1216, 4242 and 4301. In azeroth at ad589e5 inspect the corresponding file around 1505, 5149 and 5221. In cmangos at 3d7766e inspect src/game/Spells/SpellEffects.cpp around 4876, 11264 and 11300. The subjects are heal, charge and knockback. Trinity distinguishes charge path selection and explicit root checks, Azeroth has additional explicit immunity and interruption handling, and CMaNGOS delegates motion with its own speed conversion. Shared spell names do not prove interchangeable paths or control ordering.

For the point compare Battlegrounds/Zones/BattlegroundAB.cpp in the first two trees and BattleGround/BattleGroundAB.cpp in CMaNGOS. Ownership and timer transitions are useful references. Banner interactions do not define a proximity capture rule for this game. The duration, overtime and respawn policies remain decisions.

Existing study results are inputs to this design, not new runs. The related studies are indexed below. The Dash packet proposal and F binding came from Coder A’s planning brief. This review narrows the validation and names the unresolved choices.

**Evidence**  [Replaceable content](evidence.md#ref-content) · [Teams, objective rows and area lifecycle](evidence.md#ref-match)

**Related studies**  [Duel feedback](../design/duel-feedback.md) · [Playtest and gameplay studies](../README.md)

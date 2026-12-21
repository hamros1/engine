# Shared movement prototype for WoW-style combat

> [Research guide](../guide.md) · Historical study. See [current rules](../../STATUS.md) before using any example. Proposals need a separate decision.

Design proposal for review · 20 December 2026 · Checked against main `62c131e`

**Planning only.** Hampus decides the design, scope, keys and numbers. This brief authorizes no implementation, roadmap change, commit, merge or push. Recheck the approved base after the tooltip work. Keep the existing order of work unless Hampus changes it. Read AGENTS, STATUS and ROADMAP first.

## What the player should feel

Cross a courtyard in a low run, jump toward a pillar, plant a foot on its side and spring around the corner. Land, stop exactly where the key came up and start Beam. An opponent can read the turn, cut across the landing and threaten Lash. A well-timed Dash can change who has the advantage.

The test is whether you can **choose your landing and still fight over half a yard**. A short reversal at melee range must feel as precise as it does today. A long jump should give an opponent time to read your destination. Both players keep their selected target throughout.

Plan for the same mechanics across all four intended classes. Demonstrate them with the two current living weapon specs. Keep Rogue and Mage as unchanged controls through data. No class, spec, spell ID, map or content-set checks in game or engine code.

## Controls and feel

| Input | Response |
|---|---|
| W / S, both mouse buttons | Forward / back as today. Both buttons together run forward. Start on the first simulation step. Push off low and lengthen the stride. Release stops travel immediately. Let the body settle over the planted foot. |
| Q / E, or A / D while holding right mouse | Strafe with short crossing steps. Keep the chest available for casting and attacks. Reverse immediately, with a foot plant and hip turn. Diagonals have no speed advantage. |
| A / D alone, left drag, right drag | Preserve keyboard turning, camera orbit and character turning respectively. Steering the camera alone never steers a jump. Tab and click selection stay unchanged. |
| Space on the ground | Jump on press. Keep the current takeoff and gravity. Use a strong leading knee, trailing foot and a compact landing. No charge delay, automatic repeat, forced roll or landing lock. |
| Movement keys in a jump | Bend the arc slightly toward the intended direction. Letting go preserves flight. Turning to face a target never reverses existing travel. |
| Fresh Space near wall contact | Plant one foot, spring outward and land on a new line. Holding the original jump never triggers it. No latch or camera rotation. |
| F with a direction | Dash on key-down along the current movement direction. The body drops low, drives off one foot, then plants at the end. Right mouse can still turn the character. The path stays fixed. |

Proposed controls and movement values below are ours unless identified as existing. F is proposed because Shift already modifies controls such as friendly nameplates. Preserve all existing bindings, including arrow keys. No sprint modifier, double-tap detection or new startup option. On focus loss clear held keys and unsent presses. Never invent a press on focus return.

### Proposed rules to evaluate separately

**Ground and jump.** Keep the baseline 7 yd/s run, 4.5 yd/s backpedal, 7.9555 yd/s vertical takeoff and 19.2911 yd/s² gravity. A full forward jump on level ground already covers about 5.77 yards in 0.825 seconds before tick and collision rounding. First change the pose and responsiveness. Revisit height only if this feels too small in play.

**Air steering, ours.** As a first proposal, limit heading change to 90°/s and at most 30° either side of the original launch heading. At 60 Hz that is 1.5° per step. Turn toward horizontal movement intent along the shortest arc. With no intent or an exact opposite input, keep the heading. Keep horizontal speed, never buy speed by steering or restoring velocity lost to collision. Keep the existing first-direction choice for a standing jump, then lock that reference. A new wall kick establishes its own reference. Ordinary falls, swimming and forced displacement get no extra steering. Preserve existing airborne slow behaviour. Check a slow applied before and after takeoff.

**Wall jump, ours.** Only a voluntary jump can earn one kick before returning to stable ground. A fresh airborne Space press can precede contact by up to 6 ticks (100 ms), or occur on contact. Consume it only on a real blocking wall contact while approaching the surface. Discard it on expiry, landing, water, control loss or death. Never convert a missed kick into a new ground jump. A second Space while touching a wall must work even when the previous tick already removed inward velocity. Require continued input into a confirmed wall in that case. No grace after separation. Test this timing before widening it.

Use the collision normal, not a camera ray. First proposal for eligible near-vertical faces is absolute normal Z at most 0.2. Exclude floors, walkable steps, ceilings, grazing motion and ambiguous inside corners. Choose the most directly opposing valid contact deterministically. Reject a kick with no clear exit. Launch away along the horizontal normal. Directional input along the wall biases that exit up to 45° toward the chosen side. Use normal jump lift and forward run speed under current slows, replacing velocity rather than adding to it. Do not advance the body twice on the contact tick. A kick cannot chain on the opposite wall, cancel knockback or turn a fall into a rescue.

**Dash.** Start from the living weapon audit’s 8 yards in 0.25 s, 15 s cooldown, no global cooldown. That gives 15 movement steps at 60 Hz, 8/15 yard each on clear level ground. The distance and duration are ours. The cooldown reference is Blink. This is continuous, colliding travel.

Proposed additional rules, all ours

- Ground start only. Require nonzero horizontal input, including a strafe or backpedal. No target, no fallback to facing, no power cost. A stationary F press does nothing. One key-down requests one start. No queue, auto-repeat or banked Dash.
- Lock direction from the numbered input that requests it. No extra walking or air steering during travel. A new accepted Dash is movement even if the key has already been released. Ignore jump attempts while dashing. When eligible Dash and jump arrive together, Dash wins. A rejected Dash leaves an otherwise legal jump alone.
- Allow ordinary walkable slopes and steps. Stop at the first blocking wall without wrapping around it. On losing the floor, end Dash and start a normal fall, with horizontal carry capped at ordinary movement speed. Water ends Dash and resumes normal water rules. No bypass of cover or creature collision rules.
- Slow scales travel speed using the slow factor alone. Duration stays fixed. Burst’s 50% slow gives 4 yards on clear ground. Re-evaluate the slow each step. No immunity, cleanse, free dodge, threat drop or targeting break.
- An accepted start spends cooldown even if immediately obstructed or interrupted. A refused start costs nothing. Show readiness and remaining cooldown near the existing action bar without consuming a spell slot. Reuse existing HUD styles and cooldown state. Propose the exact presentation for approval.

## Combat contract

| Situation | Proposed result |
|---|---|
| Stationary Beam or ordinary Impale in progress | Starting a jump or Dash cancels the movement-sensitive cast. Refused movement has no extra cancellation. Ordinary directional input still has its existing effect. Landing permits a fresh legal cast with no animation delay. |
| Shard, instant Impale, melee instants and auto-attacks | Existing move-compatible actions remain legal subject to their ordinary costs, target, facing, reach, sight, timing and queue rules. Dash neither resets attacks nor grants an extra attack. Projectiles already launched keep their recipient. |
| Root or stun | Prevent voluntary starts. Stop active Dash before its next displacement. Preserve ordinary falling and existing control rules. No stored escape on release. Harden’s existing stun exception stays intact. |
| Silence, interrupt or school lockout | A physical movement action remains available unless another rule blocks it. Movement never removes the lockout. |
| Target runs behind a pillar | Selection persists. Existing sight and range checks decide the cast. The camera, tendril or weapon tip never decides a hit. |
| Death or round end | End active travel and pending presses. Death in flight preserves the existing fall. No late replay revives a movement action. |

No changes to damage, global cooldowns, cast times, hit timing, target selection or spell queue policy. A moving cast still follows its own rules. A standing character who has already landed can cast while the knees are still settling.

## Architecture required before implementation

Start from the existing 60 Hz simulation. Keep the same path for offline play, the server, replay and owner prediction. Extend what already works. **One simulation moves the body.** Input asks for a move, simulation decides it, presentation shows it. No alternate Studio controller, implicit speed from animation, per-spell movement loop, new physics engine or framework for hypothetical abilities.

### 1. Separate responsibilities

| Owner | Contract |
|---|---|
| Shared data and loaders | Keep WoW constants in baseline. Propose the smallest shared data additions for our movement permissions, tuning and action assignment. Use the existing spell/effect and cooldown definitions for Dash where applicable. A generic movement action must be usable by any eligible unit. Reject inconsistent definitions on load. |
| `game` | Own all movement legality, movement state, deterministic collision, duration, termination, cooldowns and consequences. Keep ground, air and water as physical conditions. A timed action can control travel without creating a separate copy of the body. One collision path handles walking, flight and timed movement with explicit responses to contact. |
| `server` | Accept numbered intent. Validate unit ownership, time, permissions, direction, control and cooldown in the authoritative simulation. Send accepted state, corrections and outcomes. Never accept a client destination, contact, wall normal, velocity or elapsed travel as truth. |
| `protocol` | Carry typed inputs, agreed state and outcomes. Keep independent of game types. Use the existing decoder, translations, protocol hash and bounds. State exactly what changes on the wire and the cost at 6v6. |
| `client` | Sample controls, predict the owner with the shared movement step, replay unacknowledged input, interpolate other bodies, drive camera, sound, poses and HUD. No second rule for whether a wall or Dash is legal. |

Keep locomotion available to any unit. Dash is an action with an eligibility check, a cooldown and a movement effect. A movement key must not bypass those checks. Verify that a generic cast packet cannot start movement without a valid matching direction and eligibility. Map its input to the data-defined action. Keep one authoritative start and one cooldown. Show how a future Lunge or knockback could supply direction, speed and a stop rule to the same travel and collision code. Do not implement either here. A later involuntary movement must be able to supersede voluntary travel without adding velocities by accident.

### 2. State and ordering

- Extend the existing shared movement state only with facts necessary to continue from any tick. Examples include takeoff direction, remaining kick eligibility, pending contact press and its expiry, and an active movement’s identity, heading and remaining duration. Keep ability readiness with its existing authoritative owner. Replay needs an exact view of everything it reads, including cooldown eligibility and slows. Advance durations by replayed simulation steps, including across pauses. Use the same input precision on both sides for critical direction and contact decisions. Do not rely on animation phase, hidden client history, wall-clock timers or a previous frame’s collision cache.
- Today `step.d` applies commands, moves units, then updates casts, projectiles, auras and swings. Instant actions can resolve during command processing. Preserve these distinctions. For a unit, establish accepted movement intent before checking a same-step spell. A movement-sensitive cast cannot start on an accepted jump or Dash step even when starting from rest. An existing cast that breaks on movement must stop before it can finish. No extra cancellation of unrelated queued requests.
- Same-step move-compatible instant attacks use the ordinary command-time position. Cast finishes and swings use their existing phases. A control already applied before movement blocks travel. A control applied later affects the next movement step. Never move a unit twice or rewind a resolved hit. Test both actor orders. If current command handling cannot meet this cleanly, report the exact conflict before proposing a change.
- Keep the existing capsule and cooked map shared by both ends. Use bounded substeps or a sweep with a demonstrated bound for the fastest motion. Do not snap to a computed destination. Test thin walls, seams, ledges, stairs, slopes, low ceilings, inside corners and simultaneous floor/wall contact. Stable floor wins over a kick. A wall stop cannot create a climb.

### 3. Loss, prediction and observation

- **One request path.** Prefer carrying the Dash press on the numbered movement input with its direction. Do not also send an independent cast request for the same press. Reuse shared validation and the gameplay effect. Explain how a short press released before the next step retains its direction, including when several inputs fall in one tick. Describe how that action reports acceptance or refusal to the owner, correlated to the original input, connection and match. Existing reliable cast commands and movement packets can arrive in either order. The server’s actual step decides, without waiting or backdating.
- **Edges differ from held keys.** `server.intent` sometimes repeats the last direction and currently carries a late jump to a later step. Never synthesize a fresh Dash or wall kick by holding, repeating, skipping or guessing an input. Proposed policy for this prototype is to recover presses from existing redundant input copies before the step is consumed. After it has been consumed or skipped, expire an unseen Dash or kick. Correct the owner from authoritative state. Never apply the old press to the next direction, wall, landing or life. Explain how the existing late ground-jump behaviour stays unchanged for baseline fighters and how an airborne press cannot become a ground jump under loss.
- **Owner.** Predict locally on the first input step. Restore full authoritative state at the acknowledged number, then replay newer inputs. Acknowledgement can include guessed numbers. It does not by itself prove acceptance. Account for an expired press even if no explicit refusal can arrive. Never reroll combat, duplicate a cooldown or play a second launch cue during replay. Correct simulation immediately. Smooth only the picture and never through solid geometry.
- **Other players.** Use server timing and existing interpolation. A remote player must see the start, sharp change of direction and stop even if contact falls between snapshots. Specify how to recover missed transitions, including an action shorter than a snapshot gap. Re-entry and reconnect need the current phase without repeating a start or revealing a hidden actor. Do not blend through a pillar. Keep the owner’s private input and cooldown state private.
- **Presentation.** Drive stride from actual displacement. Lean into starts, plant on reversals and absorb landings while keeping attack markers, upper-body strikes and casting intact. Action confirmation must not restart a pose, trail or sound. Stun and death win. Keep the horizon stable, preserve camera collision and avoid forced camera turns, new shake or zoom. Audit real clips in both sets before promising a ninja pose. Report missing clips and propose a replaceable fallback for approval. No new art or animation assets without permission.

## Deliver in reviewable parts

1. **Baseline and foundation.** Map the current flow and capture reference fights. Propose only the separation needed for the next slice. Demonstrate unchanged behaviour where no feature is enabled. No empty architecture layer.
2. **Footwork and air steering.** Ground response, turning, ordinary jump, landing and limited correction. Compare against identical inputs without changing speed or damage. Stop for play feedback.
3. **Dash through the server.** One complete action from key to collision, combat, owner correction, observer, sound and HUD. Demonstrate with both specs. Stop for review.
4. **Wall jump.** Add only after the previous parts are readable. Compare the same pillar chase with and without the new route. Cut it if it makes jumping compulsory, lets a ranged player avoid contact indefinitely or consistently hides the landing.

These are proposed review boundaries. No new mode, map, switch, test-only live rules or parallel content path. Water running, parkour chains, stamina, double jumps, slides, invulnerability, telegraphs, Lunge and knockback are outside this brief.

### Evidence to bring to review

- Run `tools/check.sh` before and after each approved slice. Keep existing tests and the 254-file reference comparison. Classify every intentional presentation or movement difference separately. No replacement baseline, relaxed tolerance or changed checks. Preserve unrelated gameplay traces exactly.
- Hand-work clear-ground distances, direction caps, cooldown boundaries and wall contact cases. Test real rows in both sets. Verify identical authoritative and predicted results from identical starting state and input. Restore in the middle of a Dash and before and after a wall kick. Compare subsequent ticks with uninterrupted simulation.
- Test direct and `--loss` with two real windows. Include a lost first press, duplicates, guessed and skipped steps, delayed approval and refusal, focus loss, cast and movement in the same step, root or death mid-Dash, a late wall press, reconnect, visibility changes and round end. Show that neither view repeats a launch, landing or hit.
- Record normal-speed owner and opponent clips of a figure eight around a pillar, a stop into Beam, a jump into a wall kick, a Dash into cover, a Dash stopped by control, Shard while moving, and both versions of Impale. Repeat with the melee and caster swapping pursuit. Keep Tab selection visible.
- Measure correction distance and frequency, missed presses, movement bytes per player and median and 95th percentile server step and client frame times before and after on the same hardware. Use the existing harness and report its actual supported population. Include twelve moving units if supported. Do not claim a live 6v6 playtest from a smaller run.

## Source trail and requested response

I checked the following in the local WoW client sources. `CMovementShared::Jump` checks movement restrictions and enters falling. `CalcCurrentSpeed` treats falling specially. `CMovement_C::SaveMoveState` and `RestoreMoveState` preserve motion facts. `ApplyMovement` handles ordinary and spline movement through a common outer update. These are client references. Our fixed-step server, prediction and new movement rules are our own. Do not infer Blizzard’s server architecture from the client.

- MovementShared.cpp and Movement.cpp
- [Project design](../../../docs/DESIGN.md), [movement numbers](../../../docs/audit/living-weapon-numbers.md), [prediction audit](../../../docs/audit/audit-14-prediction.md), [server contract](../../../SERVER.md#L129)
- [Controls](../../../client/source/engine/client/input/controls.d), [input queue](../../../server/source/engine/server/intent.d), [step order](../../../game/source/engine/game/step.d#L38), [motion](../../../game/source/engine/game/movement.d), [combat movement test](../../../game/source/engine/game/space.d#L76), [owner prediction](../../../client/source/engine/client/predict/moving.d), [messages](../../../protocol/source/engine/protocol/messages.d)

**Reply with the first plan only, at most 20 lines, then wait.** Follow ROADMAP §1. Identify the WoW functions and relevant emulator evidence you checked, current code conflicts, files and documents to change, every new name, table, setting, number and exception for the first slice, and the proof you will provide. Summarize the owner and observer data flow and how later slices fit. Surface open decisions, including prototype scope and order. Do not treat any proposed rule or value in this brief as approval.

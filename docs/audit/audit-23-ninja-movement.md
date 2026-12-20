# Audit 23 · Ninja movement and combat warnings

20 December 2026 · **Research only. Nothing proposed here is approved.**
This preserves the earlier movement studies, disagreements and possible tests. It sets no
implementation order, controls, numbers, classes, maps or exceptions. [DESIGN](../DESIGN.md#decided)
owns agreed directions. [Living weapon §2](living-weapon-numbers.md#2-both-specs) records
the existing Dash and Lunge references. This document does not change them.

Related notes cover [powers](audit-22-anime-powers.md), [WildStar](audit-19-wildstar.md),
[the movement investigation](movement-investigation.md) and [prediction](audit-14-prediction.md).

## The design question

Can running around an empty map feel like a ninja anime, while two players can still fight
over half a yard? Keep a person selected with Tab. Let direction, contact and timing choose
a route. A camera orbit alone should never redirect the body.

[Shinobi Striker](https://www.viz.com/blog/posts/naruto-to-boruto-shinobi-striker-hands-on)
connects jumping and wall running. [Warframe](https://www.warframe.com/en/game/quickstart)
links sliding, jumping, wall contact and aiming. [Naruto's training](https://naruto-official.com/en/news/01_1282)
and [Rock Lee's change of pace](https://naruto-official.com/en/news/01_1652) suggest ways
to show control and acceleration. Those examples do not establish balance for this game.

The first discussion imagined crossing water, climbing a building, springing to a branch,
diving and sliding past an enemy without touching the action bar. The later critique was
that a player throwing instant attacks can exploit constant airtime while a stationary
caster pays for every jump. More escape routes could also erase melee's opportunity to
close. The smaller proposal below keeps that tension visible.

## Smaller shared prototype considered

All four intended classes could use the same physical rules. Style could vary through poses.
The living weapon might move low and animalistically, the machine with precise mechanical
starts, the psychic lightly and the curse user with controlled acrobatics. The current two
living weapon specs could be compared without building other classes.

| Input or situation | Proposed feel | Limit |
|---|---|---|
| W / S or both mouse buttons | Low push-off, longer forward stride, sharp plant when stopping. Both buttons run forward. | Preserve immediate starts and stops. A settling pose adds no displacement or cast delay. |
| Q / E or A / D with right mouse | Short side steps. Hips turn on reversal, chest stays free to strike. | No diagonal speed bonus. |
| A / D alone, left drag, right drag | Preserve turning, camera orbit and character turning respectively. | Keep current facing checks, horizon and camera collision. |
| Grounded Space | Leading knee up, trailing foot, compact landing. | Jump on press. No forced roll, charge delay or repeat from holding. |
| Direction during voluntary jump | Bend the arc enough to choose a landing. | No purchased speed, mid-air reversal or automatic turn toward the selected enemy. |
| Fresh Space at a wall | Plant one foot and spring off. A scrape shows contact. | Optional experiment. No cling, extra jump from holding or repeated climbing. |
| F with a direction | Low, committed Dash. Let the player turn while the path stays fixed. | Proposed key only. Shift already modifies friendly nameplates. Stationary F would do nothing. |

**Numbers and rules discussed, all unapproved as a prototype.** Existing
[baseline movement](../../data/baseline/movement.txt) uses 7 yd/s forward, 4.5 backward,
7.9555 yd/s takeoff and 19.2911 yd/s² gravity. That gives about 0.825 s and 5.77 yd forward
on a level jump before collision and rounding. The first comparison would keep these values.

- **Air steering, ours.** One sketch allows 90°/s, or 1.5° per 60 Hz step, capped at 30°
  either side of the launch direction. No intent or an exact opposite leaves the heading alone.
  A standing jump can choose its first heading. Do not recover speed lost on contact. Compare a
  slow applied before and after takeoff. Ordinary falls, swimming and forced travel get no extra steering.
- **Wall jump, ours.** One possible kick per voluntary jump. A fresh press on contact or up to
  six ticks beforehand could count. Require a real obstructing surface, approach or continued
  input into confirmed contact. The suggested near-vertical test was absolute normal Z at most
  0.2. Reject grazing contact, ceilings, steps, ambiguous corners and blocked exits. Stable
  floor wins. Discard a pending kick on expiry, landing, water, control loss or death.
  No rescue from a fall or knockback. Replace velocity with ordinary jump lift and forward
  speed under slows, initially outward with up to 45° side bias. No second displacement that tick.
  An earlier alternative would spend the same use as Dash. These choices conflict and remain open.
- **Dash.** The earlier reference used Blink 1953 for a 15 s cooldown. Travel of 8 yd in
  0.25 s is ours, or 15 steps at 8/15 yd on clear level ground. The prototype considered
  ground starts only, no target, no power or global cooldown, no automatic repeat and no
  queue. Capture direction on press. No walking on top of travel. Stop at a blocking wall,
  follow ordinary walkable steps, end at water and fall from a ledge with ordinary speed limits.
  Recheck slows each step. A 50% slow for the full travel would give 4 yd. A successful start
  pays even if blocked. A refusal costs nothing. A separate readiness cue could sit near the bar.

**Existing Lunge comparison.** The living weapon reference takes the 8–25 yd target range,
42 yd/s travel speed and 15 s cooldown from Feral Charge 16979. Melee reels the attacker
toward the victim without a root or interrupt. The caster retreats 15 yd away from the target.
Disengage 781 was a comparison for a backward leap. A taut strand could show which end moves.
If the caster retreats with a wall behind them, the pursuer may be able to stay in reach.

### Combat boundaries still to decide

In the sketch, an accepted Dash beats a simultaneous jump. A refused Dash leaves a legal
jump alone. Voluntary starts would break movement-sensitive casts such as ordinary Impale
and Beam. Shard, instant Impale, swings and other move-compatible actions keep their normal
checks. A movement action grants no immunity, cleanse, extra attack, guaranteed dodge or
target break. A root or stun prevents starts and stops voluntary travel. A school lock alone
would not forbid a physical move. Preserve death falls and round end. Leave unrelated queued
casts alone. [Actual ordering today](movement-investigation.md) differs in important cases.

The client and server already share the physical step. The earlier brief asked how one
validated action could supply travel to it. Dash could supply a direction, Lunge a target
and stop distance, and a knockback an impulse. One collision calculation and one displacement
per tick would avoid velocities adding accidentally. The server would decide permission,
costs and outcomes. No duplicate cast and movement request. No animation-driven travel.

A future review would need a single identity for each press, the exact state needed to replay
through cooldown and control expiry, and a way to show turns and stops between snapshots.
The existing Studio stream sends one sample per tick. The earlier assumption that it already
sends redundant inputs was wrong. Holding or guessing direction must never synthesize an action.
A guessed input number alone cannot confirm a press. Reconnecting and entering sight need the
current phase without replaying a cue or exposing private state. How to do this is open.

The foundation audit at `eae1f41` shows why a smooth picture can still be wrong. On the
small arena, two constructed, legal observer samples at ticks 1 and 7 put the interpolated
midpoint 0.08585 yd inside a corner. The server never walked that route. A future test
should check the path the observer sees as well as the owner's endpoint. A running pose
should also follow ground actually covered so feet stop when a wall stops the body.

## Bigger alternatives if the engine changes

These six thought experiments assume collision, camera, networking and even the arena can
change. They are separate alternatives. They establish no new class powers.

| Concept | Two decisions from the same start | What the other team can do |
|---|---|---|
| Living weapon swings on a tendril | Release low around a pillar to threaten Lash, or stay on the upswing for a roof. A third exit plants the feet on the wall. | Read the taut strand and release sound, guard the landing or break the anchor. Two strands could form a slingshot. An ally could choose to ride and release independently. |
| Psychic changes local gravity | Run to the underside of a bridge or fall sideways across a gap and reverse the pull to brake. A willing ally could join the trail. | Read drifting debris and shadows. Guard the destination or take the point while the runner is above it. Crossing two gravity fields would need deliberate player choice. |
| Living weapon grows terrain | Plant a blade into masonry. Release early to grow cover, or keep growing ribs into a public staircase. A ridge could bridge a pool. | Both teams can climb it. Cut a visible nerve to collapse it progressively. A poorly placed rib can also block friendly sight. |
| Curse user's shadow repeats a route | Return near the origin or let the replay round a corner before swapping. Only position changes. A willing ally might inherit the return. | Guard a bend or destroy the origin. Distinct tracks identify the real player. Damage, debuffs and spent actions persist. Recheck the destination in the current world. |
| Seals connect two surfaces | Fall into a floor seal and leave sideways through a wall, or leave the opening for allies. A parallel arena was a more extreme variant. | An enemy can follow or guard the exit. A blocked exit must leave the traveller safe on the near side. No objective credit while absent in a parallel space. |
| Machine body pursues a launch | Follow the victim into the air or stay below to contest the landing. The victim could brace and rebound past the pursuer. | Read the feet and stop the chase, or intercept with an ally. No chain of guaranteed airborne hits. |

**An imagined 6v6 exchange.** A control point sits under a broken bridge. A shadow crosses
the pool while the real player takes the wall. A living weapon swings under the deck to reach
a caster. Someone cuts the supporting ribs. A psychic offers the falling caster a path to the
tower. That saves the caster but leaves the point open. Who gives up height to contest it?
The example tests readability, not a proposal for a new map.

**Technical questions.** A real swing needs stable anchors and velocity on release. Local
gravity would affect the capsule, support tests, steering, cast origin, facing, camera and sight.
Adhesion and gravity can fail differently. Moving cover needs the same shape for physics,
visibility and drawing, the support's history for replay, and a safe collapse for riders.
A teleport needs a discontinuity so observers never interpolate through a wall. A reversal
or swap must never rewind other fighters. A separate experiment considered attacks whose
path locks after wind-up. Changing tracking, interception or victim count changes combat.

**Precedents.** [Insomniac on assisted swing anchors](https://blog.playstation.com/2018/09/06/insomniac-interview-the-tech-behind-marvels-spider-man/),
[Gravity Rush 2](https://blog.playstation.com/2015/10/27/gravity-rush-2-coming-to-north-america-on-ps4/),
[Valorant on a barrier revealing a sightline](https://playvalorant.com/en-us/news/game-updates/valorant-patch-notes-0-49/),
[The Finals on jump pads and ziplines](https://www.reachthefinals.com/patchnotes/560),
[Zed's shadow swap](https://www.leagueoflegends.com/en-us/champions/zed/),
[Tracer's Recall](https://overwatch.blizzard.com/en-us/heroes/tracer/),
[Shinobi Striker's dimensions](https://naruto-official.com/en/news/01_1573) and
[Splitgate 2's portal flanks](https://blog.playstation.com/2025/02/12/splitgate-2-alpha-out-on-ps5-feb-27-features-8v8v8-multi-team-portal-warfare/).
See also Epic's examples of [gravity direction](https://dev.epicgames.com/documentation/unreal-engine/API/Runtime/Engine/GameFramework/UCharacterMovementComponent/SetGravityDirection?application_version=5.5),
[saved moves](https://dev.epicgames.com/documentation/en-us/unreal-engine/character-movement-component?application_version=4.27)
and [pose warping](https://dev.epicgames.com/documentation/en-us/unreal-engine/pose-warping-in-unreal-engine?lang=en-US).

## Other ideas retained for comparison

- **Footing.** Water Walking 546 and Sprint 11305 suggested running over a pool until stopped
  or rooted, with ripples warning the far bank. Compare with swimming. The free court is dry.
  Branches, poles, narrow beams, balance assistance and automatic low vaults only earn their
  place when they open routes without fighting the player's intended stop.
- **Jump alternatives.** A visible crouch could charge a vault, with an early release for a
  short hop. Double jump, wall runs, clinging, fast descent, slides, landing rolls and chained
  momentum all risk making constant jumping mandatory or safe perches unreachable. A dodge
  roll duplicates Dash. A charged jump can delay a basic input. These were left out of the
  smaller proposal. Earlier controls paired Shift and a direction for a burst, Ctrl for a
  slide, dive or roll, another Space for a double jump and held Space for charging or wall running.
- **Substitution.** Leave a visible skin on Dash and choose whether to return before it collapses.
  Or a silhouette could run along the last heading and leave a consumable destination. Keep
  selection on the real body. No automatic miss, cleanse, extra health bar or objective presence.
  Demonic Circle 48018/48020 and Mirror Image 55342 were comparisons.
- **Transformation.** Fold into a fast-moving shape on a visible path and unfold early to turn.
  The core and target ring remain visible. Stay vulnerable and unable to attack during travel.
  Cat Form 768 suggests a change in appearance. The traversal rules would be ours.
- **Team movement.** A psychic could offer a voluntary two-way swap, with both ends visible.
  Refusing by doing nothing protects the ally's control. Compare the living weapon's existing
  ally Lunge talent idea, where the caster alone moves. Intervene 3411 is a reference.
- **Price of speed.** A machine sprint could carry Heat into the next fight. A shared chakra
  reserve, rapid refill while exposed or earning another burst by landing cleanly were alternatives.
  The smaller sketch kept current attack resources and movement cooldowns. An extra meter or
  universal grapple might duplicate existing mechanics or erase Lunge's identity.

Further references include [marked travel](https://naruto-official.com/en/news/01_1709),
[transformation and clones](https://naruto-official.com/en/news/01_2185),
[Ninja Kamui](https://www.adultswim.com/videos/ninja-kamui/dub-episode-7),
[team combat](https://jujutsukaisen.jp/episodes/20.php) and
[Bandai Namco on charging chakra under threat](https://en.bandainamcoent.eu/naruto/news/5-tips-you-should-know-playing-naruto-x-boruto-ultimate-ninja-storm-connections).

## WildStar follow-up and untested fight examples

[Audit 19](audit-19-wildstar.md) covers the original investigation. In build 16042, joining
SpellLevel families to their tier-one Spell4 variants and distinct resolved Spell4Telegraph
and TelegraphDamage rows gives **190 of 192** with shapes. Of those 190, 107 have multiple
shapes and 154 list zero cast time. Audit 19's 156 includes the two without a shape.
Of 36 linked spells with positive cast time, 32 have only zero start/end pairs. Of 154 with
zero cast time, 51 have a nonzero start or end somewhere. Neither field alone measures warning.

Local client functions at 14055e180 associate shape rows, 1405458e0 checks a phase mask on
one visual path, 14054b1b0 checks timing and calls the display filter 14054abc0 and shape
builder 14054d170. The filter uses source and effect categories. A link does not guarantee
a visible warning. Fissure 41843 narrows over three consecutive 250 ms windows. Collider
70953 has two concurrent 500 ms windows at opposite 45° rotations. This does not establish
server hit counts. [Carbine's interview](https://www.mmorpg.com/wildstar/interviews/carbine-speaks-on-combat-and-targeting-2000094691)
distinguishes the origins of area warnings and player aiming.

A warning should describe the available answer. Ordinary Beam and Impale can connect after
a sidestep if [their completion checks](../../game/source/engine/game/cast_.d) still pass.
[Shard already has a recipient at launch](../../game/source/engine/game/launch.d). A painted
lane would be misleading. Burst could flash at impact, but a radius alone cannot promise
damage behind a pillar. [Distance and sight](../../game/source/engine/game/space.d) also
matter across floors. A future Open Core line would require separate decisions on
direction lock, width, height, sight, body allowance and whether a second person can be hit.

For a proposed final second of locked direction with 100 ms delay each way, a stationary
defender reacting only to that cue could cover at most 5.6 yd at 7 yd/s, or 2.8 yd under
a 50% slow, before human reaction, frame and input delays. Already moving or using Dash
changes this. One second has not been established as fair.

**Comparisons still unplayed.** The [court starts](../../data/maps/court/map_markers.txt)
and [solids](../../data/maps/court/map_solids.txt) suggest a test. Against Beam from (10, 0),
move from (-10, 0) to (-10, 8). At x = -6 the sight line crosses y = 6.4 inside the pillar
centred at (-6, 6). Retreating to (-18, 0) leaves sight open. Compare normal Beam, fast Beam
and a Shard already released. From four yards, an eight-yard retreat gives twelve yards.
Crossing through leaves four and tests facing instead. Compare winding and instant Impale.
An early retreat can also open Lunge range. Test the caster's retreat by a wall and in open
space, with Bind or Pin before and during travel. Only test crossing behind the attacker
if bodies can pass. Instant Impale has no wind-up in which to react.

Compare direct Lunge with assisted swing around one pillar. Ask which exit the player meant
to take. Count unintended anchors, corrections, lost sight and whether the opponent predicted
the landing. Compare the same chase without the wall route and swap sides. Repeat both views
directly and with 100 ms each way and 2% simulated loss. Record time in melee reach and
casts lost to landing. Drop a wall route that lets the ranged player avoid contact indefinitely.

For a warning test, compare a targeted attack with one that locks its heading. Keep victim
count constant first. Record when the defender sees the final direction, when they move and
where the server places them at impact. Repeat with overlapping warnings and different floors.
If the line repeatedly promises safety that the hit rules deny, remove it.
None of these experiments was approved.

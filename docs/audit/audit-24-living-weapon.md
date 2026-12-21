# Audit 24 · Living Weapon under pressure

20 December 2026 · Design review against main at `71f9dc7`. **Research only.**
The [agreed design](../DESIGN.md#the-first-class-the-living-weapon) and
[agreed first version](living-weapon-numbers.md) still govern implementation.
The timings below are calculated unless explicitly described as measured. No human
playtest of these alternatives has taken place. All suggested changes and trial values are ours.

This consolidates *Nine Yards*, *Living Weapon in Motion* and the duel work from
*The Second Use* and *Combat that rewards adaptation*. See also the
[roster and talent review](audit-25-classes-and-talents.md), [movement research](audit-23-ninja-movement.md)
and [late jump investigation](movement-investigation.md#the-running-jump-at-step-7000).

## Review verdict

| Question | Judgement | What would change it |
|---|---|---|
| Can players break the obvious attack sequence? | Put the rematches below in 4d1 and 4d2. They work with today's actions. | If adaptation fails even with readable cues, revisit the cost of committing before adding abilities. |
| Can a technique charge on the run? | Compare a moving opening and a stationary finish on paper. This is the strongest candidate for a separate experiment. | A saved interrupt must still threaten the finish. A stationary opening must win some situations. |
| Is one Shard a fair price? | Unproven. At full stock the practical penalty can be only 19 ticks. | Show what players actually give up at full, partial and empty stores. |
| Should Bind occupy the interrupting tendril? | Keep as a second experiment, separate from Beam. | Discard if Lash first is always best or ordinary Slash presses repeatedly free the wrong victim. |
| Replace Pin, remove the Beam reset, cut random refills or change ultimates? | Keep all four changes out of the implementation plan. Each changes the value of the others. | Measure the specific problem with the current version and change one variable at a time. |

A good opening should beat inaction. Its victim should be able to learn an answer. The attacker
should then have a reason to do something different. **Try the original attack once more after
the defender adapts.** If the defender's new habit makes it strong again, both players had a choice.

## The current duel

Use the [real spells](../../data/classes/spells.txt), [effects](../../data/classes/spell_effects.txt),
[proc rows](../../data/classes/spell_procs.txt) and [60 Hz clock](../../core/source/engine/core/time.d).
Separate the key press, server decision, physical contact, visible impact and sound.
The [100 stationary fights per case](living-weapon-numbers.md#part-3-measurements-20-december-2026)
gave median caster kill times of 13.683 s against inaction, 18.017 s against first-available
Lash and 26.633 s without Beam. That identifies an important button. A stationary target
cannot tell us whether better footwork wins.

### Hold the third cut

From 100 Energy, spend 40 on Rend at zero and 35 on each successful Slash at 1 and 2 s.
At 3 s, 20 per second has restored 60. That leaves 50 and two stacks. Assume uninterrupted
contact, unchanged regeneration, no other spending, hits and no cap loss. See
[powers](../../game/source/engine/game/powers.d) and [launch](../../game/source/engine/game/launch.d).

| At 3 s | First Impale | Energy immediately after | What it costs |
|---|---:|---:|---|
| Slash, then instant Impale | 4.00 s | 0 | Cannot fund a 25 Energy Lash until 5.25 s. |
| Wind up now | 4.50 s | 45 | Stand still in reach. Two stacks survive. |
| Bind, then wind up | 5.50 s | 40 | Spend control. The rooted caster can still turn and cast. |
| Slash, then save Lash money | 5.25 s | 25 | Risk losing contact before the hit. |

Wind up with two stacks and the cooldown ends at 10.5 s. Rend lasts to 9, the two stacks
to 12. A third Slash before the bleed ends can bank the following thrust. Against a fleeing
target, taking the immediate hit may be better. Against early Harden, wait, switch or interrupt.
The hand lights advertise the threat to everyone. They do not prove enough Energy or a ready cooldown.

With the immediate thrust at 4 s, the next Lash becomes affordable 75 ticks later. A ready
fast Beam starting six ticks after Impale would finish at +67. At +14 or later the interrupt
can arrive in time. Commands precede cast completion. At 100 ms each way, transmission alone
uses about 12 ticks of the 14. The defender has to read the buildup. A direct hit that takes
health can delay Beam and reverse this result. A fully absorbed hit or a bleed tick cannot.
Harden can buy casting time but leaves Lash effective. See [damage](../../game/source/engine/game/damage.d),
[swings](../../game/source/engine/game/swing.d) and [step order](../../game/source/engine/game/step.d).

**Target swap for a later team test.** Put opponents at (3, 2) and (3, -2) relative to melee
facing east. Both are about 3.61 yards away. A has your Rend and Harden, B has neither.
A landed Slash fully absorbed by A can still earn the third stack. Spend on B. Repeat with
a dodge, an early retreat by B, or a switch back to A. The ability to abort a mistaken swap matters.

### Shoot now or lose the infection

Start with two stacks lasting 150 ticks, own Infest ending in 36 and Beam cooling for 300.
Shard flies at 38 yd/s with a five-yard minimum. Time is rounded up. Contact checks
the infection before damage. A projectile already launched can follow the victim behind cover.

| Decision | Contact | Result if the target survives and the shot lands |
|---|---:|---|
| Fire at 3 yards | +8 | Earn the reset and keep the last tick. |
| Fire at 30 yards | +48 | Miss the stack by 12 ticks. |
| Renew now at 30 yards, fire at +73 | +121 | Give up the last tick, earn the reset. |
| Wait for the tick, renew at +37, fire at +110 | +158 | Old stacks have expired. |

The ideal boundary is 22.8 yards. [Projectiles](../../game/source/engine/game/launch.d)
resolve before [aura expiry](../../game/source/engine/game/auras.d). Refreshing replaces the
pending tick, worth 1,165 before absorption with today's build and a 10% Shard roll.
After renewal and a hit at +121 the global still runs until +146. A fast Beam then finishes
no earlier than +207. Give the victim an actual corner exit, a false retreat or an open lane.
A player baited into refreshing can lose sight before firing. Check the [rhythm tests](../../apps/studio/test/engine/apps/studio/test/rhythm.d).

**The Pin boundary.** A full Pin lasts 120 ticks. Its global bottoms out at 60. A 1,008 ms
fast Beam takes 61 ticks, so the earliest finish is +121. Stun expiry runs after commands
on +120. A valid Lash on +121 can beat the finish, but waiting to see the stun end gives
no practical reaction window. Harden is usable during the stun. Compare an ordinary Beam
(+182), diminished Pin, pushback and a missed interrupt. This calculation assumes no extra
delay before the follow-up. See [cast rules](../../game/source/engine/game/cast_.d),
[interrupt](../../game/source/engine/game/effects.d) and [combat rules](../../data/baseline/combat_rules.txt).

### Nine yards on the Court

Use the free [Court geometry](../../data/maps/court/map_solids.txt). Start melee at (-14, 1)
and caster at (-5, 1), with Pin and Harden spent. Burst connects before movement. For the
73 ticks of the global, melee runs east at 3.5 yd/s to (-9.742, 1). The caster runs 8.517
yards at full speed along one of three headings, then stops and faces the pursuer.
Compare ordinary and already-earned fast Beam in separate runs. No extra swings or pushback.

| Caster heading and finish | First possible Lash on direct chase | Chase gap at ordinary / fast finish | North then stop, ordinary / fast | Keep running north, ordinary / fast |
|---|---:|---|---|---|
| East to (3.517, 1) | +142 | 6.14 / 9.70 yd | blocked / clear | blocked / clear |
| 45° to (1.022, 7.022) | +126 | 5.22 / 8.78 yd | blocked / blocked | clear / blocked |
| -60° to (-0.742, -6.376) | +114 | 4.52 / 8.08 yd | clear / clear | clear / clear |

For the chase, head straight toward the caster on the cast tick. Check Lash before movement.
For cover, pause on the cast tick, then run north for 61 or 122 steps including the release
step. In the stop case hold position after 86 steps. The north-west pillar is centred at
(-6, 6), radius 1.5. On the high line, the sight segment passes 0.57 yards from its centre
at fast release, 0.36 if the defender stops, and 1.73 if they keep running to ordinary release.
Waiting a second before starting fast Beam fails if sight is already broken. Try a Shard while
the lane is still open. See [sight and range](../../game/source/engine/game/space.d).

On the east line, compare jumping just before Burst with staying grounded. With 49 more steps
at 7 instead of 3.5 yd/s, the jump buys 2.86 yards and advances first Lash from +142 to +93.
The price is heading commitment. Repeat with a late diagonal cut. These are ideal routes.
Measure real turning, collision, quantisation and delays before treating a margin as playable.

### Who inherits Infest?

In a future team test, place a healer four yards from a dying ally and another defender
six yards away. Keep other allies outside ten yards or out of sight. Have the second defender
step to two yards before a direct killing blow. [Spread](../../game/source/engine/game/spread.d)
chooses the nearest eligible living ally in sight. The same caster's infection is replaced,
another caster's can coexist. Each spread starts a full 18 seconds with a fresh three-second
period. If the interceptor was infected 2.7 seconds ago, the next tick moves from 0.3 to
3 seconds away. If the old infection had only one tick left, the rescue can cost five more.
Attackers can switch to the incoming defender or take the point. Check source readability
with two casters before expecting the defender to make that decision.

## Casting while moving

The anime references support several different kinds of commitment. [Sage training](https://naruto-official.com/en/news/01_1321)
separates stationary preparation from later action. [Chidori](https://naruto-official.com/en/news/01_1715)
exposes a fast attacker to counters. [Sword Oratoria](https://danmachi.com/sword_oratoria/character/)
combines concurrent chanting with weapon combat. [Dragon Ball's catalogue](https://en.dragon-ball-official.com/news/01_659.html)
includes midair propulsion. [Hunter × Hunter episode 89](https://www.ntv.co.jp/hunterhunter/story/089.html)
shows an opponent exploiting the preparation. These are references for feel. An airborne
release does not establish free steering throughout the cast.

| Proposed movement permission | Actions |
|---|---|
| Run or jump, subject to normal checks | Slash, Rend, earned instant Impale, Lash, Bind, Shard, Infest, Pin, Harden |
| Grounded while moving | Burst and the optional opening of Beam |
| Plant and turn | Ordinary Impale, final Beam phase, all of Open Core |

This is a proposed split. In particular, today's instant Burst has no grounded-only condition.
The agreed talent in [DESIGN](../DESIGN.md#the-first-class-the-living-weapon) allows charging
Beam while moving. The following narrower alternative would need a separate decision.

### A moving opening

- Standing starts remain stationary. On an intentional moving start, spend one stored Shard
  immediately. Permit normal ground travel during the first half. No free shot, refund on
  cancellation or extra damage. Both versions use normal Mana and the eight-second cooldown on launch.
- At today's haste, 61 ticks to halfway and 61 to finish. Stop early and the opening still
  takes 61. If still moving at halfway, the draft allows up to one more second at half charge.
  Stopping commits to the remaining half. Running past the limit fizzles. Never brake the player.
- Keep one target. Require sight and range throughout the mobile opening and hold, then apply
  ordinary release checks. Keep facing at start and finish, interruption throughout, and damage
  delay. Moving during the final half, jumping, Dash or Lunge abandons the attack. No stored progress.
- Show a shoulder crystal leaving, the chest opening, a paused bar and a braced finish.
  Preserve normal movement control and turning. Distinguish an actual half-charge from a fast
  Beam already earned. The full redesign replaces the three-hit reset. Never stack both benefits
  by accident. Test ordinary casts first, then compare the existing complete kit independently.

**The chase.** For a pursuer at 7 yd/s, no travel ability, a five-yard Lash, no pushback
and no extra hold, subtract 122 × 7/60 from the starting gap, adding back 61 steps of retreat.
At 16 yards, standing leaves 1.77 yards and backpedalling at 4.5 leaves 6.34. At 11 yards,
a full-speed first half leaves 3.88. Running away at equal speed throughout preserves the gap.
This assumes a clear, straight route and legal facing. Repeat at a wall, after a slow and with
a saved Dash. Unrestricted travel is a comparison for the design review, not a default for all spells.

**The price can disappear.** From three uses, spend one at zero. Fire at 122, 195 and 268.
[Serial recharge](../../game/source/engine/game/uses.d) supplies one at 180. A stationary start
allows the same shots and gets its next use at 302 instead of 360. The next global ends at
341. The fourth shot is only 19 ticks later. That gap matters only if a shot is needed then.
With just one use, immediate Shard can beat Beam to cover. Repeat at zero and partial stores,
with and without refunds. Six independent Infest rolls have a 46.86% chance of at least one
success, before capped storage. Removing both the reset and the random refill at once would
hide which change created idle time.

**Open before any code.** A press near a stop or landing must never silently become a paid cast.
Specify intent and authoritative validation, including a queued request, empty store, a change of
restrictions and an interrupted hold. Resolve the [movement ordering questions](movement-investigation.md)
first. Check when damage delay affects the midpoint and whether the carry gives too much free travel.
The existing [cast state](../../game/source/engine/game/cast_.d) and [spell queue](spell-queue-335a.md)
do not establish those answers. No packet design is implied.

**Alternative kept in reserve.** Voluntarily leaving a half-formed stationary Beam on a
still-visible infested target could leave one visible crystal at the caster's feet. Return
and spend a stored Shard for a shorter cast, or let a pursuer crush the crystal. No repeat
banking or remote firing. It adds clutter and rewards camping. Compare separately only if
the moving opening fails.

## Other Living Weapon alternatives

**Melee.** Keep Rend, Slash and the transferable instant threat. Let Bind detach the same
tendril used by Lash. While it holds anyone, Lash is unavailable. A legal Slash launched on
that victim retrieves it even on a miss. Slashing someone else leaves it out. Removal, expiry
or death releases the grip. A landed ordinary Impale releases your Bind before its proposed
five-yard push. An instant thrust keeps the enemy close. No extra wall damage or free interrupt.
Lunge uses a separate spur and travels to the target's position at departure, stopping at
cover. A lateral escape can defeat the approach. Harden remains the emergency shield.

| Two stacks and own Rend, then Bind at zero | After Bind | After Slash at 1 s | Earliest separate Lash | Earliest funded instant Impale after that Lash |
|---|---:|---:|---:|---:|
| 50 Energy | 25 | 10 | 1.75 s | 3.50 s |
| 65 Energy | 40 | 25 | 1.00 s | 2.75 s |
| 85 Energy | 60 | 45 | 1.00 s | 2.00 s |

Assume everything lands and stays in reach. A caster can begin Beam while bound, invite
the cut, cancel and flee. The attacker can keep the root and risk a stationary thrust at
2.5 seconds, or let a partner interrupt. **Serious weakness** — use Lash first and Bind
during its cooldown. If that dominates or Slash repeatedly breaks control by accident,
keep today's independent actions. Also try a second enemy casting while the first is rooted.

**Caster.** Keep mobile Shard, Infest transfer and a close Burst that can rescue a teammate.
Test removing the random refill separately. A Pin alternative marks the victim's current spot
for one second. If that same enemy remains within two yards and visible at eruption, stop their
cast and root for two seconds under root diminishing returns. No lingering stun, silence,
area hit or manual aim. Lash remains possible. Under a 50% slow, leaving the centre takes
over 0.57 seconds. Subtract travel both ways, movement buffering and human reaction from
the warning before trusting it. Compare a saved Pin with one spent securing Beam. Another
proposal removes the caster recoil minimum so Lunge can escape point-blank pressure.
Choose the enemy who sets the recoil direction. A wall can spoil it. Test for endless escapes.

**Ultimates.** Compare agreed Overgrowth with a visible blade extending Slash, Rend and
Impale while leaving Lash and Bind short. Shed current plates, with Harden ending the form
early when available. No damage increase in this alternative. Compare targeted Open Core
with a planted, warned lane that locks for the final second. Test direction lock first,
then a single first-body interception, cover and displacement separately. An ally might
deliberately intercept, or accidentally absorb a shot they could not see. Try a bound victim
and a rescuer. Cutting the root to regain Lash could free that victim. Paying Strain on
commitment would prevent free repeated fake ultimates but differs from the agreed launch
cost. Keep Last Stand and automatic Clash separate. See [warning evidence](audit-23-ninja-movement.md#wildstar-follow-up-and-untested-fight-examples)
and [talent alternatives](audit-25-classes-and-talents.md#living-weapon-talent-drafts).

## Rematch protocol

1. Preserve today's damage, procs, costs, controls and connection settings. Establish the
   best simple policy in practice, including competent movement. Compare immediate Impale,
   waiting for 60 Energy and holding against Harden. For caster, compare immediate Shard,
   renewal, saved Pin, real Beam and a fake. Vary intent privately. Repeat with sides swapped.
2. Keep opening resources, gap, sight and cooldowns matched. Run directly and with
   [the existing delayed setup](../STATUS.md#playing-the-living-weapon) in both sets.
   Capture both screens and the server result. Note the first visible cue, press, request,
   acceptance or refusal, launch, contact, available response and actual escape. Separate
   choice, execution, hit rolls, pushback, queue effects and movement correction.
3. Before showing the replay, ask what the loser expected, what they would change and what
   they gave up. Give them that same opening again. A prediction from a paused clip and a
   successful action in live play are different observations.
4. Report wins per eligible opportunity by player pair and situation, time in reach, useful
   actions, idle time, survival, defences saved and inconclusive trials. Vary order. Check
   whether adapting beats the strongest routine on fresh attempts, then whether a defender
   can learn a counter. Use prior play to identify the stronger player. Twenty rounds are
   the [design checkpoint](../DESIGN.md#how-we-would-know), not twenty independent pairs.
5. If the cue appears too late, address readability or input ordering first. If one routine
   keeps winning, examine the cost of commitment. If players can already explain and reverse
   the outcome, keep the simpler kit. Only the user judges feel and decides what to build.

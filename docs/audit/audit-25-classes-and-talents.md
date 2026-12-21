# Audit 25 · Classes, talents and the rematch

20 December 2026 · **Research archive. No new kit, name, talent, number or team rule is approved.**
[DESIGN](../DESIGN.md#decided) owns decisions. The first two Living Weapon kits are playable.
The remaining eight pages of the roster study were proposals. These are working labels.
Alternatives in different studies can conflict. Do not combine them into a specification.

## Where the research lives

| Question | Record |
|---|---|
| What is agreed, what has been played, what damage is measured? | [Design](../DESIGN.md), [status](../STATUS.md#playing-the-living-weapon), [numbers and limitations](living-weapon-numbers.md) |
| What did WoW, hero games and WildStar suggest? | [Hero games](audit-16-hero-games.md), [bosses](audit-17-npc-spells.md), [modern spells](audit-18-modern-spells.md), [telegraphs](audit-19-wildstar.md), [warning timing correction](audit-23-ninja-movement.md#wildstar-follow-up-and-untested-fight-examples) |
| What survived the first anime and ninja studies? | [Powers under pressure](audit-22-anime-powers.md), [movement, controls, terrain and travel](audit-23-ninja-movement.md), [what went wrong in prediction](movement-investigation.md) |
| Could better players win with fewer buttons? | [Living Weapon duels, Court routes, resource costs and moving casts](audit-24-living-weapon.md) |
| What happened to the broader alternatives? | This review consolidates *Four classes and talents*, *Ten ways to win*, *The second use*, *Anime fight studies*, *Class design verdict*, *Combat that rewards adaptation* and the class revisions in *Nine yards*. |

### Review judgement

Keep the common controls, visible choices and different weaknesses. Use attack, defence,
mobility, crowd control and utility as questions about a team. Requiring every spec to fill
five slots gives the fastest fighter a reliable hold and the best defender a reliable exit.
That removes the reasons to need a teammate. Every player should still have something useful
to do alone. A close-range weakness can coexist with a way to punish a careless approach.

Before adding a button, find a second use for an existing one. A shooter can save Pin for
a teammate. A pursuer can abandon a kill to interrupt. Leaving a lane can win the objective.
The opponent should see the investment, understand what they can force and have more than
one possible response. A longer input sequence can still have a single correct answer.

## Ten ways to lose

| Spec | Distinct contribution | Mistake to punish | Opponent's answer |
|---|---|---|---|
| Living Weapon melee | Bank a threat on one victim and finish another | Spend the last Energy or gap closer | Cast into the opening or leave reach |
| Living Weapon caster | Threaten a lane and punish an exposed finish | Plant too soon or waste a reset | Break sight, interrupt or force the last shot |
| Living Weapon healer | Invest in one patient who can stay connected | Transfer on the first sign of a swap | Return to the old target or split sight |
| Machine Body melee | Reach a flank before help arrives | Spend the exit on entry | Delay the turn, then root or pursue |
| Machine Body ranged | Maintain pressure at middle distance | Forget the emitter or overstay | Close inside its band, break sight or destroy it |
| Psychic caster | Move an enemy relative to prepared ground | Throw from the wrong side | Cross the centre and take a free exit |
| Psychic support | Protect one angle and offer a crossing | Rotate the screen too early | Attack from the old angle or walk through |
| Curse User melee | Make an opponent commit protection early | Spend the mark or guard on a bluff | Hold the shield or attack someone else |
| Curse User caster | Make leaving costly | Stake ground the opponent already wants | Stay, force the owner out or pay and leave |
| Curse User healer | Predict attacker and patient | Choose the wrong attacker | Switch finisher or expend a small deliberate hit |

## Living Weapon talent drafts

Keep the agreed pairs as the comparison. The following alternatives describe different
iterations. Compare one pair at a time. The last column assumes the [new kit study](audit-24-living-weapon.md#other-living-weapon-alternatives).

| Row | Agreed first version in brief | Earlier alternatives | Latest workshop pair |
|---|---|---|---|
| Melee travel | Two Lunges or slow | Brake short or return to a bound enemy, releasing the root | Hold backward on departure to stop short with less reach, or extend reach with a warned destination |
| Melee attack | Faster Impale or more damage against a bleed | Push only on wind-up, follow the instant throw, or spend Rend for the next tick now | Longer push with less direct damage, or a shorter wind-up that gives up the push |
| Melee defence | Harden heals or enemy break grants an instant thrust | Recover Lash's Energy cost, a stack or part of unused absorption | Thinner plates healing on intact expiry, or shorter full plates granting one stack when broken |
| Caster travel | Recoil to an ally or two uses | Last Shard origin as a guarded return point costing a shot and Lunge | Short sideways recoil or full backward recoil with a longer targeting range |
| Caster attack | Charge moving or more damage against own Infest | Only earned Beam moves, split a reset across two targets, or consume infection for its next tick | Longer carry with cooldown on abandoned hold, or no hold and a Shard refund on a landed paid cast |
| Caster defence | Interrupt protection or Burst roots | Brief root or longer slow | Longer forward cone or a non-damaging circle leaving a slow zone |

The [numbers audit](living-weapon-numbers.md#6-talents) describes **no wind-up** when Harden
breaks. Do not silently give it a cooldown reset. Resolve overlap with three stacks before
implementation. If a target is already instant, how often does a second source do anything?
An ally-only movement choice can have no target in a duel. An interrupt-proof moving Beam
might close both answers to a bad casting position. Test the combination, including the moment
the shield breaks. The refund draft is especially suspect because a full store already
[refills early](audit-24-living-weapon.md#a-moving-opening).

A proposed Shard return point belongs to one caster. The original sketch placed it on a shot
from full stores, another replaced it on every shot. Pick one if studied. A second shot can
sacrifice an exit. Show its location and expiry, respect collision and spend an actual use.
No health rewind, teleport through walls or silent fallback to a different destination.
This is separate from the proposed half-charged Beam crystal.

## Eight unbuilt kits

Each list records an early kit, an ultimate, three talent alternatives and the later criticism.
The criticism matters more than the working names. Nothing here changes the development order.

### Living Weapon healer

- **Stitch** links a patient. Effective **Mend** builds a reserve on that link. **Splice** restores
  health now or **Carapace** spends the same reserve on prevention. **Barb** attacks a recent
  aggressor to extend reach. **Reel** pulls the healer into danger. **Molting** divides a finite
  extra heal among nearby wounded allies in sight.
- **Pairs.** Leave a parting heal or carry some investment to a nearby patient. Gradual Splice
  while connected or a larger save that severs the link. Stop Reel early for reach or spend
  reserve for protection on arrival.
- **Revision.** Replace three more stacks with a visible, capped thread fed by useful healing.
  Range or sight breaks spill the reserve. Keep plain Mend on another patient. Try the fake
  swap from empty as well as full. Reject if scratches prepay every save, or ordinary Mend
  makes transfer irrelevant. [Lending armour](audit-22-anime-powers.md#living-weapon--lend-the-remaining-armour)
  is a different proposal.

### Machine Body melee

- **Drive** is a basic hit that vents on an exposed angle. **Cross** commits through a selected
  position. **Brake** stops short for Heat. **Ram** spends Heat capacity on a heavy commitment.
  **Vent** cools while stationary with a visible exhaust. **Slipstream** accelerates until a sharp
  turn. **Overdrive** defers lockout but leaves cooling owed even when the victim escapes.
- **Pairs.** Cheap short pass without Brake or longer pass with an early cutoff. Vent from a
  stationary frontal hit or cool slowly while walking without exhaust damage. Force lockout
  for a stronger Ram or pay to withdraw early without the hit.
- **Revision.** Fold Brake into a second Cross press. A free automatic stop and reliable slow
  would make pursuit too safe. Turning early protects the far side but exposes the near side
  to a brake. Try a wall behind the victim and Dash already spent. Preserve walking and basic
  attacks during overheat. Shelve the return pulse along a rush path until path history is reliable.

### Machine Body ranged

- **Wire** grows signal on one victim within a visible distance band and Heat on the operator.
  **Needle** pressures another target. **Discharge** converts signal into damage or **Bleed Off**
  converts it into cooling. **Relay** moves the origin to a destructible emitter. **Backblast**
  retreats for Heat capacity. **Blackout** warns of a pulse from the chosen origin.
- **Pairs.** Automatic Relay at Dash takeoff or carry it slowly with buildup paused. Burn Relay
  for a quick release or leave a delayed pulse where the target stood. A weak hit with less
  cooling or sacrifice the emitter for more cooling.
- **Revision.** Require both operator sight and the emitter's path. Spend all signal once.
  No cooling on an empty link. Closing on the shooter can leave Wire intact if Relay is still
  ideally placed. Pressure the emitter instead. Drop Relay if the distance is unreadable.
  Keep the victim's controls usable. Virus then Overload duplicated a curse sequence.

### Psychic caster

- **Weight** plants one mass at a selected body. **Debris** exploits its angle. **Crush** ramps
  near it. **Fold** draws it toward the caster until stopped. **Throw** pushes outward from
  the locked mass using the victim's side at impact. **Bulwark** cuts ranged sight both ways
  while allowing bodies through. **Collapse** pulls once before a delayed hit.
- **Pairs.** Ally placement or Dash origin. Short group push or single inward pull. Wide brief
  cover or narrow longer cover dismissible to restore an allied shot.
- **Revision.** Reserve the mass once for Throw, wall or ultimate. No refund on dropping cover.
  Highlight the centre where direction is undefined. A victim crossing it can reverse a push.
  Mistakes can save an enemy. Try two walls in the same doorway and a flanker already inside.
  An earlier alternative used the wall itself as ammunition, opening the lane on both sides.

### Psychic support

- **Pulse** heals or attacks. **Screen** protects one crossing against incoming ranged hits.
  **Pivot** turns the plane in place. **Wrap** spends its remainder on a body. **Gate** spends
  it on a voluntary escape using a fresh Dash. **Repel** protects a nearby ally. **Procession**
  advances a wide screen while occupying the support.
- **Pairs.** Weaker remote plane with Pivot or stronger fixed guard. Full remaining Wrap at
  touch range or a divided shield. One fixed return route or two shorter crossings.
- **Revision.** If Pulse repairs, require useful contact from the exposed side. Limit repairs
  to original strength. A diver can walk through. Never turn normal movement into an accidental
  acceptance or cancel an ally's winning cast. Distinguish this one-way protection from Bulwark.

### Curse User melee

- **Etch** marks one foe. **Break** threatens a committed finish. **Guard** covers a frontal
  hit and opens **Riposte**. **Feint** cancels early for a sidestep but spends the cooldown.
  **Seal Wound** spends the mark to survive. **Cursed Blade** extends reach for a deliberate strike.
- **Pairs.** All-angle guard without a reply or longer Riposte against the marked enemy.
  Locked forward finish or delayed wound. Retreating feint or a step around the flank.
- **Revision.** Try a single visible mark before another three-cut sequence. Spend at commitment
  so leaving reach can spoil the hit. Avoid automatic detonations. Another draft spent the mark
  on a guard against that attacker alone. If waiting beats both real and fake, cut the bluff.

### Curse User caster

- **Ember** and **Rime** place one fire and one frost mark. **Detonate** burns, slows or combines
  into one hit. **Seal** stakes a mark in a public ring. **Collect** claims it if the victim
  voluntarily leaves first. **Ash Veil** instead spends fire on protection. **Domain** stakes
  existing marks while leaving outsiders able to help.
- **Pairs.** Transfer the claim without damage or take a shield. Keep separate burn and slow
  or delay a blast at the victim's feet. Small frost-first boundary or wager both on a wider one.
- **Revision.** Use a second Seal press for Collect. Forced exits, ties and expiry cannot pay
  the attacker. Stay and force the owner out, or pay to reach an ally. Compare the point with
  the route from spawn. A two-person seal that enemies erase by meeting is a team alternative.
  The earlier [ritual](audit-22-anime-powers.md#curse-user--break-the-ritual) constrained only the caster.

### Curse User healer

- **Witness** names an attacker and **Ward** a patient. **Mend** is independent. **Pardon**
  ends the wager for immediate help. **Censure** spends the enemy mark offensively. **Absolve**
  removes a removable effect at the price of protection. **Return** prevents a lethal blow
  from that named attacker only. Allied cleansing and death prevention are future mechanics.
- **Pairs.** Prevention before a qualifying hit or larger healing after survival. Gradual
  Pardon or share with the healer. Spend Censure to protect yourself or heal the former patient.
- **Revision.** Keep both names important. Change Witness and lose Ward. Exclude old ticks,
  pre-launched shots and fully blocked attacks. Compare with and without automatic swings.
  Try drawing the ward with a small deliberate attack, changing the finisher or attacking the
  healer. Reject if incidental damage spends it before either player can make a choice.

## Talent depth

Three independent public choices of two give eight builds per spec and 80 across ten.
This is a count of loadouts, not evidence that they play differently. Compare a single row
under all four combinations of the other two. Three times four gives twelve comparisons per
spec. A fourth binary row gives sixteen builds and 32 such comparisons. The earlier suggestion
to aim for five rows of three is withdrawn. No automatic expansion.

Start with the strongest suspected combination. On melee try two approaches, a quicker
wind-up and the Harden break bonus. Try slowing for an ally's Beam when Burst already slows,
faster wind-ups in a fight full of instant thrusts and bleed damage when the right move
is a target swap. [Movement limits](../../game/source/engine/game/space.d) use the strongest
slow. Test each pairing for overlap and each strong build across offence, survival and exit.
A choice that removes the need to watch an opponent is a candidate for removal. A third option
only merits discussion when an independent decision is missing even after both choices work.

## Team fights that could disprove the roster

1. **The same rescue.** Give all three supports one exposed crossing, a wounded ally and a
   second patient. Test without voice. Split the thread, flank the screen or switch attacker.
   An ally declining the offered move must retain control. Repeat with a feigned switch.
2. **Two entrances.** A machine crosses through a screen with a healer connected. Hold Throw
   until Brake is spent. A sideways push can sever the thread. Test whether a saved exit or
   voluntary Gate changes the outcome. A screen that covers every approach is too strong.
3. **Two finishers.** A corner breaks Wire but costs point presence. Ward covers curse melee.
   Pinning melee gives the hacker time. Leaving breaks Wire but a teammate must cover the point.
   In the rematch, discharge early and Feint toward the exit. A late Witness cannot catch a shot
   already fired. Compare a kill with buying a crossing without killing anyone.
4. **Control and overlap.** Add a third attacker, late switches, repeated screens, pushes and
   alternating death saves. Duplicate specs are stress cases only. Measure the union of intervals
   with no useful response. A rooted caster may still cast and a stunned player may still Harden.
   A button that cannot resolve in time does not count as a save.
5. **Ultimate economy.** Under a simple sum, five victims each losing a fifth of maximum health
   could fill Strain from one attack. Compare equal starting meters with actual carry-over.
   If a common support meter is ever studied, count each portion of damage prevented or healed
   once. No credit for overheal, unused shields or friendly damage. Keep the current decision
   on Living Weapon Strain separate. Do not reward winning the first fight twice with bonus stats.

## Source trail

The fiction is a source of questions. The mechanics and verdicts are ours.

- [World Trigger interview](https://www.viz.com/blog/posts/interview-world-trigger-2023),
  [team use of wires](https://lineup.toei-anim.co.jp/ja/tv/worldtrigger_02/episode/7/) and
  [equipment questions](https://worldtrigger.info/article/qanda.php?gr=2) informed common
  tools with different uses. [Hunter × Hunter](https://www.ntv.co.jp/hunterhunter/story/118.html)
  informed inviting an interrupt. [One Piece](https://one-piece.com/anime/o2851/index.html)
  informed committing speed before the cost arrives.
- [Neji's counter](https://naruto-official.com/en/news/01_1817) and
  [Jujutsu Kaisen](https://jujutsukaisen.jp/en/episodes/24.php) informed turning a link against
  its owner. [Black Clover](https://bclover.jp/season1/story/detail.php?id=1000433) and
  [Haikyu](https://haikyu.jp/news/2165/) informed assistance with a choice left to the ally.
  [Bleach](https://bleach-anime.com/keyword/) and [Todo's teamwork](https://jujutsukaisen.jp/episodes/20.php)
  informed shared conditions and optional follow-through.
- [Sirlin on move value](https://www.sirlin.net/articles/designing-yomi),
  [WoW arena timing](https://worldofwarcraft.blizzard.com/en-us/news/21952450/midgame-moves-is-time-on-your-side)
  and [For Honor on one input covering multiple outcomes](https://www.ubisoft.com/en-ca/game/for-honor/news-updates/1NJ25mhgW6XrJTNQkMalq3/warriors-den-recap-june-3rd)
  informed the rematches. [Riot on readable counterplay](https://www.leagueoflegends.com/en-us/news/dev/quick-gameplay-thoughts-may-14/)
  and [Blizzard on team formats](https://news.blizzard.com/en-gb/article/24104605/director-s-take-opening-up-the-conversation-on-5v5-and-6v6)
  informed overlap tests. [Anticipation research](https://pubmed.ncbi.nlm.nih.gov/40090558/)
  and [NIST on grouped experiments](https://www.itl.nist.gov/div898/handbook/pri/section3/pri332.htm)
  informed separating prediction from execution and matching trials by pair.

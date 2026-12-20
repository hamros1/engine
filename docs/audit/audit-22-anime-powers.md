# Audit 22 · Anime powers under pressure

20 December 2026 · **Research only. None of these proposals has been approved.**
This is an archive of the discussion, including ideas we questioned or would cut. It grants no
permission to build, name, balance or schedule anything. Only the user changes
[the agreed design](../DESIGN.md#decided). Existing decisions there stand independently.

The links below explain the source material. The proposed rules, fight examples and judgments
are ours. Each is an alternative to consider, never a package to add to a class. See also
[visual references](../REFERENCES.md), [earlier game comparisons](audit-16-hero-games.md),
[movement](audit-23-ninja-movement.md) and [warnings](audit-19-wildstar.md).

## What would make these classes different to fight?

| Existing theme | Risk in the sketches | Question the opponent could ask |
|---|---|---|
| Living weapon grows weapons | An ordinary attacker with spectacular effects | Which body is exposed now? |
| Machine body builds Heat | Speed earns a burst that also wipes out its cost | Can I make them commit before they are ready? |
| Psychic controls space | A succession of stuns and forced moves | Where will I land if I stand here? |
| Curse user places marks | Rogue combo points with different graphics | Which condition can my team break? |

The references in [DESIGN](../DESIGN.md#sketches-of-the-other-three-classes) distinguish agreed
themes from sketches. A research heading below is a description, never an ability name.

## Curse user · Break the ritual

**Source.** In [Naruto's Shikamaru retrospective](https://naruto-official.com/en/news/01_1910),
pulling Hidan out of his ritual diagram saves Asuma. [Hunter × Hunter's glossary](https://www.ntv.co.jp/hunterhunter/dictionary/index.html)
describes the power a user can gain by accepting real restrictions and consequences.

**Proposal.** Spend your own mark on the selected opponent when the ritual begins. A seal appears
under **your** feet and stays there. You can move within it to keep sight. The victim is free to
act. Leaving the seal, interruption or losing sight breaks the ritual. Check range and sight at
release. A failed ritual still costs the mark. A fake start can bait an interrupt at a price.

**Read and answer.** Use a cast bar and let the rim crack as the caster approaches it. The victim
can take cover. A teammate can shove the caster out. The caster can step toward the shove so
there is more room behind them. There is no second ring under the victim, guaranteed hit, reflected
damage or prison. The interesting decision is who spends a position to save someone.

**Paper test.** Place a pillar beside the objective. A caster spends a mark. Their guard threatens
to root the victim on the way to cover. The victim's ally approaches for a shove. Does the guard
now root the rescuer and let the victim reach cover? Does the caster move within the seal? Try both
sides, then play the same exchange with a normal stationary cast of equal warning and payoff.
If the decisions do not change, cut the circle. In a crowded fight, try two hostile casters.
Can the victim identify the right seal and tell which teammate can help?

## Psychic · Change the origin of force

**Source.** [JoJo's account of erasing space](https://jojo-portal.com/anime/du/character/03/)
shows how one rule can move either participant. [World Trigger, second season, episode 5](https://www.toei-anim.co.jp/tv/wt/wt02/episode/summary/5/)
pairs one fighter's wire placement with a teammate's speed.

**Proposal.** A possible alternative to the sketched Throw. Leave a visible knot of debris at your
feet, reposition, then select an enemy and push them directly away from the knot. A knot behind
the enemy sends them toward you. A knot between you sends them away. One rule can protect a
teammate, split a group or threaten the point.

**Read and answer.** Show the projected direction on the threatened player and fix it at release.
Cross the knot to reverse the push or break sight to either the psychic or the knot. Require
both lines of sight. At the exact centre there is no direction, so the proposal would refuse the
push. A wall stops travel. No extra wall damage or second forced move.

**Cut it if** people cannot predict where they will go, or every objective fight becomes a contest
to eject the other team. Compare with an ordinary push. Being moved repeatedly with no opportunity
to act would be a poor way to convey psychic power.

## Living weapon · Lend the remaining armour

**Source.** [Kodansha on Parasyte](https://kodansha.us/essays/parasyte-hitoshi-iwaakis-psychological-portrait-of-humanity-through-aliens/)
describes two intelligences sharing a body. [JoJo's power of repair](https://jojo-portal.com/en/anime/du/character/01/)
has a useful limitation. It cannot heal its owner.

**Proposal for a future healer.** Tear the surviving plates off your own body and stitch them
around one selected ally. Transfer only the remaining absorption, with the original expiry.
On success the healer is bare. Spent capacity stays spent and the recipient cannot pass it on.
This does not change the existing melee or caster Harden.

**Read and answer.** Show the plates leaving one body and arriving on the other. Feint pressure
on the front line, then switch to the exposed healer. Or wait out a nearly spent shell. The healer
can keep it and let the front line retreat instead.

**Risk.** Life, sight and range would need checking at transfer. A failed transfer leaves the
shield in place. The server would need to order a simultaneous hit and transfer exactly once.
[Current aura messages](tooltips.md) cannot report remaining absorption. Cut this if distance
makes the transfer free, or if players cannot judge whether the remaining plates are worth saving.

## Machine body · Choose when to pay

**Source.** [Fire Force's glossary](https://fireforce-anime.jp/season1/special/keywords.php)
describes overuse worsening a physical limit. [Darker than Black](https://www.d-black.net/intro/keyword.html)
makes using a power incur a payment afterward.

**Problem.** Suppose going fast builds Heat. Spending it grants the strongest burst and also
cools the machine. Aggression just earned its own escape from the intended consequence.
There may be only one sensible rotation.

**Alternative.** High Heat could grant access to a decision. Vent early to give up the burst
and keep a safer exit, or commit to speed and owe the planned slow afterward even on a miss.
Keep ordinary attacks and turning available. Separate the vent and the commitment by sound
and silhouette. A white-hot spine or loud vents could tell the opponent to turn and fight.

**Read and answer.** Bluff a retreat toward cover, survive the rush and turn during recovery.
If the machine vents, use the pause to contest. Compare against a plain cooldown. Reconsider
the design if farming Heat in safety is optimal, recovery guarantees death, or nobody changes
a decision on seeing the meter. How Heat pays for an ultimate remains open.

## Other magic and deception ideas

| Source | Alternative worth discussing | Reason to hesitate |
|---|---|---|
| [Kekkaishi and the stages of a barrier](https://www.ytv.co.jp/kekkaishi/) | A ward catches the next hostile push on a willing ally. The ally chooses when to release the stored movement. | An invisible stored direction is unfair. Discarding the cost could turn the ward into a free escape. |
| [Naruto and the information a clone returns](https://naruto-official.com/en/news/01_1694?nolangsuggestion=1) | A paper double watches a doorway. It tears when crossed and alerts both teams. No damage, new health bar or target switch. | If ordinary communication already does the job, save the button. |
| [Frieren and learning another mage's magic](https://frieren-anime.jp/character/chara_group1/1-14/) | A hacker samples the school of a completed hostile cast. The next ward protects only against that school. Show its symbol and colour. | Lash already rewards school knowledge. This needs a different decision. Copying arbitrary spells creates a large interaction and balance burden. |
| [Naruto's marked destinations](https://naruto-official.com/en/news/01_1709) | A visible wall seal offers a return while fighting on the point. Opponents can guard the exit. | A correction could look like a second teleport. See the [movement evidence](movement-investigation.md). |

## Ideas argued against

These are critical judgments from the discussion. They carry no approval or permanent veto.

- **Global time stop.** [JoJo](https://jojo-portal.com/en/anime/du/character/05/) makes it dramatic.
  In 6v6 it could turn eleven players into spectators. Consider personal acceleration, posture and an audible end to the rush.
- **Mind control for ordinary inputs.** [My Hero Academia](https://www.heroaca.com/character/chara_group01/03-02/)
  uses a power triggered by answering a question. Punishing a heal that was already queued gives
  the player no decision. Any comparable condition would need advance notice and a real alternative.
- **A private duel or guaranteed hit inside a domain.** Locking out both supports or enclosing the
  point can settle the fight with one press. Consider restricting the creator instead.
- **Repeated instant crossings.** [Mob Psycho 100](https://mobpsycho100.com/2nd/chara/shimazaki.html)
  combines prediction and teleportation. In a facing-based game this can reduce a duel to camera
  speed. A visible, punishable destination would be a more promising experiment.
- **Armies of identical clones and random transformations.** Extra targets can defeat Tab selection.
  An unpredictable change of rules makes a loss hard to explain. Keep a real body identifiable.
  The existing idea of a deliberate, visible transformation is a different case.

## What has not been tested

None of these concepts has been playtested here. Before considering one, ask what it costs,
what both players can see, what the victim or an ally can do, and whether that answer remains
readable with twelve players and a delayed connection. Ask the loser why it worked before
showing the replay. If players cannot read the existing instant Impale or fast Beam, more
simultaneous rules could make that worse. No proposed power warrants a damage increase.

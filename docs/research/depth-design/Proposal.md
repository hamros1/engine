# Living Weapon · Can the opponent make the best move wrong?

**Design review for Hampus · 21 December 2026 · merged main d5a833d**

**Keep tab targeting and both seven-action kits for the next playtest. Withhold more mobility, damage and progression until the current game passes three tests.** The most promising part of this game is deciding whether to spend an earned attack while the other player still has a reason to stand and fight. The largest threat is that a team can divide the jobs so no individual ever has to make that decision.

[Both kits and six builds](Kits.md) · [Nine fights](Fights.md) · [First three experiments](Experiments.md) · [Evidence and prior recordings](Evidence.md) · [Ten specialist studies and cross-reviews](Review.md)

## The case for one more round with these rules

At three yards both fighters have prepared their big hit. Melee has 35 Energy. Impale now leaves no money for Lash. Hold the thrust and the caster can start Beam, cancel it, draw Lash and finish the second cast. But if melee spent first, the fake can give them time to earn Lash back. The same bluff can punish the careful player and save the reckless one.

That reversal exists in the [recorded delayed cases](../duels-e951ef1/evidence/Energy.csv). With one interrupt timing, opponents launched 19 of 30 real Beams after the instant expenditure and zero after banking. Against a particular fake and retry the result reversed to zero and 18. Those are launches under scripted conditions. **A human advantage from learning another person remains unproven.** A fixed rule responding to a bar can beat a timer. Players have to beat a good bar response too.

| Decision | My judgement |
|---|---|
| Keep | Transferable preparation, interruptible stationary Beam, voluntary cancellation, ordinary versus mobile Impale, independent Harden, full control during recovery and the two opposed Lunges. They let a weaker player exploit a repeated habit. |
| Fundamentally weak | Immediate pursuit into Bind is hard to dislodge in the scripts. A full Pin into prepared Beam leaves one nominal step past stun. Allies can supply control without paying the attacker's opportunity cost. |
| Too complicated | More meters and charge states tell the same story if they all say “attack now”. Three binary rows before the base weaknesses are known multiply ways to erase them. |
| Missing | Evidence that people can recognise *who* is prepared, distinguish legal contact from prediction and take the last useful action. Evidence of credible team rescues without surrendering the objective. Evidence of learned adaptation beyond a fixed mixed response. |
| Abandon in this proposal | Automatic Clash, damage-fed comeback acceleration, taxing partial Beam progress, generic fatigue, stacking mobility with immunity and numerical talents that reward the normal opener. These are recommendations to reconsider agreed drafts where applicable. No decisions have been changed. |
| Prioritise | Human rematches, coordinated focus and the real Pin deadline. Then consider a single cost only if an opponent still cannot make the routine wrong. |

## A distinctive combat direction

The Japanese supernatural influence should show in **what the body can no longer do once it commits**. The hunter wants a limb available to interrupt, the caster wants an exposed core available to fire, and a wounded teammate wants somebody else to take the spreading infection. Show the opportunity, let the timing remain private and make the consequence legible. [The anime study](independent/02.md) compares restrictions, sacrifices, misdirection and shared physical vulnerabilities across the requested works. [The competitive study](independent/01.md) asks what an equally informed adversary can do about them.

I would keep three forms of expertise in the same encounter.

1. **Before contact**, force a choice of endpoint. Step just inside eight, deny the recoil, threaten a corner or deliberately leave an anchor that a partner can cover. A retreat on seeing a nine-yard launch will often be too late.
2. **At contact**, choose which future answer to give away. Make the third cut, start a visible ordinary thrust, keep Lash money or accept an armoured shot. The other player can fake, call the bluff, change target or walk out. Escaping to cast again is different from winning by running indefinitely.
3. **After contact**, use the situation the two players created. The shield is gone, someone still has a loaded attack, a different body is about to inherit infection, one player holds the corner. This is where a reversal should feel extraordinary. Keep routine hits quiet enough to hear the next decision.

**The team constraint comes first.** [Three casters can exceed protected melee health by at least 953](Evidence.md) under a clean six-second alignment without crits. Leaving all three Burst circles makes even the maximum noncritical sequence survivable. What matters is whether defenders can see it coming and save the target while still holding useful ground. Pressure from several angles changes that answer.

**The first new rule I would consider is narrow.** If human tests establish that full Pin routinely guarantees the follow-up, prototype spending only the completed fast Beam bonus when Pin actually launches. Keep partial progress, ammunition and the cooldown reset. Compare against unchanged Pin. A caster can still fire first, fake or Pin for space. The defender can punish unprotected firing. Drop it if everyone simply Pins before the third shot. A teammate can still stun for the caster. This cannot protect teams.

The more original idea is making Lash release the same player's Bind. **Keep it on paper for now.** Holding strafe while rooted could cause even a missed Lash to end Beam by restoring movement. At the wall it may buy no freedom at all. The cost must produce a deliberate decision and a usable escape. [How peer review changed these choices](Review.md)

## Ranked decisions

Judgements in priority order, including existing decisions worth defending. High is desirable except for cost and balance risk. Cost is incremental from main, including visibility, replay and team consequences. Ratings compare design potential and are not measurements. “Recommend prototype” is conditional on the [specified failure](Experiments.md) and later approval.

| Rank and mechanic | Depth | Skill | Counterplay | Originality | Readability | Cost | Risk | Long-term value | Verdict |
|---|---|---|---|---|---|---|---|---|---|
| 1 Beam, fake and Energy reserve | H | H | H | M | M | L | M | H | Keep existing |
| 2 Opposed Lunges and interception | H | H | H | M | M | L | M | H | Keep existing |
| 3 Held or planted Impale and armour | H | H | H | M | M | L | M | H | Keep existing |
| 4 Infection interception and target switching | H | H | M | H | L | M | H | H | Investigate further |
| 5 Pin spends only full preparation | H | M | H | M | M | M | H | H | Recommend prototype |
| 6 Lash releases own Bind | H | H | M | H | L | M | H | M | Investigate further |
| 7 One public replacement or unchanged | H | M | H | M | H | H | M | H | Investigate further |
| 8 Ordinary-only Impale throw | M | H | H | M | M | H | H | M | Defer |
| 9 Dash sharing Lunge recovery | M | H | M | L | M | H | H | M | Defer |
| 10 Extended blades or exposed Open Core | M | H | M | H | M | H | H | M | Defer |
| 11 Public crystal counts and two-shot Pin | M | M | L | M | L | H | H | L | Defer |
| 12 Damage-fed Strain with Last Stand | L | L | L | M | M | H | H | L | Reject |
| 13 Automatic Clash | L | M | L | H | L | H | H | L | Reject |
| 14 More talent rows, throughput and unrestricted mobile immunity | L | L | L | L | L | H | H | L | Reject |

## Decision for Hampus

I would authorise **evidence gathering on unchanged rules first**. In order, test whether real opponents can exploit and reverse a learned habit, whether three organised casters leave a credible rescue, and whether Pin's apparent answer is usable. If coordinated attacks repeatedly kill through informed positioning and intervention, make team counterplay the next design problem. If both sides can adapt after disclosure, leave the base abilities alone. If a repeatable routine still beats informed counters across routes and resources, reopen the commitment rules before adding specs or reconsidering aim.

The [experiment plan](Experiments.md) sets the conditions for each branch. The [cross-review index](Review.md) links every original memo and challenge. These recommendations use prior scripted fights, current source, primary external references and paper counterexamples. No new gameplay, prototypes, matches or human outcomes were produced. The 500-match question is open.

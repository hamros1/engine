# What changed under cross-examination

[Verdict](Proposal.md) · [Test programme](Experiments.md)

The ten specialists wrote independently before reading each other. Their original recommendations stay intact, including rejected options. The two right columns separate objections from my decision. The reviews are deductions and counterexamples. They supply no new match results.

| Specialist and original evidence | What the reviewer tried to break | How it changed the recommendation |
|---|---|---|
| [01 Combat depth](independent/01.md) | [All nine peers and self](review/01.md) · A fixed response to the bar beats a blind timer without learning. An infection transferred on death may give no earlier warning of a target switch. | Add a bar-aware control and matched random delays. Reject automatic eligibility as a warning unless the new victim actually has time to act. |
| [02 Anime and supernatural rules](independent/02.md) | [Melee, caster and pace](review/02.md) · A fake beside a wall already wins the interrupt. Two overlapping casts can make a dramatic silence misleading. | Score the new escape or saved Pin. The decision to fake must survive knowing the trick. Preserve the other caster's audible and visible threat. |
| [03 Melee](independent/03.md) | [Caster](review/03.md) · Force emergency Pin before the third Shard. After two hits Beam may still be cooling. After three its reset survives. | Reject taxing partial progress. The narrower full-only proposal retains the testable extra 61 steps without that perverse penalty. |
| [04 Caster](independent/04.md) | [Melee](review/04.md) · Hold strafe while rooted and cast. A missed Lash under a release rule could end Beam through movement, even against a wall or on a different target. | Keep independent controls. Try ordinary expiry first. Distinguish broken concentration from school lock, and visible release from real ground gained. |
| [05 Resources](independent/05.md) | [Talents](review/05.md) · From full, Bind into both the faster and ordinary thrust can leave 65 on release. The shorter version may have no continuing Energy cost. | Test a cast timed between those finishes. A moving Beam that cancels at each corner needs to give up real pressure. No general tree yet. |
| [06 Movement](independent/06.md) | [Pace](review/06.md) · Nine steps running can leave four aligned Burst circles from nine yards, where backpedalling cannot. Surround the defender and the escape runs into another circle. | Add geometry and objective cost to the team test. Two five-yard Clash throws from two yards can open both Lunges. One blocked throw leaves seven and neither. |
| [07 Talents](independent/07.md) | [Resources and pace](review/07.md) · A root talent may replace sacrificed Pin. A five-second interrupt shield can protect a roughly four-second ultimate. | Test one sacrifice without talents. Use the same public unlock clock across builds. Never award a shield-break proc for voluntarily shedding armour. |
| [08 Pace](independent/08.md) | [Movement](review/08.md) · Dash from three opens Lunge at about 200 ms, then a planted caster loses that window around 429 ms against a runner. A hypothetical 250 ms response plus transit loses the race. | Test continued running into Lash before buying a mirrored escape. A theoretical range crossing does not establish a reactive counter. |
| [09 Competitive balance](independent/09.md) | [Both specs](review/09.md) · One player holds Bind while another interrupts. An empty caster Pins for a loaded ally who fires at +76 inside the stun. | Neither price protects teams. Test unmodified coordinated pressure first. Keep teammate intervention and target recognition separate from solo outcomes. |
| [10 Engine](independent/10.md) | [Feasibility across proposals](review/10.md) · Same-step root removal may leave no final icon. Sharing a timing tag can inadvertently reset Pin. | Require command and event evidence. Budget explicit data for owned-aura removal and conditional spending. Never repurpose a bonus tag as a hidden side effect. |

## Where I disagree

**The melee change has the stronger fantasy. The caster change has the cleaner experiment.** Specialists 01, 03 and 05 saw value in a shared limb. The automatic held movement raised by 04 and 10 could give an expert both a real cast and the earliest available escape with one routine. A missed Lash can create an especially misleading result. I would test the actual Pin boundary ahead of either prototype.

**Public stock divides the panel.** Several proposals want crystals visible on the shoulders. The architecture review favours keeping the inventory private. Random refills on other targets make any displayed count stale at the very moment an opponent acts. Preserve public preparation, keep exact ammunition private initially, and ask which denied action another body cue would have changed.

**The most promising anime idea already exists in the rules.** A wounded player about to inherit an infection can be saved by a healthy player moving closer to the dying ally. An enemy who expects that sacrifice can switch pressure onto the volunteer. Both sides can know the rule. A future healer might erase the price, or teammates may be unable to see which infection will pass. Test this before inventing a dedicated interception system. [Creative sources and limits](independent/02.md)

## Implementation cost if the design survives

The source-level review in [10](independent/10.md) includes the relevant local WoW client functions and direct TrinityCore and AzerothCore links. They disagree on stack update order. They do not decide our rules.

- **Reuse** the shared step, authoritative commands, spell rows, auras, proc checks, serial recharge and launch spending. Preserve immediate intent, owner replay and separate remote interpolation. A contact sound or marker can describe a result and never authorise one.
- **Smallest new commitments** still require validated source, trigger, target, consumption condition, timing, removal reason and visibility. Check queued and immediate launches, failed requests, paid misses, simultaneous owners, last root ending, death and disappearance. No exceptions keyed to a class, spell, seat or pair of players.
- **Expensive foundations** include personalised persistent loadouts, resets and temporary effects at swaps, cross-ability stores, public inventory audiences, a second power, multi-party Clash ordering and predicted displacement. Decide which states survive, which viewers need deltas and how a newly visible opponent is reconstructed. Testability and exact replay are part of cost.
- **Capacity remains open.** Twelve-player direct snapshot arithmetic without travel gives 3,880 framed bytes per second per viewer before events and transport. It says nothing about worst-step CPU. Test many overlapping area effects, propagation, simultaneous deaths and visibility churn. Compare p99 and worst simulation time to 16.67 ms, allocations, queue growth, traffic and late cues. Replay the same ordered commands, rows, seed and schedules, comparing the first divergent state, event, recipient and picture.

No future capability described here is an implementation request.

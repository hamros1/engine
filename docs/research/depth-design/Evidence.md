# What we can already defend

[Start here](Proposal.md) · [Test programme](Experiments.md)

**Reading key.** *Live* means a rule in the frozen source. *Measured* refers to a previous recorded experiment. *Calculated* uses named assumptions. *Agreed* includes first-version designs that have not shipped. All alternatives, rankings and exchanges in this package are design hypotheses unless explicitly identified otherwise. Hampus retains every decision.

## Versions and provenance

Gameplay is merged main `d5a833d903f7ebc776af4190d3baa3b85e3eaa5e`. Compared with `e951ef1390669a9c4aa6d6ed45e15a5de7145e08`, only STATUS, ROADMAP and audit/movement-foundation changed. The [moving duel report](../duels-e951ef1/Review.md) and raw replay (external) therefore apply to the same tracked gameplay. [Earlier stationary study](../gameplay-depth/Review.md) used `5649513` without Lunges. [Impale control](../impale-control/Review.md) used an older movement build. Its filmed deadlines are examples to recheck, never guarantees on main. The [human session](../human-playtest-d5a833d/Facilitator.md) is a plan. The standard online clients connect to localhost and changing focus clears held inputs. Two independent simultaneous input stations on that host are a genuine prerequisite for the proposed human duels.

For source references use `git show d5a833d:<path>` from the engine repository. Start with `AGENTS.md`, `docs/STATUS.md`, `docs/ROADMAP.md`, `docs/DESIGN.md`, `GAMEPLAY.md`, `ARCHITECTURE.md`, `LOOK.md` and `docs/audit/living-weapon-numbers.md`. The current rows win over older examples. Rule files below are relative to `game/source/engine/game/`. Read the separate `codex/anime-research` work as `git show 1b98009:<path>`. Its roadmap and audits are proposals. In particular, audit 24 predates both usable Lunges.

| Research trail under docs/audit | What carries forward | What needs a new check |
|---|---|---|
| audit-22-anime-powers.md | A sacrifice changes who can be attacked next. | Transferring armour is a future healer idea. It has no ground in the two implemented kits. |
| audit-23-ninja-movement.md | Keep the launch direction meaningful. | Can a routine jump, Dash or wall exit erase the other player's positional win? |
| audit-24-living-weapon.md | Compare the third cut, a late infection and different paths from nine yards. | Repeat with both Lunges, manual routing, live control and counterplay. |
| audit-25-classes-and-talents.md | Define different punishable mistakes before growing the tree. | Test the full combination, especially movement plus immunity. |
| audit-26-combat-rhythm.md | Count damage before the next usable answer, including the queue. | Its eight-yard alignment is a calculation. No recorded frequency is known. |
| audit-27-biological-resources.md | A visible spent part can make future options legible. | Is a crystal actually scarce? Does reclaiming a tendril accidentally subsidise Lash? |

## Evidence that changes the design

1. **A strong fixed chase is useful.** [Moving results](../duels-e951ef1/evidence/Melee.csv), first confirmation set. Immediate Lunge, Bind and Lash responding to the bar produced 110 melee wins, 94 caster wins and 12 timeouts across 216 starts. Omitting Bind yielded 23 melee wins and 16 timeouts. Chasing with the same opener and skipping caster Beam yielded 108 timeouts. This tests scripted policies. Bind may compensate for a pursuer who cannot route around a pillar. It does not establish that Bind needs a nerf.
2. **Reading a commitment can outperform a clock.** [Matched results](../duels-e951ef1/evidence/Paired.csv). Against the best single Lash timer tested in each sample, bar response gained 45 one-sided wins and gave up 27 in the first, then gained 78 and gave up four in the second. Even choosing the best tested timer separately for each route after seeing the results gave 150/288 versus 199. The same generous comparison for the caster’s Lunge yielded 68/144 for the timers and 67 for the read. Recognising a fast drive can be too late to escape. Do not promise reactive retreat.
3. **Conditioning can reverse.** [Caster rematches](../duels-e951ef1/evidence/Rematches.csv). A lookup using precisely timed prior own cast bars picked a successful launch 310/384 times on delayed repeats. A fixed feint achieved 246. Switching Lash habit left the lookup at 174. Removing link calibration left it at 164 even on repeats. These are replay selections after a common probe, with no charge for losing the probe fight. Launch is distinct from hit, kill or a human recognising a habit.
4. **Both sides can misread something real.** [Selected moments](../duels-e951ef1/evidence/Moments.csv). At delayed lane tick 22 after simultaneous Lunges from nine yards, the melee picture implied 2.24 yd, server separation was 11.53. The Bind was refused. Continued pursuit regained reach at 182 with the caster against the wall at x = 21.6667, and a retried Bind landed at 198. No open-field guarantee. In a separate delayed exchange after Lash, 51 Energy was displayed versus 29 authoritative. Impale failed at 31. Five of five earned attempts failed per seat on that schedule and none on two others. This is a reason to separate feedback from tactics. The rate depends on the sample.
5. **Early armour can still be worthwhile.** [Harden control](../impale-control/Review.md). The delayed defender's first visual distinction between hold and instant spend was frame 283. The last useful key was 268. Large lights at 223 gave grounds to predict. Early Harden still absorbed 2,150 from other attacks when the thrust was held through expiry. A shield on a held threat is not automatically a mistake.

Fights used real rows. Moving results use a direct game step with approximated sight and reaction. Separate probes ran the clients and server, direct or with 100 ms each way and 2% simulated loss. Roles kept their link seeds across swaps in the moving study. Repeated paths, seats and schedules are correlated. The direct driver can check self state precisely, use six-tick steering and get stuck at the last seen location. Opponent choices change random draw order. These comparisons cannot establish ratings, human win rates or a long-term metagame.

## Four useful pieces of arithmetic

**The third cut.** Calculated from `data/classes/spells.txt`, `spell_effects.txt`, `powers.d`, `cast_.d` and `launch.d`. Start at 100. Land Rend at zero, Slash at one and two, with no other spending, misses or energy caps. At three seconds 50 remains. Slash now leaves 15. At four, Impale takes all 35, leaving no Lash until about 5.25. Its global ends at 5.5. Instead start the ordinary Impale at three. It lands around 4.5 with 45 left and both earlier stacks, provided reach and facing still hold. Its global ran during the cast. Lash cannot launch during that wind-up. The distinction between recovery at admission and cost at launch matters. Inserting a successful Bind costs another 25 and a global. Do not quote the same timeline for a rooted opener.

**A crystal price can be imaginary.** Calculated from `uses.d`, `step.d`, `data/classes/spell_procs.txt` and audit 27. Three shots from full at steps 0, 73 and 146 leave zero. A use returns at 180 before the next normal action opening at 219. A proposed one-use Pin is already affordable then. It can still deny the next shot. Test the lost follow-up and partial stores before assuming a price changes the opening. The same audit's illustrative seven casts cost 2,775 of 19,323 Mana before regeneration. Costs use base Mana. This arithmetic neither proves Mana is meaningful in a duel nor supports deleting it in sustained team play.

**Pin plus fast Beam.** Calculated from `cast_.d`, `step.d`, `data/classes/spells.txt` and `apps/studio/test/engine/apps/studio/test/{livingweapon,rhythm}.d`. Assuming an unrestricted first stun, full stacks, no delay from hits and identical tick origin, Pin occupies 120 ticks. Its effective global is 60. A fast Beam then takes 61 ticks, reaching tick 121. One nominal tick past stun gives no assurance that an unqueued reactive Lash can make it. Harden may work during stun if ready. [Earlier client study](../gameplay-depth/Review.md) found all 16 delayed launches on one schedule, versus interrupts directly. Check actual key admission and expiry order. Neither a visible cast nor an off-global button guarantees the player can answer it.

**Three casters.** Calculated using the ranges asserted in `apps/studio/test/engine/apps/studio/test/tooltips.d` and the [proposed alignment](independent/09.md). The lethal bound depends on two earlier hits per caster, one Shard and one Infest tick. Assume all attacks connect, no crits, no healing or pushback and perfect use of one Harden. The armour has to be active for enough of the damage to spend all 5,700.

| Damage to the same melee target | Low | High |
|---|---:|---:|
| Three earlier shots and three first ticks | 7,869 | 8,100 |
| Three ordinary Beams, three Bursts and three second ticks together | 28,218 | 30,156 |
| Full six-second sequence | 36,087 | 38,256 |
| Full sequence outside all Burst circles | 28,788 | 30,117 |

Protected health is 35,134. The low full sequence exceeds it by 953. Even the high sequence outside all circles leaves 5,017. The aligned final step alone cannot defeat full health plus unused Harden. A team changing victims late cannot carry over the first victim's damage. A runner escaping every circle could still have given up the point. No frequency is implied.

## External design checks

Riot distinguishes broad matchup weaknesses from decisions available during the fight in [Champion Counterplay](https://www.leagueoflegends.com/en-us/news/dev/quick-gameplay-thoughts-may-14/). Require both. A caster being weak up close does little for a defender denied every action. Riot’s [clarity discussion](https://www.leagueoflegends.com/en-us/news/dev/clarity-in-league/) also motivates reserving conspicuous cues for threats that change decisions. Blizzard’s [Dragonflight pre-expansion notes](https://news.blizzard.com/en-us/article/23814291/dragonflight-pre-expansion-update-notesnow-live) document an explicit reward for drawing an empty interrupt. Here the wasted Lash already surrenders Energy and cooldown. Adding immunity would need a separate reason. Each comparison needs its own test in our game.

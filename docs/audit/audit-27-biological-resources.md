# Audit 27 · What a Living Weapon has left to fight with

20 December 2026 · **Research only. No prototype, implementation, balance change, name or talent is approved.**
The [agreed first version](../DESIGN.md#the-first-class-the-living-weapon) still uses Energy and Mana.
The [experimental roadmap](../ROADMAP.md#living-weapon-resources) lists the strongest comparisons.
The examples below are calculations and proposed rematches. Nobody has played these variants.

**Design question.** Can a player see what the opponent has committed and force them to regret it?
Melee can put a tendril to work holding one opponent and then need it against another. A caster can
fire the last crystal that would have protected a teammate. Both opponents can provoke that choice.
Keep a mechanic only if the answer changes as the opponent learns.

## What the body tells the opponent

The [visual references](../REFERENCES.md) give the two specs different anatomy. Take the shoulder
projectiles and lower-back tendrils from the study of *Tokyo Ghoul*, the opening chest from *Guyver*
and the reshaping hand from *Parasyte*. *Attack on Titan* suggests looking for a cost to rebuilding
the body. The [Hunter × Hunter glossary](https://www.ntv.co.jp/hunterhunter/dictionary/index.html)
connects power to restrictions. Our proposed costs and interactions are our own. No show supplies
the game's rules, character designs or balance numbers.

| What the player sees | What they can reasonably infer | What they still have to judge |
|---|---|---|
| An extended tendril attached to a victim | This fighter is holding someone. | Whether the fighter will release them, and whether Lash can reach its target. |
| A blade grown into the three-stack shape | The next Impale can skip its wind-up. | Energy, cooldown, reach, target and whether the attacker will spend it. |
| A shoulder crystal breaks away, then grows back | A shot has been spent. A fully regrown crystal is available. | Whether Pin is off cooldown, the next target and whether the caster will hold ammunition. |
| The chest opens | Beam has begun. | Whether the caster will finish, cancel or get interrupted. |
| Plates close over the body | Harden is active. | How much it can still absorb. |

Keep the owner's exact resource display during comparisons. Test one visible cue at a time against
the existing presentation. Use the same gameplay camera, muted sound, partial cover, both sets and a
second enemy. Before the replay, ask what the opponent could do, what they actually did and which
decision the cue changed. Include three stacks with insufficient Energy and mature crystals with Pin
on cooldown. Reject a cue that promises a guaranteed attack, requires counting small details in a
crowd, obscures the hands or makes two players' effects hard to separate. Compare against the
[existing hand lights](audit-26-combat-rhythm.md) before adding another glow.

## Melee · Preserve the price of committing

Use the [current costs](../../data/classes/spells.txt) and [regeneration](../../game/source/engine/game/powers.d)
as the control. Energy already behaves like continuously regenerating tissue. The pool holds 100,
regenerates 20 per second with training and serves attacks and control. No extra pool is proposed.
Replacing it with separate recovery timers for every limb would remove the competition between
spending on damage and keeping enough for an interrupt.

Start full. Rend costs 40 at zero. Land Slash for 35 at one second and again at two. At three
seconds the fighter has two stacks and 100 − 40 − 35 − 35 + 60 = **50 Energy**. Assume contact,
no other spending, no misses and all relevant cooldowns ready.

| Choice at three seconds | Earliest result | Opportunity given up |
|---|---|---|
| Slash, then instant Impale | At four seconds the thrust leaves zero. Lash costs 25 and becomes affordable at 5.25. | A caster anticipating the spend can try to finish a quick Beam before Lash returns. |
| Ordinary Impale | At 4.5 seconds the thrust leaves 45 and both stacks. | Stay in reach and stationary. Lash has to wait until the wind-up ends or is cancelled. |
| Hold two stacks | Approach, threaten a third cut, change targets or draw Harden. | The target can leave reach, the bleed can expire and the stacks can run out. |

The [third-cut calculation](audit-24-living-weapon.md#hold-the-third-cut) includes latency and
damage delay. A full blade indicates a bonus. A fighter can still lack the Energy to use it.

### Can Lash redirect a tendril?

Compare three **mutually exclusive** versions. Keep the existing cooldowns and root rules.

| Version | While your Bind holds someone |
|---|---|
| Current game | Lash costs another 25 and leaves Bind intact. |
| [Earlier retrieval idea](audit-24-living-weapon.md#other-living-weapon-alternatives) | Lash is unavailable until release. A legal Slash on the bound victim retrieves the tendril. |
| New redirection idea | A legal Lash launch releases your Bind and uses the 25 already spent on it. Slash leaves the grip intact. |

In the new idea, Bind spends 25 up front and normal regeneration continues. There is no second
charge, credit to the pool or reduction of maximum Energy. Lash still needs its own cooldown,
facing, sight and melee range to the intended interrupt target. It can strike a different enemy.
Only the owner's grip is released. A refused input spends nothing. Once Lash launches the grip
is gone even if the victim cancelled the cast or Lash misses. If Bind has already ended, Lash
costs its usual 25. Natural expiry, removal or a dead victim give no refund. The proposed Lunge
would use a separate appendage. No automatic release on ordinary attacks in this version.

**The uncomfortable result.** From the same 50 Energy at three seconds, Bind leaves 25. At four
seconds Slash leaves 10. Under today's rules the fighter must wait another 0.75 seconds to afford
Lash. Redirection would let them Lash immediately by freeing the victim. It can actually make
the interrupt *easier*. Compare releasing the grip at the ordinary Lash cost as a separate control
if the saving appears to decide the fight. Never stack retrieval and redirection.

**Rematches.** Bind a caster in reach. Have them complete Beam, then fake it and run when the
tendril breaks. Try keeping the grip and spending Harden, or planting for Impale while the caster
can still cast. Reverse the order with Lash first and Bind during Lash's cooldown. Later, root
one enemy while a different enemy threatens a teammate within Lash range. Can the rooted player
force a rescue by moving as soon as the grip breaks? Try two allies binding different victims.

**Drop redirection** if Lash first routinely avoids the dilemma, free Lash makes Bind the default
opener, the grip nearly always has negligible time left when redirected, or players cannot tell
whose root they sacrificed. If a partner always supplies the interrupt, check whether the pair
actually gave up a useful alternative. Keeping both current buttons independent is a valid result.

## Caster · What is the last crystal worth?

### Does Mana affect a decision?

The [two-set tests](../../apps/studio/test/engine/apps/studio/test/livingweapon.d) give the caster
19,323 Mana. Costs use 3,268 **base** Mana. Infest, three Shards, Beam, Burst and Pin cost
457 + 3 × 196 + 620 + 228 + 882 = **2,775**, about **14.4%** of the full pool before regeneration.
This is a cost illustration, without a prescribed rotation. It cannot establish that Mana is redundant.

Compare today's caster with only its Mana cost removed. Keep charge recovery, Infest rolls, the
three-hit bonus, damage, movement and cooldowns fixed. Record actual refusals **and** actions
players chose to save for later. Repeat a short duel and prolonged pressure with opportunities
to retreat. When supported, add healing, multiple infections and successive fights on an objective.
Reject removal if conservation, forcing a retreat or exhausting the caster gives either side a useful
choice that disappears, or sustained pressure becomes unanswerable. A quick duel alone cannot settle it.
Keep the Rogue and Mage reference rows intact.

### Would paying for Pin change the chase?

Compare today's independent Pin with a cost of **one** or **two** stored Shards, ours. Keep the
same stun, cooldown, range and other costs. Use the current three-crystal store and its single
[sequential recovery timer](../../game/source/engine/game/uses.d). A spent crystal leaves the
shoulder at launch. Spending again while recovery runs leaves the next maturity time unchanged.
No automatic firing, fallback spell or extra button. Test the existing stun separately from
[delayed Pin](../ROADMAP.md#living-weapon-duel).

**A one-crystal cost can disappear.** Start full with Pin ready and fire Shards at the first
opportunity. At 60 ticks per second these [spell timings](audit-26-combat-rhythm.md#six-seconds-at-eight-yards)
give 73 ticks between shots. Assume no extra restoration, control, delay or other global cooldowns.
[Recharge runs before commands](../../game/source/engine/game/step.d).

| Tick | Seconds | Action or decision | Mature crystals |
|---:|---:|---|---:|
| 0 | 0.00 | First Shard starts regrowth | 2 |
| 73 | 1.22 | Second Shard | 1 |
| 146 | 2.43 | Third Shard | 0 |
| 180 | 3.00 | First crystal regrows | 1 |
| 219 | 3.65 | First legal Pin after all three shots, if independent or priced at one | 1 before spending |
| 360 | 6.00 | Second crystal regrows if the caster waited | 2 before spending |

The one-crystal variant can delay the **next shot**, even though Pin fires on time. Two crystals
delay Pin itself by **141 ticks, or 2.35 seconds** in this sequence. A player who stops after
the first shot can Pin at tick 73. A player who stops after two can Pin at 180 for two crystals.
These are earliest legal launches, with no promise that an earlier key press will queue.
The three-hit Beam bonus requires successful contact on the caster's own Infest. Crystal spending
alone never proves that the bonus was earned.

**Rematches.** From two mature crystals, let melee feint an approach and then rush for real.
Compare saving Pin, shooting and retreating behind Burst, and planting for Beam with Pin in reserve.
Repeat beside a pillar and on open ground. Later, put an ally in danger when the caster has two
crystals and two stacks. Does Pin save the ally, or does the third shot earn a faster finish?
Try forcing the caster to waste Pin before a teammate enters.

**Drop the price** if the added cost changes neither player's next choice, saving two is always
correct, the caster routinely stops attacking to wait, or spending the last shot removes every
credible response. Keep ordinary Beam, Burst and Harden independent of crystals in this comparison.
The [paid moving Beam opening](audit-24-living-weapon.md#a-moving-opening) competes for the same
stock and belongs in a separate test.

### Can the opponent trust an empty shoulder?

Today's [Infest roll](../../data/classes/spell_procs.txt) gives a 10% chance per tick of restoring
a Shard. Over six independent rolls the chance of at least one success is 1 − 0.9⁶ ≈ **46.9%**.
That is different from gaining a usable shot. Restoration can hit a full store. An extra use
preserves a running recharge unless it fills the store. A visible empty shoulder describes the
present, and a nearly mature crystal can still defeat a late approach.

Compare the current roll with natural regrowth alone, leaving Pin, Mana and the Beam bonus unchanged.
Separate full-store waste, genuine rescue, natural maturity and an opponent reacting to a late cue.
Repeat with several infected enemies and a death transfer. Reject removing the roll if it produces
forced waiting, kills useful target changes or turns each exchange into the same timed volley
without improving the opponent's ability to judge an approach.

Two alternatives stay on paper. A guaranteed crystal at the end of an 18-second infection may
arrive too late in a duel and reward spreading infections indiscriminately. Consuming one's own
infection on reapplication for a crystal could reward sacrificing future damage, but a repeatable
refund or a single optimal refresh time would defeat the idea. Neither has a selected rule.

## Limits and talent questions

Keep health readable, Harden available under its usual rules even when depleted, and ordinary
movement independent of attack resources. Attacking should expose a weakness while leaving a
way to retreat or defend. [Planned Strain](../DESIGN.md#the-first-class-the-living-weapon) already
serves the long transformation cycle. Separate limb health, hunger, a second stamina meter and
damage-fed ammunition would add upkeep or make the winning side harder to stop.

These are possible **alternative** talent trade-offs only if the underlying choice survives.
The [agreed talent pairs](../DESIGN.md#the-first-class-the-living-weapon) remain unchanged.

| Question | Alternative directions | Reason to discard both |
|---|---|---|
| What survives a redirected grip? | Spend extra material to preserve some restraint, or release fully and recover material faster. | Either preserves every advantage of independent buttons. |
| Which thrust do you prepare? | Recover material on a landed wind-up, or pay extra for longer instant reach. | One version always wins or removes the opponent's spacing answer. |
| How do you protect a Beam opening? | Pay a crystal for limited movement, or plant and keep ammunition for control. | One choice covers both pressure and pursuit without sacrifice. |
| What kind of Pin do you save? | Cheaper, weaker control or stronger control at a higher crystal cost. | A single price always wins, or a full stun guarantees an unanswered follow-up. |

## How to decide

Use the [rematch protocol](audit-24-living-weapon.md#rematch-protocol). Establish the current
game first. Compare each variant independently against that control, swap roles and repeat directly
and with 100 ms each way and 2% simulated loss. Keep both views, press times, server outcomes,
resources before and after each spend, time forced idle, damage and ground conceded. Separate
misses, control, range, cooldowns and network refusals from genuine resource shortages.

Ask each player what they expected and why they changed their next action before revealing the
opponent's resources. Look for an informed opponent reversing a result, then a counter to that
answer. A better damage total, a prettier silhouette or a harder rotation alone cannot pass.
Check target switches and allies as soon as team play supports them. Passing a comparison gives
the user evidence for a decision. It grants no permission to build or ship the proposal.

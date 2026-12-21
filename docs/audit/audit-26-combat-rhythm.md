# Audit 26 · How anime fights build tension

20 December 2026 · **Research only. No proposal here is approved for prototyping or implementation.**
The [agreed design](../DESIGN.md#decided) and [Living Weapon rules](living-weapon-numbers.md) still govern the game.
The [roadmap](../ROADMAP.md#combat-rhythm-and-impact) lists the strongest comparisons and reasons to drop them.
The five scene studies contain spoilers.

**Review judgement.** The fastest moment should pay off a threat both players have been worrying about.
Keep movement responsive and let a player threaten an attack without spending it. Before changing the global
cooldown (GCD), see whether opponents can tell when a fighter is ready, when they commit and what the hit
actually did. Hold damage steady. The [eight-yard example](#six-seconds-at-eight-yards) shows why. An ordinary
Beam can concentrate about a third of a health bar on one tick. A fast Beam can buy another second to move.
The interesting question is whether two people can spot the choice and reverse the result in a rematch.

**Evidence.** The timing review used the movement branch at `943c940`. Code links below point to the corresponding
files in this tree. The movement branch also has changes to cast admission. The eight-yard exchange and melee
sequences are hand calculations, distinct from the recorded movement trials and stationary simulations.
All proposed timings and test windows are ours. No new tuning value is selected.

## Anime makes the second exchange mean more than the first

In a discussion of *Lazarus*, director Shinichirō Watanabe describes his interest in the instant stillness
becomes movement. He talks about building up to a blow and what goes missing when every hit gets the same
emphasis. Fight choreographer Kōji Kawamoto tests rhythm with music and in silence. His team performs a
continuous sequence at speed before it gets cut up. **Make the fight work in one uninterrupted shot, from behind
the player, with the music off.** A montage can hide an awkward turn, a dead pause or a strike whose target makes
no sense. Our camera stays with the person making the decision. ([Aniplex’s Japanese event
report](https://www.aniplex.co.jp/lineup/lazarus/news/detail/?id=67592))

**Rock Lee against Gaara, *Naruto*.** First the sand gets in the way. We learn to expect it. Lee drops the
weights and gets past it. Contact reveals another problem, the armour. The price of pushing even further
ultimately matters more than the speed itself. The first failed attack is the useful part. It teaches the
audience precisely what to watch for when the impossible finally happens. A strike caught by Harden deserves a
visible, satisfying outcome of its own. On the next pass, let us see the plate break. Keep the defence visible
from the outset. A secret second health bar would punish the player who read the first exchange correctly.
([Official anime retrospective](https://naruto-official.com/en/news/01_1282), [Lee
retrospective](https://naruto-official.com/en/news/01_1652))

**Shikamaru against Temari, *Naruto*.** She understands the reach of his shadow. He gets an angle using the
arena, including a hole left from another fight. He catches her and still concedes with too little chakra left.
The quiet exchanges carry the danger. Every delay has a price. In our duel, circling a pillar can restore Energy,
let Rend expire and give up the line to a teammate, all at once. If both sides can hide until their ideal
sequence returns without losing anything, cut the incentive to wait. If neither has a reason to hesitate, we have
lost the trap. ([Official Shikamaru retrospective](https://naruto-official.com/en/news/01_1910))

**Spike against Asimov, *Cowboy Bebop*.** The café fight makes a chemically enhanced opponent vulnerable through
distance. Spike provokes the close attacks, avoids fists and makes use of his longer kicks. The game equivalent
is a half-step beyond a blade’s reach as the fighter commits, followed by immediate re-entry. That only works
where the rules still check reach. Showing a last-second dodge after a targeted hit has resolved will teach
players to distrust the animation. ([Sequence
analysis](https://www.slashfilm.com/1617354/best-cowboy-bebop-fight-scenes-ranked/), [animator Yutaka Nakamura on
the café scene](https://www.style.fm/log/01_talk/n_yutaka02.html))

**Frieren and Fern against the replica, *Frieren* episodes 25–26.** Fern exposes a lapse in mana detection when
Frieren defends. The pair exploit it against the replica. Even their successful opening leaves Fern vulnerable to
a violent counter. This is how I want a caster fight to feel. One player forces attention, the second exploits
the angle, and the exposed shooter suddenly needs help. A useful support play might be buying that shooter a path
home. Literal blindness, a hidden instant kill and a compulsory rescue cinematic would all undermine the lesson.
([ABEMA on the opening](https://times.abema.tv/articles/-/10116336?page=1), [official episode
26](https://frieren-anime.jp/story/1st/ep26/), [ABEMA on the
counter](https://times.abema.tv/articles/-/10117692?page=1))

**Todo and Yuji against Mahito, *Jujutsu Kaisen* episode 45.** A real exchange teaches Mahito to respect the
threat. Later the gesture alone buys Yuji an opening. The opponent supplies the deception. Give the Living Weapon
a readable, primed forearm blade. Let the player approach, watch the enemy armour close and withhold Impale. The
attacker has spent time and risks losing range or the bonus. A fake cast bar or randomly generated false release
would let the interface do the trick for them. ([Official Shibuya
timeline](https://jujutsukaisen.jp/shibuyaincidentnow/timetable.php), [episode analysis of the
feint](https://doublesama.com/jujutsu-kaisen-season-2-episode-45/))

These are readings of the scenes and production interviews. They offer no defensible way to turn an editor’s cut
length into a cooldown. Their strongest common lesson is that the audience knows enough to make a prediction
*before* the surprise.

## The recipient sells the hit, and the hands tell us what comes next

Nakamura describes studying the actors receiving blows in Hong Kong films and period dramas. He also talks about
silhouettes, hair and cloth carrying motion. The Living Weapon has something better suited to its anatomy than a
trailing scarf. Its tendrils can show momentum, draw inward as the torso coils and arrive a fraction behind the
shoulder on release. The temporary sword grip is a poor guide to that movement. Test it beside the intended low
stance and forearm blades. ([Nakamura interview](https://www.style.fm/log/01_talk/n_yutaka02.html), [weapon
plan](../ROADMAP.md#weapon-silhouettes-and-movement))

The current stand-ins hide useful differences. Slash, Rend and Lash share a one-handed attack. Shard, Infest, Pin
and the Beam release share another pose. Beam and Impale already have an 80 ms animation pause and 150 ms of
shake. Turning up the shake would leave seven abilities sharing two gestures. **The first question is whether a
different gesture changes the opponent’s decision.** ([Motion assignments](../../data/classes/spell_motions.txt),
[impact settings](../../data/classes/visual_kits.txt))

| Proposed direction | Attacker at gameplay distance | What the recipient should reveal |
|---|---|---|
| Slash and Rend | Slash snaps across and folds back. Rend hooks inward and tears free. | A short shoulder response for pressure. A distinct lingering wound when the bleed sticks. |
| Lash | A short interception across the attack line. Leave the feet moving. | The opposing chest snaps shut and its rising note cuts off **only on a successful interruption**. |
| Impale | The ready blade stays compact and visible. A normal wind-up draws back the whole shoulder. An earned instant extends directly into the thrust. | A plate catches the blow, breaks, or the shoulder yields. Never show a stun or displacement the rules did not give. |
| Shard and Infest | A shoulder crystal breaks away in the direction of travel. Infest gets a small inward closing gesture. | Distinguish a passing projectile from a persistent infection, even with colour removed. |
| Beam | Feet settle, shoulder crystals align, the chest opens. Keep the release short and directional. | A clean hit, an absorbed hit and a cast that never launched need different endings. Let the player move the moment the rules permit. |

The danger is confusing *primed*, *committed* and *already hit*. Three stacks only indicate that the next
Impale can skip the wind-up. The player might still lack Energy, range or a ready cooldown. An instant
Impale’s warning belongs in the
preceding stack buildup and the attacker’s approach. In the repeated-press test under delay its visual contact
was on frame 13 for the owner and 18 for the observer. Those frames do not grant time to defend against an
already resolved hit. A miss could leave the blade folding awkwardly inward. That little piece of acting should
give way instantly to the next legal move. ([Prediction test](../STATUS.md), [contact and
confirmation](audit-11-feel.md))

*Fire Force* photography director Yōsuke Motoki talks about differentiating kinds of fire by shape and texture,
and selling contact through air, dust or spray. Sound designer Yasumasa Koyama describes how continuous battle
effects obscured drama in *The Magnificent Kotobuki*, and how briefly holding sound back can strengthen an
explosion. Give Beam a narrowing tone and a brief dip in its own sound before release. Leave a second enemy’s
footsteps and cast audible. In a crowd, quiet routine friendly hits first. Keep the floor, escape route and enemy
hands visible. Save the full-screen flourish for a fight that is already decided. ([Fire Force staff
interview](https://fireforce-anime.jp/season2/special/relay_interview06.php), [Koyama and Yamaguchi
interview](https://animeanime.jp/article/2020/09/18/56363.html), [Riot on visual
clarity](https://www.leagueoflegends.com/en-us/news/dev/clarity-in-league/))

## Six seconds at eight yards

**Calculated exchange, awaiting replay.** The caster infects the melee. Two crystals land. A third is available.
The defender has learned that the third crystal means a quick Beam. This time the caster stops shooting. That
small silence is the beginning of the attack.

Assume eight yards on level, open ground, both facing correctly, full resources at the start, no other attacks or
cast delays, clean noncritical hits, and enough health to survive. The
[clock](../../core/source/engine/core/time.d) runs at 60 ticks per second. Tick zero is the first Infest launch.
A Shard crosses eight yards in 13 ticks, rounding 8 × 60 / 38 up. With this build, Infest, Shard and Beam each
trigger a 73-tick global cooldown. It begins when a cast starts, so a long wind-up can use it all up before
release. A follow-up can enter the queue in the last 24 ticks. These timings come from the [spell
definitions](../../data/classes/spells.txt), [timing and queue rules](../../game/source/engine/game/cast_.d),
[queue window](../../data/tuning/tuning.txt) and [flight calculation](../../game/source/engine/game/launch.d).

| Server time from Infest | Hold the third Shard | Fire the third Shard |
|---|---|---|
| 0–3.00 s | Infest at tick 0. Shards at 73 and 146 land at 86 and 159. Infest ticks at 180. | Same opening. |
| 3.65 s · 219 | Keep two stacks. Choose an angle. | Shoot. Hit at 232 earns fast Beam. |
| 3.97 s · 238 | Plant for ordinary Beam, 122 ticks. | Still free to move. |
| 4.98 s · 299 | Remain exposed. | Plant for fast Beam, 61 ticks. |
| 5.63 s · 338 | Queue Burst, 22 ticks before release. | Can queue later, for example at 352. |
| **6.00 s · 360** | **Beam, Burst and the second Infest tick. 9,406–10,052 damage.** | **Beam and the Infest tick. 6,973–7,339 damage.** |
| 6.20 s · 372 | Two stacks remain. A qualifying third hit could reset Beam. | Earliest Burst, another 2,433–2,713 if still in range. |

Beam deals 5,808–6,174, Burst 2,433–2,713 and each Infest tick 1,165. Adding the three gives 9,406–10,052 against
29,434 health. The six-second figures exclude the earlier shots and first infection tick. The fast route deals
another 1,458–1,535 earlier and buys **61 ticks of mobility**. The slow route puts **32.0–34.2% of full melee
health** on one server step. Both reward preparation. Either can be better. This exact alignment is a stress case
to reproduce, and the extra Shard makes it an unequal comparison of total damage. ([Damage
ranges](../../apps/studio/test/engine/apps/studio/test/tooltips.d), [health and periodic
damage](../../apps/studio/test/engine/apps/studio/test/livingweapon.d), [stack and reset
rules](living-weapon-numbers.md))

**Stay.** Against the slow route, fresh Harden absorbs 5,700, leaving 3,706–4,352. The defender keeps the ground
but spends a 30-second defence and takes the slow. A caster who sees the plates close can reconsider whether to
spend Burst. The defender cannot see the private queue.

**Leave.** If the server moves the defender directly away for ticks 340 through 360, running adds 2.45 yards.
Backpedalling adds just 1.575. The runner clears Burst’s ten-yard circle. The backpedaller is still inside. With
fresh Harden, the runner takes only **1,273–1,639** from Beam and the tick, while a queued Burst wastes its
cooldown. A retreat concedes ground. Try it again with a point about to change hands. ([Movement
speeds](../../data/baseline/movement.txt), [circle test](../../game/source/engine/game/launch.d))

**Rush in.** Start running toward the caster at 314. After 26 steps the gap is just under five yards. A
successful Lash at 340 stops Beam and locks Arcane for five seconds. Stopping Beam ends its global cooldown
and leaves the queue intact. Burst is Nature, so the school lock allows it through. With
Burst already queued at 338, the interrupt can free it to fire **on 340**, slowing the approaching melee. With no
Harden, Burst and the infection together then deal 3,598–3,878 over one third of a second. Infest still ticks at
360. The defender denies the biggest hit but gives the caster room to escape. In the rematch, threaten the rush
and turn away earlier. The caster can hold Burst or choose a travelling Shard. The timing is a prediction, and a
real player has to send the inputs before those server steps. ([Command
order](../../game/source/engine/game/step.d), [interrupt](../../game/source/engine/game/effects.d), [school
check](../../game/source/engine/game/cast_.d))

**Melee has its own reason to break the rhythm.** Start at 100 Energy, gain 20 per second, land Rend at zero,
then Slash at one and two seconds. At three, choose. Another Slash followed by instant Impale at four leaves zero
Energy. It takes 1.25 seconds to afford Lash. Starting ordinary Impale at three instead lands at 4.5 with 45
Energy left and two stacks retained. The slower route can Lash immediately afterward, but gives up movement and
the opportunity to interrupt during its own wind-up. The instant route can chase a fleeing opponent and still
owes its 1.5-second global cooldown after firing. **The third Slash should be a question.** If opponents never
exploit the difference, the extra arithmetic adds little. ([Costs and cooldowns](../../data/classes/spells.txt),
[regeneration](../../game/source/engine/game/powers.d), [training](../../data/classes/spell_effects.txt),
[instant Impale test](../../apps/studio/test/engine/apps/studio/test/rhythm.d))

The Energy example assumes uninterrupted regeneration, successful hits and no earlier defensive spend. The
standard opening leaves exactly 35 Energy for the instant thrust at four seconds. Under the same conditions a
player would need to save Energy earlier to thrust sooner. See [the earlier melee
calculation](audit-24-living-weapon.md#hold-the-third-cut).

## Offensive recovery and casting

**First comparison.** Keep today’s one second for Slash and Rend, roughly 1.22 seconds between most caster
attacks and 1.5 seconds for Impale. Keep movement responsive. Rework the visual rhythm of those same inputs. A
change of guard, a snap and a recoil can all happen during one action. Each needs one unmistakable contact. If
the character returns to a neutral pose while the player is still forbidden to attack, ask what they wanted to do
during that gap. Distinguish an unavailable button from having nothing useful to decide. ([Current
actions](../../data/classes/spells.txt), [haste
test](../../apps/studio/test/engine/apps/studio/test/livingweapon.d))

**The case for removing the global cooldown** is freedom to answer an opening immediately. The cost in a
target-locked game is that three stored Shards could leave together if nothing else separates launches. That
turns a mobile exchange into a test of who empties their buttons in one batch. If animation length becomes the
only limit, changing a character’s rig can change combat. Give the rules explicit control over recovery. Keep
Harden and Lash as exceptions with visible constraints. Today they can bypass the global cooldown, yet neither
fires immediately during the user’s own active cast. Harden works even while stunned. That distinction is worth
teaching. ([Ability admission](../../game/source/engine/game/cast_.d), [stored shots and
Harden](../../data/classes/spells.txt))

**Borrow time from the next exchange.** In a paper comparison, allow a fighter who has earned instant Impale to
cut short the tail of the third Slash’s recovery. Whatever time they take comes back after the thrust. No
chaining the advance, no cheaper attacks, no change to the next ordinary attack’s earliest time. Show the early
opening and the extended recovery on the blade. Keep ordinary movement and defence rules. This gives a pursuer a
chance to catch someone leaving reach and a reason to regret it if the target stays to fight. The standard
low-Energy opener above cannot even pay for an early thrust. Test a fighter who deliberately saved Energy first.

There is a serious flaw. If the next attack arrives at the same time and the opponent can never profit from
earlier spending, early release becomes mandatory. Put a fresh Harden across the early finish, let an ally switch
targets, and test the cost of the missing Energy for Lash. **Drop the experiment if the early press wins every
version.** Compare it against the simpler alternative of shorter light recovery and longer heavy recovery, with
the same total for a pair. That variant also speeds up repeated light attacks, so test those separately. A
cleaner answer may be to leave the timing alone.

There is precedent for making speed an economic choice. In *Guilty Gear Strive* a counter-hit conversion can
spend half the resource used for an emergency escape. In *Shinobi Striker* a successful shuriken can lead into an
optional pursuit. The same developers documented an instructive failure when attacks that sealed Substitution
combined into inescapable strings. Their revision preserved an available escape and denied accelerated recharge
instead. I would borrow the **choice to pursue** and reject guaranteed sequences that disable their own answer.
([Guilty Gear systems](https://www.guiltygear.com/ggst/en/battle/systems/), [Shinobi Striker developer
letter](https://naruto-official.com/en/news/01_1871))

**Separate the cast time from the earliest follow-up.** A shorter wind-up exposes the caster for less time. It
can still leave the same delay before the next attack. The [FFXIV PvP Black
Mage](https://na.finalfantasyxiv.com/jobguide/blackmage/) pairs a cast and an instant with the same listed
recast. In the Beam example, changing only the wind-up already changes how tightly damage can arrive. Test the
time to the next legal move as well as time to contact.

**Casting while moving.** Keep mobile probes, including Shard. Keep stationary Beam as the baseline. Compare a
moving opening followed by a clearly planted finish at the same total duration. A moving player who fails to
plant loses the cast. This comparison isolates movement permission. Test the [Shard cost and optional
hold](audit-24-living-weapon.md#a-moving-opening) separately. Neither alternative replaces the [agreed
talent](../DESIGN.md#the-first-class-the-living-weapon). Keep the risk of Lash through the charge and the sight
check at release. Test fast Beam independently with its full finishing warning preserved, even if that leaves
little mobile opening. Reject free kiting if moving is always superior. The *Battlerite* designers found that
slowing both sides during routine shooting made it difficult to miss and left the weaker fighter little reason to
engage. *FFXIV* PvP’s Machinist can walk through Blast Charge, whose cast and recast have different durations.
These are useful alternatives to treating every cast alike. ([Battlerite
experiment](https://blog.stunlock.com/zh/dev-blog-004/), [Machinist PvP
actions](https://na.finalfantasyxiv.com/jobguide/machinist/))

## Burst and the last useful defence

**A warning is useful only while an answer can still arrive.** With 100 ms transit each way, a distinct cue
beginning 300 ms before the server deadline leaves at most 100 ms for everything else, including drawing,
recognition, choice and input processing. The final 100 ms darkening of Beam is punctuation. The 200 ms between
fast Beam and Burst offers no dependable fresh reaction on that link. In a full two-second Pin, fast Beam can
start at tick 60 and finish at 121. One nominal tick after stun expiry is an anticipation test. An available
Harden during the stun matters far more. No universal human reaction threshold follows from this arithmetic.
([Beam cue](../../data/classes/kit_effects.txt), [Pin calculation](audit-24-living-weapon.md), [For Honor’s
analysis of effective response
windows](https://www.ubisoft.com/en-au/game/for-honor/news-updates/9OPowoU28h2YRO8zSvw5z))

Before shortening any cast, separate an unresponsive game from a slow one. In selected delayed trials the median
server start of stationary Beam was seven ticks after the key, the opponent’s bar state available at thirteen.
Five false bars in the live delayed sweeps lasted 235–383 ms. All 48 controlled presses immediately after
releasing forward, before the next movement sample, failed locally. These are selected boundary cases. A faster
animation cannot rescue a request the client never sent. The [earlier
investigation](movement-investigation.md#2-beam-refused-after-a-visible-landing) explains why movement and
casting can disagree. The follow-up figures below come from the separate Change 4 investigation on the movement
branch.

| Recorded evidence at `943c940` | What it establishes | What it cannot establish |
|---|---|---|
| 29 live Beam requests in the two landing sweeps | Ten started. Of 19 early refusals, eleven had no local bar and eight showed a false one. Three lasted 19–37 ms direct and five 235–383 ms with delay. The opponent saw none of the eight. | Draw timestamps exclude monitor latency. The original uninstrumented recording remains unexplained. |
| 528 controlled cases across both sets, two connections, eleven scenarios and twelve offsets | Per set, eleven of twelve delayed first-ground presses failed even though spell and movement sample reached the same server tick. The 48 unsampled releases had no request to time. | The offsets share deterministic schedules. These selected cases cannot establish a population failure rate. The trials measure state available for display. |

The source records were `change-4/Controlled-528.csv`, `Live-29.csv` and `Timing-summary.csv` from the external
movement investigation. They are outside the repository. No cross-step waiting policy was tested. Keep the
network question separate from the artistic timing of the charge.

**Keep damage unchanged for the comparison.** In 100 stationary simulations per case, median kills took 11.533
seconds for melee and 13.683 for caster. The worst five seconds across the runs took **72.2% and 69.4%** of their
respective victims’ health. Those extremes include normal swings and random outcomes. They describe neither
typical duels nor a single prepared burst. They do show why the aspiration of a fifth to a third of a bar per
answerable burst cannot be inferred from individual spell values. ([Simulation method and
results](living-weapon-numbers.md), [design goals](../DESIGN.md#decided))

On a six-player team, three independent hits worth a third each can erase a full bar. Test two converging
attackers first, then three, then a late switch onto the person who never saw the buildup. Record health lost
over 250 ms, one second and five seconds, plus **health lost between meaningful defensive opportunities**. Count
shots in flight, ticks, stuns, school locks and available ally interventions. Ask whether escaping would cost the
point. The [League of Legends durability
review](https://www.leagueoflegends.com/en-gb/news/dev/quick-gameplay-thoughts-5-6/) describes how fast deaths
can obscure their cause. In *FFXIV* PvP, aggregate damage could kill through appropriate Guard, and a shared
survival adjustment affected jobs unevenly. Test concentrated fire before prescribing a universal shield or
escape. ([PvP balance commentary](https://na.finalfantasyxiv.com/jobguide/pvp/), [team
research](audit-25-classes-and-talents.md))

## What a rematch should reveal

The first playtest I want is a rematch where the defender has already seen the trick. Run the eight-yard opening
without telling them which Beam is coming. Change one thing at a time, starting with the presence of a corner.
Swap sides. Repeat directly and under delay. Before showing the replay, ask each player when they knew, what they
gave up and what they would do differently. Compare free play with the strongest simple routine they found in
practice. A counter that only works on a paused video fails. A player who correctly predicts the finish and still
cannot affect it deserves an earlier opportunity.

Imagine the third attempt. The caster stops after two crystals. The melee starts forward, turns out of the
circle, then sees the caster has held Burst this time. Both are still moving. **For a second, neither fires.** If
the players know why, the fight has earned its silence.

## Limits of this research

The scene readings draw on linked production accounts, episode summaries and criticism. No frame-by-frame anime
timing was used to set a rule. The game sources document specific versions and do not establish an ideal reaction
time or cooldown. No human duel, team focus-fire test, new pose, moving cast or alternative recovery was tried
for this audit. Reproduce the calculated exchanges on the server before treating them as tactics. Vary timing
around the exact alignment, then let both players adapt. No healer throughput or team damage cap is inferred.

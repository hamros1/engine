# Make the opponent break your rotation

> [Research guide](../guide.md) · Historical study. See [current rules](../../STATUS.md) before using any example. Proposals need a separate decision.

**Keep the satisfying combos. Make the opponent decide when they become mistakes.** Right now a Living Weapon player can earn an instant Impale, land it perfectly and give away the only window in which a point-blank Beam can beat Lash. A caster can win a different exchange by letting the last tick of Infest happen instead of securing a reset. Those are promising decisions, with one serious caveat. Some of the margins are so small that players have to anticipate the play from earlier cues. I would test whether people can do that before adding more ways to ignore an interrupt, recover a miss or chase a retreat. For all ten specs, the reward I want is the next good opportunity, with enough room for the opponent to earn it back.

## The two playable specs already have reasons to hesitate

A good opening should work against someone who lets it happen. Then a practiced defender should punish it. The attacker should be able to exploit that defense, and **the original opening should become dangerous again** when the defender adjusts. The trick is giving both players evidence. David Sirlin uses a small hand of cards to make blocking more attractive and therefore more predictable. In a competitive WoW example, Trill describes switching to the healer to draw out a defensive trinket, creating a later opening when the trinket and Blind are out of sync. The first attack can succeed even when its target survives ([Sirlin on move value](https://www.sirlin.net/articles/designing-yomi), [Blizzard's Arena interviews](https://worldofwarcraft.blizzard.com/en-us/news/21952450/midgame-moves-is-time-on-your-side)).

Only **Living Weapon melee and caster** are playable among these ten. The timings below are calculations from checkout `73b06c6`, not results of a human playtest. Common Dash, Lunge, selectable talents and the full team game are still ahead. All revisions and the eight other kits below are untested design proposals. I would keep the three publicly visible choices of two talents each. A choice earns its place if the opposing player changes how they fight when they see it ([design decisions](../../../docs/DESIGN.md#decided), [current build](../../../docs/STATUS.md#playing-the-living-weapon), [review order](../../../docs/ROADMAP.md#continue-here)).

### Living Weapon melee can spend its interrupt on a perfect hit

**Weakness.** Losing contact costs the finish. Staying close only threatens a caster while you can pay for Lash. The obvious routine is Rend, three Slashes, then instant Impale the moment it lights up. At three yards, start on 100 Energy with fresh cooldowns, continuous facing, every builder landing and no other spending. Rend costs 40, each Slash and Impale cost 35, and regeneration supplies 20 per second. Lash ignores the global cooldown but costs 25 ([spell costs](../../../data/classes/spells.txt), [training](../../../data/classes/spell_effects.txt), [regeneration](../../../game/source/engine/game/powers.d)).

| Time from Rend | Melee action | Energy after the action | What the caster can infer |
|---|---|---|---|
| 0 s | Rend | 60 | Attacks begin |
| 1, 2, 3 s | Slash each second | 45, 30, 15 | Three successful cuts light both hands |
| 4 s | Spend 35 on instant Impale | 0 | Lash is unaffordable for 1.25 s |
| 4 s, alternate line | Hold the thrust | 35 | Lash is already affordable |
| 5.25 s, after holding | Spend 35 on Impale | 25 | Lash remains available if in reach |

**The counter.** Assume the caster lives, has fast Beam ready and can stand still. One way to prepare is Infest two seconds before Rend, then launch three Shards at ticks −47, 26 and 99 relative to Rend, all hitting. Now count from the instant Impale. The server runs at 60 ticks per second. Start Beam at +6 and it finishes at **+67**. Lash first becomes affordable at **+75**. With no damage delay, Beam must start before +14 to win outright. At the tie a legal, successful Lash can resolve first because commands precede cast completion ([cast tests](../../../apps/studio/test/engine/apps/studio/test/rhythm.d), [server order](../../../game/source/engine/game/step.d), [tick conversion](../../../core/source/engine/core/time.d)).

**The complication worth playing.** With fresh weapon timers, no earlier swings, continuous contact and no parry haste, the off-hand dagger is due around +24 to +25. If it takes health, it can undo the 18–19 ticks already cast and push Beam to +85 or +86. Lash is back in play. A periodic bleed, miss or fully absorbed swing does no such thing. Put fresh Harden up **after the third Slash and intervening swings, before Impale**. With no other damage, its 5,700 absorb covers a high noncritical thrust plus even a critical dagger hit, together under 5,600 on these rows. A critical Impale can break the plan. Harden itself never prevents Lash here. This swing phase is a hand calculation, not information the player should have to track ([weapons](../../../data/classes/loadout_weapons.txt), [swing rules](../../../game/source/engine/game/swing.d), [damage delay](../../../game/source/engine/game/damage.d), [damage examples](../../../apps/studio/test/engine/apps/studio/test/livingweapon.d)).

**How to beat the counter.** See the armour close and hold Impale. Strafe to keep the caster in front of you and Lash a real Beam. When the caster learns you bank Energy, they can Burst and run for the edge of melee range while your best hit is still in hand. Now striking immediately can be right again. Bind can keep them close, but spends the same 25 as Lash. Against someone who interrupts the first flash, begin Beam and cancel it. A wasted Lash costs ten seconds and 25 Energy. Calling the bluff lets melee keep attacking while the caster wastes time. The fast cast survives cancellation or interruption while its bonus lasts, though a school lock still stops Beam ([casting and queue rules](../../../game/source/engine/game/cast_.d), [Lash and Burst](../../../data/classes/spells.txt), [interrupt tests](../../../apps/studio/test/engine/apps/studio/test/livingweapon.d)).

**What a player can read.** Both sides see hand lights and target power. The owner's lit button can still be on cooldown. Regeneration updates can trail by six ticks even before transit. At 100 ms each way, seeing the Energy spend and sending Beam back already costs about 12 ticks of the 14. Treat the cast as a prediction from the prior hits, shield timing and opponent's habit. A player reacting to the impact animation has probably missed it ([HUD](../../../client/source/engine/client/hud.d), [power updates](../../../server/source/engine/server/area.d), [display and delay](../../../docs/STATUS.md)).

**Talent I would test.** Compare an ordinary Lunge that can stop short with one that can only return you to a bound enemy. Returning releases the root on departure and spends the movement use. You still need Energy and facing for Lash. A rooted caster can start Beam to draw the return, cancel and step behind cover. Sometimes the expert move is to leave them rooted. I would test this against the planned two-charge option to see whether a second free approach makes waiting for 60 Energy too safe ([planned choices](../../../docs/DESIGN.md#the-first-class-the-living-weapon)).

### Living Weapon caster can lose a reset while the shot is in the air

**Weakness.** Your big hit needs stationary exposure. The enemy can also deny your setup by deciding when to disappear. Shard needs your Infest on the victim **at impact**. Flight takes the launch distance in yards, with a five-yard minimum, divided by 38 and multiplied by 60, rounded up to whole ticks. Once launched, the shot does not recheck sight. Replacing Infest restarts its tick schedule and sacrifices the pending tick ([flight and impact](../../../game/source/engine/game/launch.d), [ownership check](../../../game/source/engine/game/procs.d), [aura replacement](../../../game/source/engine/game/auras.d), [proc rows](../../../data/classes/spell_procs.txt)).

Start with two stacks lasting another **150 ticks**, Infest ending in **36**, and **300** left on Beam's cooldown. Assume enough Mana and shots, no school lock, a clear global cooldown, legal sight and facing, hits, and a surviving victim who stays at the stated distance. The caster's global cooldown here takes 73 ticks. Reaching three refreshes the stack timer, resets Beam once and halves its cast ([spell data](../../../data/classes/spells.txt), [timing calculation](../../../game/source/engine/game/cast_.d), [stack and reset rules](../../../game/source/engine/game/auras.d)).

| Position and decision | When Shard lands | Consequence |
|---|---|---|
| 3 yards, shoot now | +8 | Reset Beam and keep the last Infest tick |
| 30 yards, shoot now | +48 | Deal damage, miss the stack by 12 ticks |
| 30 yards, renew now and shoot at +73 | +121 | Give up the last tick and earn the reset |
| 30 yards, wait for the tick, renew at +37, shoot at +110 | +158 | Old stacks have expired |

The ideal boundary is about **22.8 yards** with 0.6 seconds left. Projectiles resolve before aura expiry on the same step. Distance precision and the tick of the accepted input matter at the edge. The useful read is close versus far and where the victim is headed. Do not expect people to judge a fraction of a yard. The last tick is worth 1,165 damage before absorption and has a 10% chance to return a Shard if storage allows ([step order](../../../game/source/engine/game/step.d), [tick test](../../../apps/studio/test/engine/apps/studio/test/livingweapon.d), [stored uses](../../../docs/audit/living-weapon-numbers.md)).

**The counter changes twice.** At range, move toward the corner and invite a refresh, then break sight before +73. The caster who recognizes the route shoots immediately, keeps moving and takes the last tick. If that tick will kill, preserving it can win outright. Once the defender expects the quick shot, they can show the same retreat, then turn back to close while the caster lacks a reset. The caster can cut diagonally for the next sightline, refresh and punish that turn. Even the winning reset at +121 leaves the global running until +146 and fast Beam exposed until +207 at best. **Earning the reset and landing the hit are separate skills.**

**Talent I would test.** Give up the normal recoil to return to a visible Shard launch position at the price of a stored shot. Compare it with a shorter sideways recoil that needs no setup. Place the origin while moving, invite pursuit, then judge whether the original corner is still safe. The defender can occupy it. I would challenge the planned combination of mobile Beam and interrupt protection during Harden before keeping both. The melee needs a way to punish a poor casting position even when Pin is available ([current limits and talent plans](../../../docs/DESIGN.md#the-first-class-the-living-weapon)).

## Five attackers should punish five different habits

A useful warning comes from For Honor. One input could parry a real attack or produce an attack against a feint. The game effectively chose the answer for the player. A deliberate move that always comes out and happens to beat several threats is a different case. Test the **same queued inputs** against commitment, cancellation and retreat before crediting clever play ([Ubisoft's explanation](https://www.ubisoft.com/en-ca/game/for-honor/news-updates/1NJ25mhgW6XrJTNQkMalq3/warriors-den-recap-june-3rd)). In the following proposals the class themes are agreed. The ability names, interactions and talent alternatives are working designs ([class brief](../../../docs/DESIGN.md#the-four-classes)).

### Machine Body melee punishes an early turn

**Weakness.** You can catch almost anyone but have no reliable stun. Accelerating and punching fill the same Heat capacity needed to get out. At the limit, powered actions lock. Ordinary movement, a basic strike and an unspent common Dash still work. The routine to break is stopping safely on the near side every time, punching, then Dashing home.

**Play the exit.** Cross commits to a straight route through the target's original position. Show the projected exit in the exhaust. Press again to Brake short for extra Heat before a visible cutoff. Finish a pass and turn sharply to land Drive from behind for cooling. Once the defender turns early to deny that, Brake and hit the back they just exposed. If they wait facing you, take the long route again. A defender who sidesteps toward a wall can deny both rear hits while conceding the lane. A hot machine can aim the same pass through an enemy toward safety.

**Talent and failure test.** Offer a cheaper short pass that still crosses and loses Brake against a longer pass that can Brake early. Charge Ram's Heat when the arm commits, even on a miss. If the defender can wait and turn to cover both landings every time, drop rear-hit cooling as the central reward. Test who actually got past the defender to the protected route. If a teammate can always cover an overheated exit, repeat with that teammate under fire.

### Machine Body ranged punishes the instinct to rush the shooter

**Weakness.** Wire builds signal on one victim and Heat on you only at middle distance. Closing inside the inner limit or escaping beyond the outer one ruins the investment. The easy routine would be to hide a Relay, build on a durable target, shoot someone else with Needle and cash out repeatedly without risk.

**Play the source.** Choose body or destructible Relay when attaching. Show the actual emitter, a line straining at either limit and a distinct pulse on release. Keep both operator sight and the emitter's path clear. Losing either breaks the link. First let a pursuer beat a body link by rushing you. On the repeat, plant Relay beside the door and back away so the same rush keeps them in the dangerous band. They turn toward the device. Fire a smaller Discharge before they arrive or sacrifice the signal through Bleed Off to cool enough for a backward Backblast. A false turn draws an early release and opens the chase again.

**Talent and failure test.** Spend all signal once. Bleed Off deals no hit and an empty link buys no cooling. Trade destroying your own Relay for a quicker shot against a delayed area pulse where the target stood. Let a break during the warning spoil the shot. Test a Dash through the inner boundary that ends back in range. Riot documented cases where a tether stayed effective after a last-moment escape because of how range was checked. Compare the victim's view to the actual crossing before tuning damage ([League patch 14.4](https://www.leagueoflegends.com/en-au/news/game-updates/patch-14-4-notes/)).

### Psychic caster punishes retreat in a straight line

**Weakness.** One visible mass fixes your angles. A flank can leave you without a useful escape. If you can channel Crush at a doorway, raise cover when challenged and reclaim the same mass, holding one entrance becomes a loop.

**Play the far side.** Cast Weight at a selected body’s feet. The mass stays there. Fold draws it toward you until you stop it. Throw locks the mass in place, then pushes outward from it using the victim's position at impact. Show the changing direction and a neutral centre with no push. Set the mass between a pursuer and their healer. The pursuer can cross the centre during the warning to get thrown back to safety. Next time stop Fold short of their expected crossing, or keep ramping Crush while they hesitate. If several rush together, spend the mass on a passable, two-way wall to separate the lead player from ranged help. Your own team also loses that line.

**Talent and failure test.** Give the player wide brief cover or a narrower, longer wall they can dismiss to restore allied sight. Either costs the mass. Throw, wall and the ultimate Collapse each reserve it exclusively on commitment. A miss still spends it. Test two casters alternating cover and a pull followed by a teammate's shove. If walking through the wall never restores a useful angle, the nominal escape has failed.

### Curse User melee punishes automatic shielding

**Weakness.** Etch builds up to three visible cuts on one enemy. Changing victims clears them. Losing contact lets them fade. A quick one-cut Break on repeat, or an ultimate that detonates every cut automatically, would turn this into basic attack upkeep.

**Play the draw.** Break has an early draw you can Feint, then a committed swing. The blade locks and the rings disappear before impact. Stepping out now wastes the attacker's cuts. After real finishes teach the victim to Harden early, predict that response. Feint toward their exit, keeping the cuts but spending Break's cooldown. Your feet must plant before Guard works. A patient victim can hit the sidestep or leave. When they start punishing the step instead of shielding, complete Break. If they can safely wait for blade lock every time, use the rings to heal with Seal Wound and see whether the saved health wins the exchange. If waiting still wins, the bluff lacks leverage.

**Talent and failure test.** Compare a full-investment forward Break along locked facing, vulnerable to circling, with a delayed wound a shield can catch. Give the ultimate a deliberate extended strike that spends a cut. Let frontal Guard open Riposte against the actual attacker only. A partner's cheap poke must never supply a free cut on the marked victim. Test early and queued Feints against both shield timings. The player should bear the cost of making the wrong prediction.

### Curse User caster punishes a late rotation

**Weakness.** You need time to place marks and a reason for the enemy to leave. If they already own the point, they can happily stand in Seal. Repeating Ember, Rime and paired Detonate for a heavy hit could easily beat every wager.

**Play the arrival time.** Hold one fire mark and one frost mark. Stack them for damage or split them across opponents. Seal moves a mark into a visible boundary around you and a victim. If they voluntarily leave first, including by Dash, press again to Collect while you still hold the ground. A forced crossing, simultaneous exit or expiry voids the stake. While staked, that element cannot be refreshed, moved, detonated, used for a shield or counted again by Domain.

Catch a pursuer who needs to reach your healer. They accept the hit, shield it and keep running. On the next approach, reserve fire for Ash Veil against their attack and put frost on the second runner to slow reinforcements. The first can turn and force you off your ground. On the point itself, abandon the wager and threaten direct damage. **The same build should make a different choice when the deadline belongs to the other player.**

**Talent and failure test.** On a successful claim, manually transfer the mark to another visible enemy without damage, or recover it on the departing victim when alone. The alternative spends the claim on your own shield. Compare arrival time and who held the point. If paired damage wins even when being late loses the fight, revisit the cost of standing inside the ring before buffing the payout.

## Three supports should leave different openings

Give all three the same problem. A wounded ally has to cross an exposed lane and keep contesting. A second ally is in reach but about to be attacked. **Who has to move differently because of your save?** Run this first without voice chat. The patient should be able to read the offer and choose whether to trust it.

### Living Weapon healer risks the connection

**Weakness.** A corner or a real target switch can destroy preparation. Stitch links one patient. Effective Mend casts on that patient grow up to three visible knots. Carapace spends them to absorb incoming damage. Splice spends them to recover missing health. Refreshing a continuous thread keeps knots. A real break or transfer loses them. Warn both players before range or sight fails. Start some trials empty so an assumed full bank cannot carry the design.

**Beat the routine.** Attackers show three Slash stacks, threaten the linked player, then pivot. If the healer always shells on the flash or moves Stitch immediately, return to the original victim once the protection is wasted. A better healer takes a diagonal step to preserve sight of both, casts ordinary Mend on the second and delays transfer until the attacker spends Lunge away from the first. Reel can pull the healer toward the patient, exposing both to the same Burst.

**Talent.** Choose gradual Splice that spends all knots, keeps the thread and loses remaining healing on a break, or a stronger immediate rescue that severs the link. Try dragging the patient around a corner during the first. If plain Mend covers every switch, or trivial scratches keep the bank permanently full, the healer never has to risk a transfer.

### Psychic support risks the unguarded angle

**Weakness.** Screen stops hostile ranged hits through one face. A diver can walk through. A second shooter can change the angle. If safe Pulse casts repair everything before Wrap turns the remainder into a personal shield, the obvious play is endless repair followed by one guaranteed rescue.

**Beat the routine.** Let Pulse heal or attack from either side but repair the finite screen only when the support steps onto its exposed side and lands an effective Pulse. Give the front, damage cracks and exit arrow distinct shapes. A flanker shows a second angle. Pivot too early and the first shooter fires. Wait for a committed cast, then Pivot at the same location, or fold the screen into Wrap when the diver crosses. Wrap saves the body and opens the original lane. The attacker who held fire now owns that shot.

**Talent.** Compare a weaker remote plane you can Pivot with a sturdy fixed one at your feet that cannot turn. Test both in a doorway and an open approach. Gate can instead spend the plane to offer a longer voluntary Dash. Only a fresh, intentional press along the visible route should accept. If ordinary movement gets hijacked, cut the redirection. The ally must be free to finish a winning cast.

### Curse User healer risks naming the wrong attacker

**Weakness.** Witness names one attacker and Ward protects one patient. Both teams see the pair. A second source can finish the job. The routine to beat is warding the busiest target and pressing Censure immediately whenever Ward triggers.

**Beat the routine.** Name the fighter showing three cuts. They can tap the ward cheaply before Break, Feint and wait, or leave the finish to the Wire operator. Hold the mark while using Mend elsewhere if they stall. Use Pardon for a smaller immediate heal if the patient cannot wait. Changing Witness forfeits the outstanding Ward. When the attacker offers a cheap hit, keeping Witness to rearm against the real swing can be better than consuming it with Censure. A switch onto the healer punishes staying focused on the first patient.

**Talent.** Keep both names relevant on either build. One Ward absorbs the first qualifying hit before damage with no placement heal. The other gives a small immediate heal and a larger one after that hit only if the patient survives. Count only new direct attacks started after placement. For the first trial, exclude old ticks, shots already in flight and attacks fully stopped by Screen. Show whether the ward was spent or cancelled. Test Censure consuming Witness to protect yourself against spending it to heal the former patient. Free retention would erase the rearming decision.

## Six players can erase a fair duel

**A rescue on the point.** A Living Weapon caster contesting near a corner has fast Beam, Pin and Harden. Curse melee shows three cuts. A ranged machine is building Wire from a Relay. The allied Curse healer names the fighter and wards the caster against the next new direct hit. The remaining players are trading across the other entrance. Assume the corner breaks the Relay's path but stepping fully behind it concedes the point.

**First pass.** The caster automatically Pins the fighter and starts Beam. The machine is free to finish Discharge. Ward covers the wrong attacker. If the caster instead takes one step to break Wire while Harden covers Break, the team can preserve Pin for the next arrival, but someone else has to take the point. A kill-free crossing can decide this exchange.

**Second pass.** Expecting the step, the machine releases early. The fighter Feints toward the corner to threaten the return. The caster can now stay on point, save Harden for the next real swing and pressure the exposed machine with Beam. The healer who switches Witness to the machine after the shot has already left gets no protection against it. Next time the attackers can hold both threats long enough to make that healer commit first. Check whether the point deadline makes waiting expensive on both sides. Otherwise everyone has learned to wait.

**Try to break the team game.** Add a third attacker to the burst, then split late. Stack Screen, Stitch and Ward on one body, attack the exposed supports, then try repeated screens or alternating death saves as stress cases. Duplicate picks and required roles remain open. In a separate trial chain Pin, Bind, a real school interrupt and displacement. Track the union of intervals with no useful response. A rooted caster might still finish a spell. A stunned player might still Harden. A technically available button that cannot resolve in time saves nobody. Blizzard's account of stacking, barriers and control in Overwatch makes this worth testing early, without settling format or timing for this game ([format retrospective](https://news.blizzard.com/en-gb/article/24104605/director-s-take-opening-up-the-conversation-on-5v5-and-6v6), [open team rules](../../../docs/DESIGN.md#open-for-the-user)).

**Pay skill once.** The expert already gained a crossing, a spent enemy defense, a saved Pin or a safer position. I would grant no streak damage or bonus combat stats. Keep the agreed Living Weapon Strain from dealing and taking damage separate from any experiment with a common ultimate meter. For that experiment, credit a portion of incoming damage once on the defensive side to the layer that stopped it or the healer who restored it. A barrier that stopped the entire hit leaves nothing for Ward or healing to claim. Give nothing for unused shields, overheal or imagined attacks deterred. Compare the next fight with equal ultimate availability against carrying the actual resources forward. If harmless chip farming lets the winners open every fight with another uncontested ultimate, change the charging rule first ([Strain and equal gear](../../../docs/DESIGN.md#the-first-class-the-living-weapon)).

## Make the strongest simple strategy the opponent to beat

The existing benchmark is useful for choosing where to look. In 100 stationary cases per condition the caster's median kill took **13.683 seconds** against inaction, **18.017** against first-available Lash and **26.633** without Beam. That makes Beam important under those conditions. It tells us nothing about whether a skilled caster can outperform a good routine while moving ([measurement method and results](../../../docs/audit/living-weapon-numbers.md#part-3-measurements-20-december-2026)).

**First, play the live melee decision.** Have two people practice until they agree on the strongest simple rule. Try immediate Impale, waiting for 60 and spending immediately unless the caster shows Harden. Give each rule competent movement, facing, target selection and the same visible information. Vary the caster's plan privately between protected Beam, a fake and Burst into retreat. Keep position and resources matched within each comparison. Move to the edge of reach in a separate set. Track whether the thrust connected, Lash was available and effective, the caster escaped and who won. Separate shield breaks, misses and cast delay from tactical errors.

**Second, play the caster decision.** Compare always shooting, always refreshing and a rule that accounts for distance and remaining Infest time. Give the defender an open lane, a real corner exit or a false exit in unpredictable order. Vary lethal versus survivable final ticks separately. Record shots lost, actual Beam hits, survival and round wins. Then let both players adapt freely, including using Pin immediately or saving it. A distance formula alone is a solved priority. **A defender who can deliberately make the formula wrong is the interesting result.**

**Separate knowing from doing.** Swap specs and repeat directly and with the project's simulated 100 ms delay each way and 2% loss. Capture both screens and available server results. Mark the first recognizable cue on the affected screen, keypress, accepted action or refusal and outcome. Check facing, sight, movement, queue replacement and available power. Ask each player what they expected and which alternative they gave up before showing the other view. Stop unfamiliar clips before commitment and ask for a prediction, then play the situation live. Sports research finds only a small to moderate association between such anticipation tasks and actual movement performance. Its useful lesson here is to measure both separately ([review of anticipation research](https://pubmed.ncbi.nlm.nih.gov/40090558/), [project connection tests](../../../docs/STATUS.md#playing-the-living-weapon)).

| What happens in fresh attempts | What I would change first |
|---|---|
| Players predict correctly but fail only under delay | Find an earlier cue or widen the opportunity before changing damage |
| Players recognize the threat but lose facing or the route | Keep the execution challenge if practice improves it and the failure is legible |
| A simple rule ties or beats adaptive play against every threat | Rework the cost of committing or remove the apparent choice |
| Different actions win different situations, but luck decides which is possible | Isolate the random event and test whether players can manage the risk beforehand |
| Adaptation wins until the defender learns the trick | Try the original play again and see whether the defender's adjustment reopened it |

**Third, test the rescue before the roster.** Start with two attackers against a healer and patient, then add a second patient and comparable pressure. Run a committed attack, a switch and a feigned switch with the same opening. Go to a full point fight only once the victim can describe the turning point. Use fixed builds first, then change one public talent row. Try another opponent and an unfamiliar approach. Strong threats deserve readable responses, while making every small attack demand a separate answer can burden play ([Riot's counterplay principles](https://www.leagueoflegends.com/en-us/news/dev/quick-gameplay-thoughts-may-14/)).

**How to judge it.** Choose the best simple rule during practice. Compare it with free play on fresh attempts, keeping the same pair and connection together and varying order within each group. Report wins over eligible opportunities by threat and player pair, alongside point time, defenses retained and inconclusive cases. Look for a reversal where holding wins against a fake and spending wins against commitment. Then ask whether players exploit the difference more often than the best rule does. Replay matched situations live to test the unused option. One clip cannot establish what would have happened. Use independent prior play to identify the stronger player. Twenty rounds are a checkpoint for new discoveries, and repeated rounds from one pair are still one pair ([NIST on grouped experiments](https://www.itl.nist.gov/div898/handbook/pri/section3/pri332.htm), [project success criteria](../../../docs/DESIGN.md#how-we-would-know)).

## Conclusion

My first cut would be any talent whose main appeal is that its owner can stop watching the opponent. A second approach, a recoverable wall or a protected moving cast might each feel excellent in isolation. Put them against the best defender and ask which mistake that defender can still force.

The most revealing moment should come in a rematch. The caster remembers the last three immediate Impales and spends Harden early. This time the melee keeps moving beside them, weapon lit, and spends nothing. If both players can explain why that was dangerous and each has a different plan for the next encounter, the game has a reason to keep playing the same matchup.

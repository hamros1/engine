# Which fight are we trying to make?

> [Research guide](../guide.md) · Historical study. See [current rules](../../STATUS.md) before using any example. Proposals need a separate decision.

**Design critique · 20 December 2026 · Ideas for discussion only**

The agreed first version remains in [DESIGN.md](../../../docs/DESIGN.md). The [numbers audit](../../../docs/audit/living-weapon-numbers.md) owns the starting values. Everything I suggest changing below needs a decision. No new names, tuning or implementation are authorised.

## The fight I would sell the game on

A Living Weapon has just grown its second blade. The enemy caster backs toward a pillar. The obvious play is to chase, land the third Slash and drive Impale through them.

Instead, the caster steps **closer** and starts Beam.

The melee player has to decide whether to spend the interrupt, use armour and finish the combo, or walk behind the pillar and let the caster escape. The caster might cancel early, hoping to draw out Lash. A teammate could step onto the point while both players are occupied.

On a replay I want to see the instant somebody understood what their opponent was planning and changed their mind. The blades, posture and sound should help you spot it.

### The arithmetic already works

Assume full Energy, normal regeneration, all required hits landing and uninterrupted contact. These are ideal times relative to the first attack. The figures come from [the spell rows](../../../data/classes/spells.txt), [regeneration](../../../game/source/engine/game/powers.d) and [the training passive](../../../data/classes/spell_effects.txt).

| Time | Action | Energy before → after |
|---|---|---|
| 0 s | Rend | 100 → 60 |
| 1 s | Slash | 80 → 45 |
| 2 s | Slash | 65 → 30 |
| 3 s | Slash, instant Impale earned | 50 → 15 |
| 3.5 s | First chance to pay for Lash after that Slash | 25 → 0 if spent |
| 4 s | Impale if Lash was saved | 35 → 0 |
| 5.25 s | Earliest Impale if Lash was spent at 3.5 s | 35 → 0 |

Lash sits outside the global cooldown. Its 25 Energy still costs 1.25 seconds of regeneration. At three stacks the hand says the wind-up is gone. It cannot promise the attack is affordable. A miss, a pause, earlier spending or a different opener changes the read. That uncertainty gives a skilled opponent room to bluff.

**First playtest.** Let the caster see the sequence. Once, finish Beam. Once, cancel it. Once, go for cover. Let the melee player choose freely. Switch roles and repeat under delay. Ask both players which opportunity they saw. If nobody can tell why the thrust came late, improve feedback before changing the numbers.

## The cuts I would make

| Element | My verdict | What would change my mind |
|---|---|---|
| More damage on basic attacks | Leave it alone. A little hit can force a big decision. | A player can ignore repeated contact without sacrificing health, position, resources or a future answer. |
| Automatic Clash as a major selling point | Put it on probation. A hidden quarter-second comparison could feel like a hit disappearing. | Players can deliberately provoke and avoid it under delay, and viewers can tell whose attacks collided. |
| Last Stand, Strain and an ultimate all arriving together | Test the ultimate economy alone first. Extra gain at low health could make every near-kill follow the same script. | The losing player still has to make a difficult play to earn the reversal. |
| Universal escape from stuns | Defer. It could become a mandatory tax on every ultimate. | Coordinated groups repeatedly remove a player’s control through their entire survivable window, despite correct anticipation and support. |
| Enemy ability lockouts on the hacker | Cut the random or opaque version. Keep intentional, readable disruption. | Both sides can identify the exact rule before it matters and have useful alternatives. |
| Forced ally pulls | Cut involuntary rescue as a general tool. | A willing ally can take the route without surrendering their cast or control unexpectedly. |
| A dedicated tank | Leave the slot open. Test whether protecting a lane and peeling already give frontliners work. | The point consistently has no viable first entrant without a permanent damage sponge. |
| Universal talent tree and stat points | Cut. They make it harder to know why a player won. | A recurring, genuinely optional choice applies across every class without weakening movement for those who skip it. |

## Four classes that should lose differently

| Class | The thing you manage | The mistake an opponent can punish | The strongest visual cue |
|---|---|---|---|
| Living Weapon | Which part of the body is committed | The armour went elsewhere, or the blade was spent on the wrong target | Tissue moves from one place to another |
| Machine Body | How long you can keep the advantage | You spent the return journey getting in | Vents open and cadence changes |
| Psychic | Which line across the room is safe | You protected the wrong angle | A physical edge and a direction |
| Curse User | Which promise is still binding | You spent the mark, so the opponent can act freely | A matched symbol changes or burns away |

### Living Weapon · Let the opponent bait the monster

**Melee.** Keep Rend, Slash, Impale, Bind, Lash and Harden. Give the planned throw a fair trial. My favourite use of an earned Impale is turning away from the bleeding opponent and driving a different attacker off your healer. The [existing stack rules](../../../docs/audit/living-weapon-numbers.md#part-3-decisions-20-december-2026) earn the bonus on the attacker. Keep that freedom to change targets. The throw still needs building. Tell the opponent that the charged weapon can hit anyone in reach.

Make the player care which side of the enemy they occupy. If every successful Impale just sends a target out of reach, the player will learn to hate their best-looking ability. Try the same strike from the centre, beside a wall and from behind an attacker facing a teammate. Keep the push only if the direction changes what people do before the hit.

**Caster.** The current rhythm repeats the melee structure. Both apply an effect, land three basic attacks and accelerate their heavy attack. Give stored Shards the chance to distinguish the caster first. Spend them quickly to force a fast Beam or save one for the chase. In a future team fight, put Infest on the enemy you can reliably reach, earn the quick cast there, then threaten a different enemy. If all three Shards are always dumped immediately, the charges have become an extra step in the rotation.

My first alternative would give the caster a reason to **withhold** that last crystal. Let a player sacrifice a stored Shard to anchor a retreat, as described in the talent table. Spending the third shot now means giving up the prepared exit until another use returns. Compare this against the current clean rotation before adopting it.

**Healer.** Give them a dependable direct heal. Their signature rescue would be peeling remaining armour off themselves and wrapping it around an ally. Keep the remaining capacity and original expiry. The opponent sees bare ribs and can change targets. If the plates have been almost entirely spent, rescue may be the wrong choice. The current packets do not expose remaining capacity, so this needs an honest display before players can judge it. I would test that single interaction before designing a full healer kit.

**Ultimate.** Overgrowth should make the player visibly easier to punish. Start with the agreed vulnerability. I would reject the additional automatic pull on every escaping enemy until somebody demonstrates that outrunning the transformation is too easy. Open Core deserves the largest warning in the kit. If it stays targeted, show its victim. If it becomes a committed line attack, let the line actually miss.

### Machine Body · The player who can go too far

**Melee.** Let them win the first race. Make them explain how they plan to leave. The strongest idea is a committed rush that can stop short by giving up the remaining travel. The target can reverse direction and make the machine overshoot. The machine can anticipate this, brake in front of them and turn to fight. No automatic turn or free refund. If ordinary attacks already feel fast, sell extreme speed through a low stance, sharp foot plants and short bursts of committed movement.

**Ranged.** I would throw out the proposed Virus followed by Overload as the central loop. It competes directly with curses. Instead, test a visible connection to one target that accelerates while the machine maintains sight and builds Heat. The shooter can cut early and keep headroom. The target can lead it around a corner and waste the hottest part. Give the machine other useful actions while the link is down. If it plays like following a beam with no decisions, drop it.

**Ultimate.** Use high Heat to permit deliberate overdrive. Once committed, cooling is owed even if the victim escapes. Venting early sacrifices access to that burst in exchange for a safer exit. The enemy can bait either choice. Preserve basic movement, turning and ordinary attacks through recovery. No system-wide silence, random button failure or afterimage that steals Tab selection.

**Talent I would try.** During a rush, choose between the ability to brake before contact and a pulse travelling back along the visible path after a completed rush. The first rewards reading a reversal. The second makes direct pursuit dangerous. Keep the pulse out of the first prototype. It needs reliable path history, and a narrow doorway could make it oppressive.

### Psychic · Change the room

**Caster.** I would let a piece of debris do two jobs. Put it down as short-lived cover, then spend that same piece to throw it at an enemy. Firing opens the lane for both teams. An enemy waits on the far side with an instant attack ready while your ally calls for a clear shot. Do you keep the shelter or tear it down to attack? That is more distinctive than another lift followed by a stun.

Start with a fixed, obvious shape that blocks the same spell lines for both sides. Decide and communicate its relationship to walking before testing it. If people can walk through, make it look permeable. If solid, prevent trapping, clipping and sealing the only exit. Never let the server and client disagree about when sight returns. Paper-test this before paying for dynamic cover.

**Support.** Protect one angle. The ally chooses where to stand. Two separated attackers can overwhelm the defence. For a rescue, offer a visible route to safety that the ally can accept through their own movement. A rejected offer leaves the ally alone. Nobody should lose an almost-finished attack because their healer decided to move them.

**Ultimate.** I would reopen the sealed dome sketch. My alternative weakens attacks arriving from outside a visible boundary. An attacker can walk in and fight. A defending team must decide how many players to commit inside. If it guarantees the point through overtime, cut it.

**Talent I would try.** Keep a guard fixed in the world or let it travel with an ally while retaining its original facing. One protects a lane when the team leaves. The other supports an advance with an exposed flank. Avoid tying it to camera spin.

### Curse User · Make the enemy complicit

**Melee.** Put a mark on an enemy. Spend it to threaten a finisher or fold the same mark into a guard against that enemy. The guard burns the mark and visibly changes the weapon. The marked enemy can deny the counter by waiting, repositioning or attacking somebody else. Ignore automatic swings, ongoing damage and attacks already launched when the guard appeared. If the best play is always the finisher, remove the guard before adding a second currency.

**Caster.** The strongest team idea is a broken seal split between two opponents. They can meet to erase it before a visibly prepared release. Your teammate can guard the obvious meeting place. They can fake the meeting, reunite around a pillar or stay apart and accept a survivable hit. I would shelve this for solo play and until a second hostile pair remains readable in a crowd. The practical starting version puts a ritual under the caster. Forcing the caster out breaks it.

**Healer.** Mark an enemy. While the mark lasts, attacking that enemy helps wounded allies recover. Spend it early to protect an ally from that particular enemy. Reward one coordinated target call without multiplying healing by the number of people swinging. A fallback direct heal remains available if the marked target hides. If the healer needs voice chat to get routine value, the idea fails.

**Talent I would try.** Choose who carries a ritual’s weakness. Anchor it to the caster’s footing, vulnerable to displacement, or to a visible object the victim can approach to break the link. Put the object somewhere genuinely reachable. A curse with no reasonable answer is just delayed damage with paperwork.

## Talents · Six rows I would put in front of players

Keep three visible, independent choices per spec. I would test the agreed pairs first. This table is my **challenger** for comparison. No extra buttons or points. A player should be able to describe the opposing build by saying which mistake they now have to avoid.

| Row | First choice | Second choice | Why I’d test it |
|---|---|---|---|
| Melee movement | Bank two Lunges. | One Lunge slows on contact. | The planned pair is strong. The defender can tempt a second approach or save an escape for the slow. Check the gap between melee reach and minimum Lunge range. |
| Melee attack | Ordinary Impale winds up faster. | Earned instant Impale carries you with the victim on the throw, stopping at contact with geometry. | Early pressure against committed pursuit. Following can carry you off the point, into enemy reach or away from your healer. Avoid a free second hit. |
| Melee defence | Harden mends you when activated, wasting any excess healing. | If an enemy consumes the last plate, recover up to the Energy cost of Lash. No cooldown reset. | The defender can immediately afford a counter if Lash is ready and the attacker is still casting in reach. An opponent can wait, bait Lash or break it from range. |
| Caster movement | Keep a second retreat charge. | A Shard fired from full stores leaves a visible anchor at your feet. Returning to it costs a stored Shard and the normal Lunge use. | A planned return competes with the third attack and works in a duel. The opponent can guard the destination. |
| Caster attack | Only the earned fast Beam can move. | A stationary Beam against your own Infest gets the agreed damage benefit. | Keep an interruptible stationary threat in both builds. A mobile earned shot gives the opponent advance warning through the stacks. Test already high burst before retaining any multiplier. |
| Caster defence | Harden protects against interrupts while its plates survive. | Burst roots instead of slowing under the planned break and diminishing-return rules. | The original choice is worth testing. Verify that rooting a melee player already in reach still allows Lash. Test overlap with moving Beam first. |

**Why I prefer Energy on a break.** It uses the tension in the opening duel. I can spend everything on an Impale and dare you to break my armour. If you do, I have a chance to afford Lash again. If you wait, I have spent my defence and must recover naturally. I am free to spend that Energy on something else. Test at low and full Energy, with an ongoing damage tick breaking the last plate and when Lash is already on cooldown. Give the player a clear cue. If the refund routinely disappears at the cap or merely funds a fixed damage combo, reject it. This is an alternative to the planned instant reward, never an addition to it.

**The Shard anchor needs strict rules.** Only one visible anchor. The next shot from full stores replaces it. The retreat is a real trip using the movement rules. No passage through a wall, no healing or cooldown rewind. For the paper test the anchor replaces the ordinary escape destination while valid, and the player knows which destination the button offers before committing. A blocked or unaffordable return must never silently send them the other way. A return consumes the anchor. It must expire visibly if unused. If the last Shard leaves them helpless in every duel, discard this version. Ally Lunge remains a meaningful team idea, with the explicit cost that four of eight caster builds have no extra movement benefit in a duel.

**The unresolved decision I would settle first.** “Impale ready at once” can mean clearing cooldown, removing wind-up or both. The detailed audit describes removing wind-up. An earned instant already does that. Establish whether the two sources overlap, replace one another or can be held separately. I would reject two banked instant heavy attacks until three-on-one testing proves the victim can answer.

## Shared gameplay · Spend the complexity where everyone feels it

### Movement

Keep immediate starts and stops. A foot plant can sell weight without making input late. Let a voluntary jump bend enough to choose a landing. Never restore speed after wall contact by steering. Hold the horizon level and let the upper body keep fighting. A committed Dash travels in the chosen direction while the player can turn to face a target. It earns no automatic miss, cleanse or invulnerable frames. A locked target still needs actual reach, facing and sight under that attack’s rules.

I would experiment with one deliberate wall kick only after flat movement feels good. Test the same chase without the wall. A better corner route is interesting. Repeatedly breaking melee reach by bouncing on the same pillar is miserable. Keep universal movement quality out of talents.

### Make evasion honest

A fired Shard follows its target. A stationary Beam can lose its shot to cover before release. A committed ground attack can be stepped out of. Give those three threats different signs. Reserve precise floor warnings for places where leaving the shape actually saves you. If ordinary movement feels bad, adding more telegraphs will only document the problem.

### The point

Start with a control area large enough to contest from more than one angle. Put cover near an edge so someone who breaks sight can still help contest from one side, while another firing lane remains open. Test a defender on the edge, a melee approach around cover and an attacker holding the open lane. The entire point must never fit behind one temporary wall or inside one unavoidable attack.

In 6v6, ask whether one player can buy time for another without killing anybody. If the best team response to every problem is six players hitting the same target, the classes have failed their most important test.

### A problem I expect with Strain

The planned gain uses the fraction of enemy health dealt. Under a simple sum, hitting five opponents for a fifth of their health each generates a full meter. The same fraction against one opponent generates a fifth. That is a thought experiment, not a measured ability. It shows why duel pacing cannot establish team pacing. Test grouped attacks, absorbed hits, healing through pressure, simultaneous ultimates and respawn before setting any extra source of Strain. Ask whether the player earned the dramatic moment or merely hit the biggest crowd.

## What I would actually do next

1. **Finish the movement corrections under review.** Preserve controls, cast ordering and gameplay values. No balance conclusions from a lost input.
2. **Play the Energy duel above now.** Test both roles and the existing delay profile. Keep the weakest-looking ability if its use changes the opponent’s plan.
3. **Try the planned throw and Lunge at two starting distances.** On open ground, pushing a target from 2 to 7 yards leaves it below the proposed 8-yard minimum. Pushing from 4.75 to 9.75 permits another approach. If players cannot explain that difference, revisit the interaction.
4. **Compare one talent row at a time.** Try the agreed version, then one challenger only where the first fails. Record intent, lost opportunities and available answers. Count normal Impales separately from instant ones. Track Beam completions, safety and point time together.
5. **Before committing to the second class, prove the first can produce three different stories.** A duel won by saving an interrupt, a teammate saved by a target switch and a point won by choosing where to stand. The team examples need actual team support. Run them on paper first and repeat with people when the engine allows it.

If the fight still feels shallow, reopen how an attack is committed, defended or redirected. Adding another class will multiply the same problem.

---

[Existing design decisions](../../../docs/DESIGN.md) · [Starting numbers](../../../docs/audit/living-weapon-numbers.md) · [Earlier powers research](../../../docs/audit/audit-22-anime-powers.md) · [Movement studies](../../../docs/audit/audit-23-ninja-movement.md) · [Earlier class study and build explorer](../../audit/audit-25-classes-and-talents.md)

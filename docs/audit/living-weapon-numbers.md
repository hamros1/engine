# The living weapon: first version

**Agreed by the user on 19 December 2026 as a first version**, to be changed after playing. [DESIGN.md](../DESIGN.md#the-first-class-the-living-weapon) says what the abilities are; this gives their
numbers and rules. **New** marks what was added after the first agreement. An agent that needs a number or rule that is not here asks.

**Sources.** Cast time, range, cost, cooldown, duration and base damage are read from Spell.dbc and its side tables. Shares of spell power and the speed of a charge are the emulators'
(TrinityCore, CMaNGOS) or already in `data/baseline`. **Ours** marks a number that is not WoW's.

## 1. The pace: bursts, not a trickle

> Approach, burst, impact, recover. A burst lasts 5 to 8 seconds and takes a fifth to a third of a health bar. A kill takes three to five, and each can be answered.

Fast actions, not fast deaths. If one combination killed, whoever began would win, and nobody could say why they lost.

## 2. Both specs

| Ability | WoW spell | Start with | Ours |
|---|---|---|---|
| Lunge | Feral Charge 16979 | 8 to 25 yards, 15 s cooldown, no global cooldown, 42 yards a second | Free. No root and no interrupt. **New:** the caster's pulls it 15 yards *away* from the target |
| Dash, **new** | Blink 1953 for the 15 s | In the direction of movement. Does not free from stuns | 8 yards in 0.25 s, no global cooldown |
| Harden | Anti-Magic Shell 48707 for the 5 s, Ice Barrier 43039 for the 30 s cooldown, Barkskin 22812 for use while stunned | Absorbs all schools, no global cooldown, usable while stunned | Fixed 5,700 absorb, free, physical school, cannot be silenced |
| Strain | Rage, which also fills from damage dealt and taken | 0 to 100, starts at 0 | 1 for each 1% of the target's maximum health dealt, 1 for each 1% of one's own lost. No decay. The ultimate costs all 100 |

Both have 100 Strain when an even duel is half over. With Dash, a spec has eight buttons and an ultimate. Dash belongs to movement, like the jump, so it gets a key
there and no place on the bar.

## 3. Melee

**Energy:** 100, and 20 a second. Ours: WoW gives 10. No combo points. **Auto attacks do half of WoW's damage.** Ours: they are a trickle, and the abilities should count.

| Ability | WoW spell | Start with | Ours |
|---|---|---|---|
| Slash | Sinister Strike 48638 | Weapon damage + 180 | 35 energy. WoW's 45 until the first play test |
| Rend | Rake 48574 | 40 energy, 176 + 1% of attack power, then 358 every 3 s for 9 s + 18% of attack power over the whole time | |
| Impale | Slam 47475 and its hit 50783 | 1.5 s wind-up. Movement stops it, taking damage does not delay it and Lash cannot interrupt it | Normalized weapon damage + 4,500, 35 energy, 6 s cooldown. The 5-yard throw comes later |
| Bind | The root of Feral Charge 45334 | 4 s, melee range, root diminishing returns. Physical school with the spell hit roll (Spell.dbc, defence type 1) | 25 energy, 25 s cooldown, 1 s global cooldown |
| Lash | Kick 1766 | 25 energy, 10 s cooldown, locks the school for 5 s, no global cooldown | |
| Overgrowth | Bestial Wrath 19574 for + 50% damage; Recklessness 1719 for + 20% damage taken and 12 s | | The combination. Paid with Strain |

**Proc, new:** each Slash on a target with Rend gives a stack for 10 s. At three the next Impale has no wind-up. Like Maelstrom Weapon.

## 4. Caster

**Mana**, as WoW's mage.

| Ability | WoW spell | Start with | Ours |
|---|---|---|---|
| Shard | Ice Lance 42914 | Instant, 30 yards, 6% of base mana | 498 to 575 + 0.32175 of spell power in Shard's own row (Ice Lance times 2.25, rounded). Stores 3, one comes back every 3 s |
| Infest | Corruption 47813 | Instant, 30 yards, 14%, for 18 s, every 3 s | 270 + 0.3 of spell power each time. WoW's 180 + 0.2, times 1.5 |
| Beam | Fireball 42833 | 35 yards, 19% | 1,332 to 1,698 + 1.5 of spell power, WoW's times 1.5. 2.5 s cast instead of 3.5, 8 s cooldown. Arrives at once |
| Burst | Blast Wave 42945 | 10 yards around, 7%, 30 s cooldown, slows by 50% for 6 s | 1,570 to 1,850 + 0.2895 of spell power: WoW's damage and the share of our Frost Nova, times 1.5 |
| Pin | Shadowfury 47847 for range, cost and cooldowns, Impact 12355 for the 2 s | Instant, 30 yards, 27%, 20 s cooldown, stun diminishing returns. The 500 ms global cooldown becomes 1 s at the existing minimum | One target, no damage |
| Open Core | Pyroblast 42891 | 5 s cast, 35 yards, 1,190 to 1,510 + 1.15 | Damage doubled, paid with Strain when it fires. **New:** throws the target back 10 yards |

**Proc, new:** each Shard on a target with Infest gives a stack for 10 s. At three Beam is ready again and the next one charges twice as fast. Like Hot Streak.
**After a death, new:** whoever dies with Infest passes it to the nearest of their allies within 10 yards, for the full 18 s. Like Necrotic Plague 70337. The distance is ours.
**Luck, new:** each tick of Infest has a chance of 10% to give a Shard back. Ours.

**Schools.** The melee abilities and Harden are physical. Beam and Open Core are arcane. Shard, Infest, Burst and Pin are nature.
Lash then locks the beams and leaves the shards. With one school a single interrupt would silence the caster.

## 5. Stats

- Each spec has fixed stats: those of our season 8 rogue and mage, **without resilience**. Nothing is collected.
  Resilience took 30% off all damage and cancelled the 50% of critical hits. The user removed it on 19 December 2026 after the first play test.
- **New:** a critical hit adds 50% for everyone. For spells that is WoW's number; its melee hits add 100%.
- Choices come from talents. Points for haste, critical hits or health may come later, since they multiply the builds that must be tested.

## 6. Talents

| Talent | WoW spell | Start with |
|---|---|---|
| Lunge has two charges | None in 3.3.5a | 2 charges, 15 s each. Ours |
| Lunge slows | Dazed 50259 | 50% for 3 s |
| Caster: Lunge to an ally | Intervene 3411 | 8 to 25 yards |
| Caster: Lunge has two charges, **new** | None in 3.3.5a | In place of "away from an enemy", which it now always does |
| Impale is faster | Improved Slam 12862 | 0.5 s less |
| Impale hits harder on bleeding targets | Rend and Tear 51269 | + 20% |
| Beam can be charged while moving | None in 3.3.5a | Ours |
| Beam hits harder on infested targets | Fire and Brimstone 47270 | + 10% |
| Harden heals | None close | 5% of maximum health. Ours |
| When an opponent breaks Harden, the next Impale has no wind-up. **Changed on 19 December 2026,** was "hurts attackers", which did nothing against a caster | Shield of Runes 62274, 62277 | Within 10 s, once. Only when the absorb is used up, not when the 5 s are over. Ours |
| Harden stops interrupts | Aura Mastery 31821 | While Harden lasts |
| Burst roots instead of slowing | Frost Nova 42917 | 8 s, ends after some damage, diminishing returns |

## 7. What it comes to

**After two play tests** ("too slow, nothing does much damage", then "feels dead, the caster's spells barely do anything"). On paper, after armour, before misses and critical hits. Melee: 29,434 health, 4,677 attack power. Caster: 26,953 health, 2,984 spell power, 24% haste.

| Burst | Takes | Of the other's health | Answers |
|---|---|---|---|
| Lunge, Rend, Slash, Slash, Impale | 4.5 s | 39% | Harden; Dash or Pin during the wind-up |
| Lunge, Rend, Slash three times, Impale without wind-up | 5 s | 46% | Harden at two stacks |
| The first one with Overgrowth | 4.5 s | 58% | Keep away for 12 s, or strike back: it takes 20% more |
| Infest, Pin, Beam, three Shards | 7 s | 45% | Lash the Beam, Harden, a pillar |
| The same and the Beam that the stacks give | 8 s | 63% | Harden at two stacks |
| Open Core alone | 4 s | 32% | Lash, Pin, a pillar |

- **Nearly every row is above the goal of a third in section 1.** The user accepted that on 19 December 2026 for what is built now. When procs, Lunge and the ultimates
  arrive, lower the damage again.
- Harden absorbs about 20% of a health bar, half of an ordinary burst. **The fight is about making the other use it, and bursting again before it is back.**
- Pin lasts 2 s and Beam takes 2 s, but Beam can only begin 1 s after Pin, so there is a second to answer.
- **What is built, simulated** on the real rules, 100 fights each, against a target that stays in range and does nothing:

| | Standing still, before | Now | Without Impale or Beam, before | Now |
|---|---|---|---|---|
| Melee kills caster | 24 s | 13 s | 37 s | 18 s |
| Caster kills melee | 42 s | 14 s | 63 s | 18 s |

- A normal Impale takes 19% of a caster's health, Beam 20% of a melee's, Shard 5%, a tick of Infest 4%. Critical hits add half of that.

### Part 3 measurements, 20 December 2026

Same driver before (06069dd) and after, 100 fights **per case** on the real free rows, seeds 1–100.
The earlier measurements above used a different driver. Level 80, first match mode, facing each other
three yards apart at (−3, −3, 0) and (0, −3, 0). Both stand still. Before each step take the first legal
action in the following order. No early queue. The rules start auto attacks as usual.

- Melee uses Rend if missing, then Impale, then Slash. Caster uses Infest if missing, then Beam, Burst, Shard.
- For the two omission runs skip the named ability. In the Lash run the melee asks for Lash on the first
  step it can while Beam is casting, including the first Beam. Try again on every eligible step. Keep
  misses, automatic swings, pushback and school locks. In the other runs the target does nothing.
- Kill time is the median of the two middle step counts divided by 60. Burst is the most health
  the victim actually lost in any 300 consecutive steps across all 100 fights, excluding absorbs and
  overkill. These are measurements of the new rules with all damage rows unchanged.

| Attacker | Median seconds before | After | Largest 5 s before | After |
|---|---:|---:|---:|---:|
| Melee | 11.633 | 11.533 | 18,625 | 19,449 |
| Melee without Impale | 18.017 | 17.825 | 14,321 | 13,709 |
| Caster | 14.117 | 13.683 | 20,829 | 20,414 |
| Caster against Lash | 16.800 | 18.017 | 18,617 | 18,241 |
| Caster without Beam | 17.417 | 26.633 | 13,659 | 12,339 |

## 8. Drama

A big moment needs quiet ones around it. Only big hits shake, freeze or shout. The user chose five on 19 December 2026. The numbers are ours.

| | Rule |
|---|---|
| **Hits that move you** | Impale throws the target back 5 yards, Open Core 10. A wall stops it, without extra damage |
| **Transformation** | Overgrowth changes the body for as long as it lasts |
| **Last stand** | Once a round, on falling below 25% health and surviving: Strain fills twice as fast for 10 s. No extra damage or health, so it offers a chance and does not turn the fight by itself |
| **Clash** | When Impale or Beam would land while the target is within 0.25 s of finishing its own against the attacker, both are cancelled and both are thrown back 5 yards. The cooldowns and energy are spent. Open Core breaks through, and an Impale without wind-up does not clash |
| **A real finish** | The last blow of a round, see below |

The server decides a clash at the moment the first one lands, so nothing has to wait for the other.

**What is seen and heard**

| Moment | What is seen and heard |
|---|---|
| Wind-up of Impale, Beam, Open Core | The weapon grows or the core brightens over the whole wind-up. The sound rises and goes silent just before the strike |
| Stacks | Main hand, both hands, then larger lights on both. At three the owner also sees a gold border on the matching button |
| Big hit | Flash, the animation of both stands still for a moment, a small shake for those two players, the body is thrown back |
| Strain at 25, 50, 75 and 100 | The body grows a step: more tendrils or crystals, a little more glow. The opponent reads the ultimate from it. Like Blood Power 72371 |
| Overgrowth | The body changes within 0.5 s, the ground cracks, everybody near hears it. It stays visible while it lasts |
| Harden | Plates close over the skin, and break when the absorb is used up |
| Last stand | The living weapon wakes: a pulse through the whole body and a heartbeat. The opponent sees it too |
| Clash | A bright flash between both, a metallic crash, both slide back |
| The last blow | An animation and a sound of its own and a short pause. Only at the end of a round, never during a 6v6 |

**Rules for effects.** They say something about the fight or they are left out. A body stays recognisable behind them. Each spec has its colour; friend or enemy stays with circle and bars.
Freezing and shaking happen only on the screen: the server and the rules never wait, and control is never taken away. Shaking can be turned down, since it makes some people ill.

Last stand and clash change who wins, so each is added and played alone, last. If one feels unfair, it goes. **Not thought through yet:** an escape from stuns, as
WoW's PvP trinket, and breakable arenas.

## 9. What is missing

**Step 4d1, first part, agreed on 19 December 2026.** Keep WoW's rows unchanged. Both sets load the new rows from
`data/classes` using `adds` in `content_sets` ([GAMEPLAY §6](../../GAMEPLAY.md#6-the-tables-around-spells)). Until specs exist,
`living_weapon_melee` and `living_weapon_caster` are temporary class rows. Use the existing Rogue and Mage bodies
and equipment respectively. The melee holds the sword and dagger on the free mannequin. Keep the existing Rogue and Mage results.

The approved spell keys have the prefix `living_weapon_` followed by the lower-case ability name.
Include `living_weapon_shard`. There is no `living_weapon_strikes` tag. The existing buttons supply the
stand-in pictures, motions and sounds, including impacts where present.

| Key | Melee | Stand-in | Caster | Stand-in |
|---|---|---|---|---|
| 1 | Slash | Sinister Strike | Shard | Ice Lance |
| 2 | Rend | Rupture | Infest | Ice Lance with the Wound Poison picture |
| 3 | Impale | Eviscerate picture, main-hand thrust, its drawn-back pose held during the wind-up | Beam | Fireball |
| 4 | Bind | Kidney Shot | Burst | Frost Nova |
| 5 | Lash | Kick | Pin | Counterspell |
| 6 | Harden | Ice Barrier | Harden | Ice Barrier |

The user chose **two passives**.

- `living_weapon_melee_training` doubles energy regeneration (Vitality 61329's kind, +100% ours), halves both
  hands' auto attack damage (our percentage aura) and changes physical critical damage.
- `living_weapon_caster_training` changes only physical critical damage. Its dagger keeps full auto attack damage.

WoW's aura 163 changes total critical damage by school on swings and abilities. Both passives use −25% physical
so 200% × 0.75 = 150% (ours). Magic already gives 150%. Shard has no passive multiplier.
[Tests on the real rows](../../apps/studio/test/engine/apps/studio/test/livingweapon.d) check a critical sword swing
and Slash for melee and a critical dagger hit and Shard for caster.
Both parts of Rend ignore armour. Harden uses the attribute for casting while stunned.

Read in the 3.3.5a client, `Object/ObjectClient/Unit_C.cpp`, `CGUnit_C::CheckAndReportSpellInhibitFlags`
(attribute ExE, bit 0x8). For the server, TrinityCore's `Entities/Unit/Unit.cpp` applies aura 163 to the whole
critical hit in `CalculateMeleeDamage` and `CalculateSpellDamageTaken`. `Spells/SpellMgr.cpp` marks bleeds
to ignore armour, checked in `Unit::IsDamageReducedByArmor`.

Keep throws, Strain, movement abilities, ultimates and talents for later. Part 2A adds only Beam and Impale visuals.

| Needed | For | New |
|---|---|---|
| Effects in the world: glow on a body part, flash, beam, trail, cracks | Section 8 | Part 2A draws untextured shapes from [visual kits](audit-11-feel.md#living-weapon-step-4d1-part-2a) for aim, launch and impact |
| A power that fills by damage | Strain | The table `power_gains` of GAMEPLAY §6 |
| Being moved: pulled, dashing, thrown back | Lunge, Dash, Impale, Open Core | One kind of movement that client and server compute alike. The hardest part, with 100 ms delay |
| Something that happens once below a share of health; two casts that cancel each other | Last stand, clash | One kind each |
| Choosing spec and talents | Both specs | Tables `specs` and `talents`, the choice in the messages, a check by the server |
| A bleed or an own aura on the target; one spell for another; casting while moving; immunity to interrupts; something that happens when an absorb is used up; healing oneself | Talents, procs | One kind each |

**Order.** It can be played after each step. Changed by the user on 19 December 2026 after the second play test: the rhythm comes before the ultimates.

1. Built for play testing. Slash, Rend, Impale, Bind, Lash, Shard without stored uses, Infest, Beam, Burst, Pin, Harden and the two training passives.
2. Effects that can be seen: shots that fly, a glow while charging, a flash on impact, stacks and Harden.
3. The rhythm: both procs, stored Shards, and Infest after a death. Then [ability tooltips](tooltips.md), so that the new rules can be read in the game.
4. Lunge, Dash and being thrown back.
5. Strain, with the body that shows it, and both ultimates, with the transformation.
6. Last stand. Then, after playing with it, the clash.
7. Specs and talents.

### Part 3 decisions, 20 December 2026

All the following rules and numbers are ours. The WoW client reads aura counts in
`Object/ObjectClient/Unit_C.cpp` (`CGUnit_C::OnAuraUpdate`, `GetAuraStackCount`) and handles a cleared
cooldown in `Magic/MagicClient/Spell_C.cpp` (`Packet_Group_31`, `Spell_C_ModifyCooldown`).
`Ui/SpellBookFrame_Scripts.cpp` (`Script_GetSpellCount`) counts reagents. Stored casts are our addition.

Spell.dbc gives Maelstrom Weapon 53817 five 20% steps over 30 s. Hot Streak 48108 gives an instant
Pyroblast for 10 s after qualifying criticals. See TrinityCore's `SpellAuras.cpp` (`Aura::ModStackAmount`,
including refresh at the cap), `spell_shaman.cpp` (`spell_sha_maelstrom_weapon::HandleBonus`) and
`spell_mage.cpp` (`spell_mage_hot_streak::HandleProc`), also AzerothCore for the latter.
Necrotic Plague 70337 gains strength and can jump on expiry too. CMaNGOS's `boss_the_lich_king.cpp`
initial target selection alone does not establish a jump rule.

- Slash into own Rend and Shard into own Infest check at contact before damage. A killing or fully
  absorbed hit counts. Miss, dodge, parry and immunity do not. Each refreshes all stacks to 10 s, even
  at three. The bonus applies once at three. Impale becomes instant, including while moving, with
  unchanged cost, global cooldown, 6 s cooldown and contact effects. Beam takes half time with haste,
  and reaching three clears its cooldown once. Launch spends a bonus present at cast start even on a
  miss. Cancelling and interrupts keep it. Expiry during the cast does not change its speed.
- Our lights measure 0.25 yards at one or two stacks and 0.45 at three. The gold border follows the
  timing of the later client in audit 21. It starts over 0.7 s, loops once per second and stops at
  once. A refresh at three keeps the loop going. No new picture or sound.
- Shard starts with three uses. Regain one every 3 s in series and roll 10% at each Infest tick.
  At full, extra gains are lost and the timer stops. Empty uses the normal queue. Even a miss spends one.
- Each Infest on a dying unit jumps independently, including from dead casters. Nearest living ally of
  the victim within 10 yards in clear sight, lowest id on ties. Refresh that caster's copy if present.
  Keep amounts without rolls. Restart the full 18 s, first tick after 3 s. Further deaths can pass it on.

### Shared tendril at ordinary cost

Experiment of 21 December 2026. Compare with `b556010`, where both actions are independent. In this experiment
Bind and Lash each still cost 25 Energy. Launching Lash releases the attacker's
own Bind even against another opponent, after a fake or on a miss. It does
not release other roots. An actual interruption still needs a landed Lash on a
live, silenceable cast. Slash, Lunge, Pin and the two cooldowns stay unchanged.
No free interrupt, retrieval by Slash or delayed Pin here.

WoW's Spell.dbc supplies the root from 45334 and the interrupt from 1766 (§3).
In Magic/MagicClient/Spell_C.cpp, Packet_SMSG_SPELL_FAILURE and
PendingSpellCast::OnSpellGo separate failure from launch with hit and miss lists.
Object/ObjectClient/Unit_C.cpp CGUnit_C::OnAuraUpdate processes slot changes.
TrinityCore and AzerothCore check the running spell in Spells/SpellEffects.cpp
Spell::EffectInterruptCast and can filter removal by source in Entities/Unit/Unit.cpp
Unit::RemoveAurasDueToSpell. The link between abilities and its launch timing are ours.

A fresh Lash before movement can free a step or a jump on that tick. With
Space and Beam together, Beam first starts while rooted and can be interrupted
before takeoff. Lash first frees the jump and Beam then fails for movement.
Another fighter's root still prevents takeoff. A queued Lash that starts after
movement can first free the next step. No commands were reordered.

Try cancelling Beam before Lash, finishing Beam if the attacker keeps the hold,
and using Lash first then Bind in the same step. Reject the idea if reversing
the order always avoids the decision or players cannot tell who was released.

## 10. Not checked

- The opening combinations in §7 which need Lunge or ultimates are still on paper. Part 3 has run through the server.
- **Several against one.** Three ordinary bursts at once take two thirds of a health bar. Needs its own test in 3v3.
- How often a clash happens with 100 ms delay, and whether a player can aim for one or it is luck.
- Whether being thrown back helps or disturbs the melee, which has to get close again.
- Lunge to an ally does nothing in 1v1.
- The emulators' speed of a charge has a comment that says it is assumed.

### Part 4, both Lunges, 21 December 2026

Spell 16979, SpellRange 95 gives 8–25 yards. Cooldown 15 s, global recovery 0.
The speed field is zero. TrinityCore Spell::CheckCast checks restrictions and a path.
TrinityCore and AzerothCore Spell::EffectCharge use SPEED_CHARGE (42 yd/s) as a fallback.
CMaNGOS uses BASE_CHARGE_SPEED 27. Keep the agreed 42 for both. See audit 3 for the client.
Our rules use centre distances, enemy in front and sight, no cost, no root, no interrupt,
no attack and no combat entry. Melee stops one existing combat reach (1.5 yd) short of
the original horizontal position. Caster goes 15 yd away. No tracking, even at 25 yd.
The 8 yd minimum applies to both. After melee closes, the caster must make space first.
Button 7 and Sprint placeholders are ours. Dash and throwing a victim remain separate.

### Part 4, Dash

Hampus approved F, outside the bar, for both specs. One spell (70, ours), physical,
free, no global recovery. The 15 s cooldown comes from Blink 1953. Its Spell.dbc
effect 29 and target 55 give a forward teleport. TrinityCore and AzerothCore
SpellEffects.cpp Spell::EffectLeap and CMaNGOS Spell::EffectLeapForward use a
destination teleport. Blink's global recovery and removal of stuns and bonds do
not apply here. Eight horizontal yards in 0.25 s (32 yd/s), the movement key,
direction choice and grounded rules are ours. Stationary presses fail. A queued
press retains its direction. Use Sprint's sound temporarily.

WoW Object/MovementShared.cpp CMovementShared::CalcDirection builds a facing basis.
Object/Movement.cpp CMovement_C::OnSpline, ApplyMovement and OnSplineStop separate a
timed path from its execution. Our fixed-step sweep and owner replay remain shared
with Lunge. No extra speed for diagonal input, no tracking and no steering in travel.


### Studio practice opponent

Studio drill approved on 21 December 2026. The ordinary caster tries to draw an
interrupt in melee reach. Pick a feint for 33% of started casts. For a feint,
choose a step between 40% and 70% inclusive. Both are our practice
values, in the practice row. Use the actual cast length after haste and bonuses.
Check progress against the current end each step, so pushback moves the cue.
The partner can back away and answer with its ordinary instant during downtime.
Its own random stream continues across rematches and never advances the combat
stream. Reset the attempt with the match. Live starts vary and scripts repeat.

In the 3.3.5a client, Magic/MagicClient/Spell_C.cpp Spell_C_StopCasting asks
to cancel the active cast. In Handlers/SpellHandler.cpp, TrinityCore and
AzerothCore WorldSession::HandleCancelCastOpcode both check a running spell.
AzerothCore also clears its queue. Studio uses our existing StopCasting with
the actual request number. The opponent has no way to change the queue, end
the other player's cast directly or force a hit. The feint policy is ours.

### Part 4, Impale knockback in shared simulation

Both versions retain one normalized strike, 35 Energy, 1.5 s global cooldown and
6 s personal cooldown. On surviving contact the existing weapon damage row also
moves the victim up to 5 yd away. Ours, 30 yd/s horizontally, half a yard per
step for ten steps on clear ground. No lift or wall damage. At 2 yd the final
gap of 7 yd is short of Lunge. At 4.75 it reaches 9.75. An uninterrupted shielded
contact still pushes. Root or stun blocks it. A jump does not.
See [the movement rule](../../GAMEPLAY.md#forced-movement-on-direct-damage-ours).
Both sets load these three fields on living_weapon_impale_1. Studio force.d
uses those rows directly. The flinch comparison in effects.d covers the
open hit, Beam and a flush wall. forceonline.d checks positions, footsteps,
landing, control and follow-ups through both connections.

#### Same-step cast order

On tick 9 three actors retry Dash, ordinary Impale against that actor and
Bind against the same actor. Dash pays on 9 through tick 909. Bind ends the
path on 9. The 1,500 ms wind-up ends on 99, so its possible force cannot
reorder the earlier retries. Three stacks instead give an effective zero
cast time. Only a genuine competing impact can defer the travel decision.

# The living weapon: numbers and rules

What each ability of the living weapon does today, the WoW spell behind it, and which numbers are ours. [DESIGN.md](../DESIGN.md#the-first-class-the-living-weapon) says what the user agreed to.
The rows are in `data/classes`, which only the content set `free` loads (`data/content_sets.txt`). **Not built:** talents, the choice of a spec, last stand, the last blow. They are marked below.

**Agreed by the user on 19 December 2026 as a first version**, to be changed after playing. If a number or rule is missing here, ask the user.

**Sources.** Cast time, range, cost, cooldown, duration and base damage come from Spell.dbc and its side tables. Shares of spell power and the speed of a charge come from the emulators (TrinityCore `41e42a9`, AzerothCore `ad589e5`, CMaNGOS `3d7766e`).
**Ours** marks a number that is not WoW's. All rows are for level 80.

## 1. The pace: bursts, not a trickle

> Approach, burst, impact, recover. A burst lasts 5 to 8 seconds and takes a fifth to a third of a health bar. A kill takes three to five, and each can be answered.

Fast actions, not fast deaths. If one combination killed, whoever began would win, and nobody could say why they lost. [Section 7](#7-what-it-comes-to) shows that today's bursts are above this goal.

## 2. Both specs

| Ability | Key | WoW spell | From WoW | Ours |
|---|---|---|---|---|
| Lunge | 7 | Feral Charge 16979 | Up to 25 yards, 15 s cooldown, no global cooldown | Free, no damage or interrupt. Melee: **from 5 yards**, waits 0.15 s for the tendril, then holds the enemy until the landing, also out of a jump, 1.5 yards short of where the target stood. Caster: **no minimum**, 15 yards straight away from the target in 0.45 s, holds nobody |
| Dash | F | Blink 1953 for the 15 s | 15 s cooldown | 8 yards in 0.25 s (32 yards a second) in the direction of the movement keys. Free, physical, no global cooldown. Does not free from stuns or roots |
| Harden | 6 | Anti-Magic Shell 48707 for the 5 s, Ice Barrier 43039 for the 30 s cooldown, Barkskin 22812 for use while stunned | Absorbs all schools, usable while stunned | **1,425 for each growth left, and uses them all**: 5,700 with four. Needs one. No global cooldown, physical, so it cannot be silenced. **Broken, it leaves three pieces** 3.5 yards away for 8 s: a growth for the owner, nothing for an enemy who treads on them |
| Strain | | Rage, which also fills from damage dealt and taken | | See below |

<a id="part-4-both-lunges-21-december-2026"></a><a id="part-4-dash"></a>
**Lunge and Dash.** Lunge measures from centre to centre (`centreRange`) and needs the enemy in front and in sight. It goes to or from the place where the target stood at launch and never follows. 42 yards a second is TrinityCore's and AzerothCore's fallback `SPEED_CHARGE`; WoW's own speed field is zero, and CMaNGOS uses 27.
WoW's Blink teleports (effect 29, target 55; `Spell::EffectLeap`, in CMaNGOS `EffectLeapForward`). Our Dash is a path with collision. Without a direction it fails, and a queued press keeps its direction.
Both need solid ground and stop at walls, ledges and deep water. The rules of travel are in [movement](movement-foundation.md#travel).

**Strain.** 0 to 100. **A round begins with 50** (the user, 21 December 2026: in a duel the ultimate came too late), and death empties it. One point for each 1% of an enemy's maximum health dealt and one for each 1% of one's own lost, the same for both specs (`power_gains.txt`). Health really lost counts, also by auto attacks and bleeds.
What one's own shield absorbs counts half, for its owner only (ours, 22 December 2026; WoW's Anti-Magic Shell fills runic power so). Overkill and misses give nothing. Fractions are kept, except at 100. No decay. The ultimate costs all 100. Both have 100 when an even duel is a quarter over.
The owner sees points; others see quarters at 25, 50, 75 and 100, on the body as tendrils or a light in the chest. Key 8 lights up at 100.
The emulators' `RewardRage` differ on small hits and absorbs, so the formula is ours.

## 3. Melee

**Made again on 22 December 2026.** What is below and in section 6 about the melee's Slash, Impale, Overgrowth, procs and talents is **how it was**. Today: [PLANS §13](../PLANS.md#13-page-the-living-weapons-melee-made-again-agreed-on-22-december-2026) with the changes of [§16](../PLANS.md#16-page-both-melees-setup-and-then-burst-agreed-on-22-december-2026) (Bind is gone, Bone Forest stuns), and the rows in `data/classes`. All its numbers are ours.
Not on that page, chosen while building: a stack of Surprise goes with the first of buttons 1 to 3; Haul and Rupture have cooldowns of their own beside Rend; under Blood Vow Slash now costs health, because it has stored uses; while Overgrowth lasts, damage dealt or taken gives no Strain; its own 30% also counts for Last Bite, so 100 Strain are 52,000 before Force and not 40,000; Bore breaks Harden first, so Thorns do not answer it; Grind used again adds its bites to those that are left; four growths turn amber on the forearms, since only their owner sees the living blade; and three inner spells, `grind_bite`, `bone_hit` and `thorns_hit`, which only carry the hits of Grind, Bone Forest and Thorns.

**Growths** (ours, working name): 4, one back every 4 s. A Slash that hits brings the next 1 s closer. No combo points. **Auto attacks do half of WoW's damage.** Ours: they are a trickle, and the abilities should count.

| Key | Ability | WoW spell | From WoW | Ours |
|---|---|---|---|---|
| 1 | Slash | Sinister Strike 48638 | Weapon damage + 180, 1 s global cooldown | Free |
| 2 | Rend | Rake 48574 | 176 + 1% of attack power, then 358 + 6% of attack power every 3 s for 9 s. Ignores armour | Free |
| 3 | Impale | Slam 47475 and its hit 50783 | 1.5 s wind-up and global cooldown. Movement stops it; damage does not delay it and Lash cannot stop it | Normalized weapon damage + 4,500, 2 growths, 6 s cooldown, throws the target back 5 yards. **Against a wall** 1,200 physical damage and 1 s stun, in the stun's diminishing returns |
| 4 | Bind | The root of Feral Charge, 45334 | 4 s root, melee range, root diminishing returns, physical with the spell hit roll | 1 growth, 25 s cooldown, 1 s global cooldown |
| 5 | Lash | Kick 1766 | 10 s cooldown, locks the school for 5 s, no global cooldown | 1 growth |
| 8 | Overgrowth | Bestial Wrath 19574 (aura 79) for more damage, there 50%; Recklessness 1719 (aura 87) for + 20% damage taken, 12 s and the 1.5 s global cooldown | | The combination, for all schools, with 30% (50% until 22 December 2026). Costs 100 Strain, no cooldown. **Grabs** whoever is 8 to 20 yards away and in sight, each opponent once, looked for every 0.1 s, at 30 yards a second, up to 1.5 yards. Death Grip 49576 pulls with effect 124 |

- A growth that was spent does not come back on a miss, dodge or parry.
- **Bind and Lash are independent.** Lash does not release Bind.
- **Overgrowth** is instant and cannot be cancelled. A second one replaces the first. A Rend that already runs keeps its damage. No immunity to stuns.
- **Proc, ours:** each Slash on a target with one's own Rend gives a stack for 10 s. At three the next Impale has no wind-up, also while moving. Like Maelstrom Weapon 53817.

## 4. Caster

**Growths,** as the melee, but one back every 3 s. Shard, Burst and Pin cost 1. Infest and Beam are free.

| Key | Ability | WoW spell | From WoW | Ours |
|---|---|---|---|---|
| 1 | Shard | Ice Lance 42914 | Instant, 30 yards, flies 38 yards a second | 498 to 575 + 0.32175 of spell power (Ice Lance times 2.25). Stores 3, one comes back every 3 s |
| 2 | Infest | Corruption 47813 | Instant, 30 yards, for 18 s, every 3 s | 270 + 0.3 of spell power each time (WoW's 180 + 0.2, times 1.5) |
| 3 | Beam | Fireball 42833 | 35 yards | 1,332 to 1,698 + 1.5 of spell power (times 1.5). 2.5 s cast instead of 3.5, 8 s cooldown, arrives at once |
| 4 | Burst | Blast Wave 42945 | 10 yards around, 30 s cooldown, slows by 50% for 6 s | 1,570 to 1,850 + 0.2895 of spell power: WoW's damage and Frost Nova 42917's share, times 1.5. No knockback |
| 5 | Pin | Shadowfury 47847 for range, cost and cooldown, Impact 12355 for the 2 s | Instant, 30 yards, 20 s cooldown, stun diminishing returns. Its 0.5 s global cooldown becomes 1 s, our minimum | One target, no damage |
| 8 | Open Core | Pyroblast 42891 | 4 s cast (WoW's 5), the target within 35 yards when the line locks | 2,380 to 3,020 + 2.3 of spell power, **twice** WoW's 1,190 to 1,510 + 1.15, without its burn. Arcane, 100 Strain, no cooldown, arrives at once, throws back 10 yards. Hits **every enemy in a line** 4 yards wide and 35 long, which lies still for the last second |

- **Open Core** pays when it fires. Moving or Lash ends it, and so does a target out of sight or range when the line locks, one second before the end. The Strain then stays. Lash also locks arcane, so Beam too. Damage delays the cast.
- **Proc, ours:** each Shard on a target with one's own Infest gives a stack for 10 s. At three Beam is ready again and the next one charges twice as fast. Like Hot Streak 48108.
- **After a death, ours:** whoever dies with Infest passes it to the nearest of their allies within 10 yards. Like Necrotic Plague 70337, but always and for the full 18 s.
- **Luck, ours:** each tick of Infest has a chance of 10% to give a Shard back.

**Schools.** The melee abilities, Harden, Lunge and Dash are physical. Beam and Open Core are arcane. Shard, Infest, Burst and Pin are nature. Lash then locks the beams and leaves the shards. With one school a single interrupt would silence the caster.

<a id="part-3-decisions-20-december-2026"></a>
### Exact rules of the procs (ours)

- The stack is checked at contact, before damage. A killing or fully absorbed hit counts. Miss, dodge, parry and immunity do not. Each hit refreshes all stacks to 10 s, also at three.
- Cost, global cooldown and Impale's 6 s cooldown stay. Reaching three clears Beam's cooldown once; a refresh does not.
- The bonus that was there at the start of the cast is spent at launch, even on a miss. Cancelling and interrupts keep it. If it runs out during the cast, the cast keeps its speed.
- Shard gets uses back one after the other. At three, extra ones are lost and the timer stops. A miss spends one.
- Infest passes to the nearest living ally in clear sight, the lowest id if equal, also when its caster is dead. It keeps its damage, replaces that caster's older Infest there, and can be passed on again. First tick after 3 s.

<a id="part-4-impale-knockback-in-shared-simulation"></a>
### Being thrown back (ours)

Impale throws up to 5 yards and Open Core up to 10, straight away from the attacker at 30 yards a second. No lift, and no damage from a wall. A fully absorbed hit still throws. A miss, a rooted or stunned victim, or a wall right behind gives no throw. A jump does not prevent it.
From 2 yards Impale leaves a gap of 7, from 4.75 it leaves 9.75. The melee can Lunge after both, since Lunge starts at 5. WoW's Slam throws nobody. See [forced movement](movement-foundation.md#forced-movement-in-existing-flight) and [GAMEPLAY.md](../../GAMEPLAY.md#forced-movement-on-direct-damage-ours).

<a id="same-step-cast-order"></a>
If a queued Dash or Lunge and a hit that throws are due in the same step, the hit is decided first and the Dash is checked again before it is paid. An Impale that only starts its wind-up in that step does not hold back a Dash.

## 5. Stats

- Each spec has fixed stats: those of our season 8 rogue and mage, **without resilience**. Resilience took 30% off all damage and cancelled the 50% of critical hits. The user removed it on 19 December 2026.
- Melee: 29,434 health, 4,677 attack power. Caster: 26,953 health, 2,984 spell power, 24% haste.
- **Ours:** a critical hit adds 50% for everyone. For spells that is WoW's number; its melee hits add 100%. Aura 163 with − 25% physical does it: 200% × 0.75 = 150%.
- Two passives, chosen by the user. `living_weapon_melee_training`: growths come back a quarter slower than the caster's (4 s, not 3), auto attacks of both hands − 50%, critical damage. `living_weapon_caster_training`: critical damage only, for its dagger.
- Choices come from talents. Points for haste, critical hits or health may come later.

## 6. Talents

**Built 22 December 2026,** except Lunge to an ally. Rows open at 0 s (attack), 20 s (defence) and 40 s (movement): ours. One of two in each row, agreed in [DESIGN.md](../DESIGN.md#the-first-class-the-living-weapon).

| Talent | WoW spell | Start with |
|---|---|---|
| Lunge has two charges (melee, caster) | None in 3.3.5a | 2 charges, 15 s each. Ours |
| Melee: Lunge slows | Dazed 50259 | 50% for 3 s |
| Caster: Lunge to an ally | Intervene 3411 | 8 to 25 yards |
| Impale is faster | Improved Slam 12862 | 0.5 s less |
| Impale hits harder on bleeding targets | Rend and Tear 51269 | + 20% |
| Beam can be charged while moving | None in 3.3.5a | The first 50% of the cast. Ours |
| Beam hits harder on infested targets | Fire and Brimstone 47270 | + 10% |
| Melee: Harden heals | None close | 5% of maximum health. Ours |
| Melee: when an opponent breaks Harden, you get back the Energy that Lash costs | Shield of Runes 62274, 62277 | 1 growth. Only when the absorb is used up, not when the 5 s are over. Ours. The user changed this on 21 December 2026 |
| Caster: Harden stops interrupts | Aura Mastery 31821 | While Harden lasts |
| Caster: Burst roots instead of slowing | Frost Nova 42917 | 8 s, ends after damage of 10% of maximum health, diminishing returns |

**Open:** Lunge to an ally does nothing in 1v1, so the caster's movement row has one choice until there are teams. Steady Armour helps only if Harden is pressed before the cast.

## 7. What it comes to

On paper, after armour, before misses and critical hits:

| Burst | Takes | Of the other's health | Answers |
|---|---|---|---|
| Lunge, Rend, Slash, Slash, Impale | 4.5 s | 39% | Harden; Dash or Pin during the wind-up |
| Lunge, Rend, Slash three times, Impale without wind-up | 5 s | 46% | Harden at two stacks |
| The first one with Overgrowth already running | 4.5 s | 51% | A pillar between you, or strike back: it takes 20% more. Keeping away works once |
| Infest, Pin, Beam, three Shards | 7 s | 45% | Lash the Beam, Harden, a pillar |
| The same and the Beam that the stacks give | 8 s | 63% | Harden at two stacks |
| Open Core alone | 4 s | 32% | Lash, Pin, a pillar |

- **Nearly every row is above the goal of a third in section 1.** The user accepted that on 19 December 2026 for what was built then. The plan was to lower the damage again when procs, Lunge and the ultimates arrive. They have arrived, and the damage is the same. **The user decides.**
- Harden absorbs about 20% of a health bar, half of an ordinary burst. **The fight is about making the other use it, and bursting again before it is back.**
- Pin lasts 2 s and Beam takes 2 s with haste, but Beam can only begin 1 s after Pin, so there is a second to answer.
- One Impale takes 19% of a caster's health, Beam 20% of a melee's, Shard 5%, a tick of Infest 4%. Critical hits add half of that.

<a id="part-3-measurements-20-december-2026"></a>
**Measured on 20 December 2026,** before Lunge, throws and ultimates: 100 fights each on the real rows, seeds 1–100, both standing still three yards apart, the victim doing nothing (or only Lash in that row). The attacker takes the first legal of Rend, Impale, Slash, or of Infest, Beam, Burst, Shard.

| Attacker | Median kill | Most health lost in 5 s |
|---|---:|---:|
| Melee | 11.5 s | 19,449 |
| Melee without Impale | 17.8 s | 13,709 |
| Caster | 13.7 s | 20,414 |
| Caster against Lash whenever ready | 18.0 s | 18,241 |
| Caster without Beam | 26.6 s | 12,339 |

Scripted duels with Overgrowth are in git at `7a7df0b`, in `docs/research/Strain.md`. They say nothing about balance between people.

## 8. Drama

A big moment needs quiet ones around it. Only big hits shake, freeze or shout. The numbers are ours.

| | Rule | State |
|---|---|---|
| **Hits that move you** | Impale throws the target back 5 yards, Open Core 10. A wall stops it with 1,200 damage and a stun of 1 s | Built |
| **Transformation** | Overgrowth changes the body for as long as it lasts | Built with simple shapes |
| **Last stand** | Once a round, on falling below 25% health and surviving: Strain fills twice as fast for 10 s. No extra damage or health | **Not built** |
| **A real finish** | The last blow of a round has an animation and a sound of its own and a short pause. Never during a 6v6 | **Not built** |

**Clash is dropped.** Do not build it. Last stand changes who wins, so it is added and played alone. If it feels unfair, it goes.

**What is to be seen and heard.** The shapes are rows in `visual_kits.txt` and `spell_visuals.txt`; not every row below is complete.

| Moment | What is seen and heard |
|---|---|
| Wind-up of Impale, Beam, Open Core | The weapon grows or the core brightens over the whole wind-up. The sound rises and goes silent just before the strike |
| Stacks | Lights of 0.25 yards at one and two stacks, 0.45 at three, when the owner also sees a gold border on the button ([audit 21](audit-21-button-glow.md)) |
| Big hit | Flash, the animation of both stands still for a moment, a small shake for those two players, the body is thrown back |
| Strain at 25, 50, 75 and 100 | More tendrils or crystals. The opponent reads the ultimate from it. Like Blood Power 72371 |
| Overgrowth | The body changes within 0.5 s, the ground cracks, everybody near hears it. It stays visible while it lasts. The crack is not built |
| Harden | Plates close over the skin, and break when the absorb is used up |
| Last stand | A pulse through the whole body and a heartbeat. The opponent sees it too. **Not built** |

**Rules for effects.** They say something about the fight or they are left out. A body stays recognisable behind them. Each spec has its colour; friend or enemy stays with circle and bars.
Freezing and shaking happen only on the screen: the server never waits, and control is never taken away. Shaking can be turned down, since it makes some people ill.

## 9. What is missing

**Stand-ins.** `living_weapon_melee` and `living_weapon_caster` are temporary class rows until a player can choose a spec. They use the Rogue's and Mage's bodies, stats and weapons. The sword and dagger are test equipment. Pictures and sounds are stand-ins; Lunge and Dash use Sprint's.

**Movements** are in `spell_motions.txt`, so that an opponent can tell the attacks apart. Within a spec all attacks strike differently: Beam with the left hand, Open Core with the right. **Still alike:** the wind-ups of Beam and Open Core, and Burst and Harden. There the effects tell them apart.

| Needed | For |
|---|---|
| Choosing the spec, checked by the server | Both specs as one class |
| Something that happens once below a share of health | Last stand |
| A target that is an ally | Talent, healer |

**Order,** set by the user; it is played after each step. Built: rows, visible effects, procs and stored Shards, tooltips, Lunge, Dash, throws, Strain and both ultimates. Next: see [ROADMAP](../ROADMAP.md). Last stand waits until the user has played with Strain.

<a id="studio-practice-opponent"></a>
**The practice opponent** in Studio (approved 21 December 2026, `practice.txt`, numbers ours) casts Beam within the melee's reach, answers with Shard, and in 33% of casts cancels at 40 to 70% of the real cast time. It uses the ordinary cancel command and its own random numbers, so it never changes the fight's.

**Read in the 3.3.5a client:** `Unit_C.cpp` `CGUnit_C::CheckAndReportSpellInhibitFlags` (attribute ExE, bit 0x8, for casting while stunned), `OnAuraUpdate` and `GetAuraStackCount`; `Spell_C.cpp` `Spell_C_HaveSpellPower`, `Spell_C_CancelAura`, `Spell_C_ModifyCooldown`, `Spell_C_StopCasting`. `Script_GetSpellCount` counts reagents; stored casts are our addition.
**In the emulators:** aura 163 in `Unit::CalculateMeleeDamage` and `CalculateSpellDamageTaken`; bleeds in `SpellMgr.cpp` and `Unit::IsDamageReducedByArmor`; power in `Spell::CheckPower` and `TakePower`; auras that cannot be cancelled in `HandleCancelAuraOpcode`.

## 10. Not checked

- **Several against one.** By section 7, three ordinary bursts at once take more than a whole health bar. Needs its own test in 3v3.
- Duels with both ultimates. The scripted ones had only Overgrowth.
- Whether being thrown back helps or disturbs the melee, which has to get close again.
- Whether the caster gets away too easily now that Lunge works at any distance up to 25 yards.
- An escape from stuns is [open for the user](../DESIGN.md#proposed-not-decided). Breakable arenas are not thought through.

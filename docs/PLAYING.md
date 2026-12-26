# How to play

How to start the game, what every button of every spec does, and at the end [an evening with a friend](#an-evening-with-a-friend). Numbers and reasons: [PLANS.md](PLANS.md) and [GAMEPLAY.md](../GAMEPLAY.md). Where the work stands: [STATUS.md](STATUS.md).


```sh
echo free > local/content.txt
source ~/dlang/dmd-2.114.0/activate
(cd apps/studio && dub --skip-registry=all build --build=release)
apps/studio/studio fight small_arena -5 -3 0 living_weapon_melee living_weapon_caster
```

The first class is yours, the second is the opponent. There are `living_weapon_melee`, `living_weapon_caster`, `living_weapon_healer`, `machine_melee`, `machine_caster`, `curse_melee`, `curse_caster`, `curse_healer`, `psychic_caster` and `psychic_support`. **Two against two:** put `+` between the classes of a side, and the first is you:

```sh
apps/studio/studio fight small_arena -8 0 0 living_weapon_healer+living_weapon_melee machine_melee+living_weapon_caster
```

Narai, the boss, alone: his name stands where the opponent's does.

```sh
apps/studio/studio fight empty_shrine -9 0 0 living_weapon_melee narai
```

 Tab selects, **O** makes the opponent fight, **R** begins again.
**R also reads the numbers again:** change costs, times, damage or movement in `data/classes` or `data/baseline`, save, press R. A mistake keeps the old numbers and is written in the terminal. Texts, pictures, buttons and body movements need a new start.

**Button 1 is never dead** for both melees and for the casters of the living weapon, the curse user and the psychic. Without a stored use, or without what it costs, it is a quick lighter blow until the heavy one is back: **Elbow Blade** (Slash), **Piston Jab** (counts as a Strike, 6 Heat), **Splinter** (Shard), **Nail** (Hex, no mark), **Pebble** (Debris). Each that hits brings your ultimate (8) 1 s closer.

**The living weapon's melee** sets up its great blow with **4, Bone Forest,** which stuns your target, and turns its arms into the next weapon with **0, Change Shape** (blades, whip, drill; stored twice, one back every 8 s). **Surprise:** the first 1, 2 or 3 within 4 s of a change needs no wind-up and cannot be avoided, caught or eaten.

| Key | Blades | Whip | Drill |
|---|---|---|---|
| 1, three stored | **Slash,** leaps from 8 yards. Every third sweeps all around you | **Crack:** everybody in a line of 15 yards, 30% slower for 3 s | **Grind:** five bites in 1.5 s while walking |
| 2 | **Rend,** bleeds for 9 s. The red line and the number on its button say how long still on your target | **Haul,** 20 yards: pulls the enemy 10 yards towards you | **Rupture:** the rest of the bleeding at once, half as much again |
| 3, 10 s | **Impale:** throws 5 yards, and a wall stuns | **Reap:** everybody within 10 yards | **Bore:** breaks a shield first. Keep winding up to 3 s for more, press again to let go |

Button 3 uses **all** your growths, and each makes it stronger. You can walk with its wind-up.

| Key | More for the melee |
|---|---|
| 4, 20 s | **Bone Forest:** after 0.7 s bones break out within 10 yards, 15,000 to everybody there. **Your target is stunned for 2.5 s** (without one inside: whoever is nearest), all others are slowed. They stand for 5 s: press again to step out behind your target among them. Then button 3 counts twice |
| 8 | **Overgrowth,** 100 Strain: as below, but it burns 10 Strain a second, and each ability that draws blood feeds it 8. 20 s at most. Again: **Last Bite,** 400 for each Strain left, half of it heals you |
| Shift+1, 2, 4 | From talents: **Shed Skin** (ends slows, roots and bleeding; the next ability aimed at you within 3 s hits the empty skin), **Flying Cuts**, **Half Monster** |

| Key | Melee | Caster |
|---|---|---|
| 1 | see above | Shard, three stored, usable while moving |
| 2 | see above | Infest, passes on at death |
| 3 | see above | **Beam:** 60,000, **twice that on whoever is stunned or thrown.** Wait for five Shards, then Pin, then Beam: only the short one fits |
| 4 | see above | Burst, slows around you |
| 5 | **Lash** bites for 3 s: the next spell of the enemy is eaten, its cost and cooldown gone. One under way is eaten at once. You get a growth back and an Impale without wind-up (8 s). Beyond 12 yards it tears loose. Escapes are not eaten | **Pin, stuns 2.5 s** |
| 6 | Harden, uses **all** growths and absorbs 14,500 for each. Not during a stun. If it is broken, three pieces lie on the ground for 8 s: each gives you back a growth, and an enemy can tread on it first. **Stored Blows:** 40% of what it took, up to 25,000, goes into an Impale within 6 s | the same, without Stored Blows |
| 7 | Lunge to the enemy, from 5 to 25 yards, and hold them until you land | Lunge 15 yards away from the enemy, up to 25 yards |
| 8 | **Overgrowth**, 100 Strain: 50% more damage dealt and 20% more taken, every 60 s. Tendrils pull back whoever gets 8 to 20 yards away, each once | **Open Core**, 100 Strain, every 60 s: a 4 s cast. In its last second the line on the ground lies still, 4 yards wide and 35 long. Everybody inside is hit very hard and thrown 10 yards back, against a wall as Impale |
| 9 | **Break Free**, 50 Strain, every 40 s: ends a stun on you and throws everybody within 8 yards 8 yards back | the same |
| 0 | | **Tether**, up to 12 yards: 30% slower for 8 s. More than 15 yards apart it snaps for 20,500 damage |
| F and a direction | Dash, 8 yards | the same |

**Every class:** one **Vow** of eleven, sworn under Spirits in the window that N opens. In Studio alone, without a server: choose it there and press R. Your five stats stand at the top of Talents in the same window.

**Six specs** also have a **technique** of their own: N, the last row under Talents. "As it is" leaves the button as it always was. In Studio alone press R after it, online it counts from the next match. Computers use none.

| Spec | Button | Technique |
|---|---|---|
| Living weapon, melee | Lunge, Lash or Overgrowth | **Anchor:** Lunge without a target pulls you to a wall. **Devour:** what Lash eats fills all Growths. **Half Mask:** a shorter Overgrowth for less Strain, every 30 s |
| Machine body, caster | Puppet | **Puppet Strings:** whoever has your Virus walks where you walk, for 2.5 s |
| Curse user, caster | Domain | **Domain without Walls:** twice as wide, cuts every second, but one can walk out |
| Curse user, healer | Return | **In Their Place:** raises a friend who has fallen. You keep a tenth of your health |
| Psychic, caster | Meteor | **Second Star:** two of them, one second apart. Hold the enemy there |
| Psychic, support | Shield | **Vector:** the first ability goes back to whoever used it |

**Shift+1, 2, 4 and 5, from talents, for the last five specs:**

| Spec | Attack | Defence | Movement |
|---|---|---|---|
| Living weapon, caster | **Split Off** (1): a piece of you stands there for 8 s and fires each of your Shards too, for half. Or Hungry Beam | Rooting Burst or Steady Armour | **Burrow** (4): under the ground, up to 12 yards, nothing hits you. Or Twin Lunge |
| Living weapon, healer | Split Off or **Feeding Shard**: Shards heal whoever has your Thread | **Second Heart** (2): heals 5,000 a second within 8 yards, for 8 s. An enemy can crush it. Or Steady Armour | Burrow or Twin Lunge |
| Curse user, caster | **Beast** (1): uses up a mark, runs after the enemy and bites for 20,000. A wall or a Dash shakes it off. Or **Sure Hit**: in your Domain nobody can avoid you, and Hex leaves two marks | **Shared Fate** (2): in your Circle, half of what a marked enemy does to you happens to them too. Or Own Flesh | **Paper Step** (4): 12 yards at once. Or **Paper Bomb**: your Decoy bursts |
| Curse user, healer | Straw Doll (1) or **Reversed Curse**: what you heal beyond full health becomes a shield, 30,000 at most | **Soul Thread** (2): you take 40% of a friend's damage for 6 s. Or Own Flesh | Paper Step or Paper Bomb |
| Psychic, support | **Slam** (1): 25,000, twice that on whoever is stunned or thrown. Or Throw (9 again after Grip) | Field (4) or **Shut Out**: the Dome throws enemies out | Float (2) or Blink (5) |

**Mouse:** click an ability to use it, or a frame to select who it shows.

**Your own keys:** Escape, when there is nothing to cancel, opens a menu with "Character", "Bags", "Spellbook", "Macros", "Key bindings", "Exit Game" and more, each with its key beside it. It closes when a window opens. Online there is also "Logout": back to your character, where the class is chosen. If the server goes away you come there too, and need no password. Click a field and press a key, also a mouse button or with Shift, Ctrl or Alt. Okay keeps the keys in `local/keys.txt`, Cancel and Escape bring the old ones back. The screen names keys as on an American keyboard. Ctrl+S turns the sound off, also when you walk backwards with Ctrl held, until you give it another key.

**Spellbook:** P opens it. Abilities stand by what they are for, from Attack to Always active. The small signs say what else one does: point at a sign to read it. Point at an ability, and those that go with it light up, with "Use this first" or "Then use this". What stands there paler comes from a talent that you do not have, or not yet. Click an ability to use it, or drag it to the bar. With Shift you can also drag from the bar: to another place, or away. What lay there hangs on the pointer until the next click. Each class keeps its own bar in `local/bars.txt`. The two training passives have no name yet, so the book does not show them.

**Focus and yourself:** no key at the start (the user, 23 December 2026: few default keys). "Focus Target" can be given a key, or a macro does it: `/focus`, `/cast [@focus] Pin`, `/cast [@player] Harden`. The focus is a smaller frame that stays when you select somebody else.

**Macros:** click an empty place, write a name and the text, Save, and drag it to the bar. One line for each command: `/cast`, `/stopcasting`, `/target`, `/focus`, `/startattack`. Conditions as in WoW: `/cast [mod:alt,@focus,harm] Shard; Beam` uses Shard on the focus with Alt, and otherwise Beam. There are `mod`, `help`, `harm`, `exists` and `dead`, each also with `no` in front, and `@target`, `@focus`, `@player`. One press uses one ability that shares the global cooldown. They are kept in `local/macros.txt`.

**Machine body** (`machine_melee`): almost everything makes **Heat**, and it cools by 5 a second, for the melee only after 4 s without making any. From 25, 50 and 75 Heat you run, strike and act 10, 20 and 30% faster, and the body glows.
**The caster overheats at 100:** 3 s without abilities or attacks, at half speed. **For the melee an alarm sounds for 2 s:** use Vent or Overdrive, or a Core Shot in its first half second, or you shut down, 2 s stunned and empty.
**The second action bar,** 24 more places down the right edge: Escape, "Second action bar". It begins empty and without keys: drag there from the spellbook, and set its keys under "Key bindings" ("Third Row Button" and "Fourth Row Button"). Kept in `local/second_bar.txt`.
**The size of the interface:** Escape, "Interface size", with - and +. Kept in `local/interface_size.txt`.

The second row of the bar is Shift and 1 to =. A macro with `mod:shift` on 1 to = needs that key taken away first.

| Key | Machine body, melee, under 50 Heat | From 50 Heat | Heat |
|---|---|---|---|
| 1 | Strike, leaps from 8 yards, three stored. Every third one goes off like a shell | **Barrage:** five blows in 1.5 s on everybody in front. Uses two | +14, +20 |
| 2 | Rush, 5 to 20 yards: through the enemy to 6 yards behind. S stops early, for 15 more Heat. A wall stuns you | **Burning Rush:** the path burns for 4 s | +20 |
| 3 | Launcher, 20 yards, a 1.5 s cast that you can walk with. Drags the enemy to you | **Reel:** at once, and pulls you to them | +25 |
| 4 | Hamstring, 50% slower for 8 s | **Shock Palm**, 20 s: a 0.6 s wind-up while walking, then a **stun of 2.5 s**. Then 0 or 7 count twice | +10 |
| 5 | Vent: 500 for each Heat within 8 yards. Leaves three Hot Shells | throws back 8 yards. **At 100 Meltdown:** 700 for each within 10 yards | all, at least 25 |
| 6, 9, F | Reboot (ends slows, roots and stuns, also during a stun, but not its own shutdown; every 40 s), Heat Sink and Dash | the same | Sink +30 if it works |
| 8 | | **Overdrive,** every 60 s: 8 s of 50% more damage, 50% more speed and no Heat. Then 1.5 s without abilities | all |
| 0 | **Pile Bunker**, a 1 s wind-up: 35,000, or 70,000 on a stunned or thrown enemy, and any shield is gone first | the same | +20 |
| 7 | | **Core Shot**, 30 yards, a 1.5 s cast that you can walk with: 500 for each Heat, twice as much on a stunned or thrown enemy. Then no Heat for 3 s | all |
| Shift+1 | From a talent: **Missile Swarm**, six missiles at everybody in sight within 30 yards | the same | +15 |
| Shift+2 | From a talent: **Wire**, to the first wall within 25 yards of where you run | the same | |
| Shift+4, 5 | From talents: **Shed Armour**, **Afterburner** | | |

| Key | Machine body, caster | Heat |
|---|---|---|
| 1 | Wire, up to 25 yards: hurts twice a second for 3 s and slows 30%. You can walk. Looking away, another ability, a wall or an interrupt ends it | +25 |
| 2 | **Virus,** 15 s: what 3 and 4 use up | +15 |
| 3, 10 s | **Overload,** a 1 s cast: 16,000, and 34,000 more with your Virus. **Twice that on whoever is stunned.** Lights your oil under the enemy | +20 |
| 4, 20 s | **Puppet,** 0.8 s while walking: uses up your Virus and **stuns for 2.5 s.** Then Virus again, and Overload | +15 |
| 5 | Glitch: the ability that the enemy used last is jammed for 5 s | +10 |
| 7 | Oil under the enemy for 10 s: slows 50%, and burns once when lit | +10 |
| Shift+1, 2, 4 | From talents: **Railgun** (all Heat, at least 50, in a line), **Smoke** (nobody aims in or out), **Camouflage** (unseen for 4 s) | |
| 8 | **System Crash**, every 60 s, a 2 s cast: nobody within 12 yards can act for 3 s | all, at least 50 |
| 9 | Flash, 15 yards: who looks at you reaches only 8 yards for 4 s. Turn away from it | +10 |
| 0 | Field: absorbs 45,000 for 8 s, gone when an enemy comes within reach | +10 |
| 6, F | Reboot and Dash, as the melee | |

**Curse user:** abilities leave **marks** on the enemy, up to five, for 20 s. They hurt a little by themselves, and one ability sets them all off. Those of the melee also slow, 8% each and 40% with five. Each mark that is used up gives 15 **Malice**, and 100 pay for the ultimate.

| Key | Curse user, melee | Curse user, caster |
|---|---|---|
| 1, three stored | Cut: leaps from 8 yards, a mark, two on whoever is casting. **Second Impact:** after 0.5 s a weaker blow | Hex: a mark, up to 30 yards, two on whoever is casting |
| 2, 10 s | **Execute,** 0.8 s while walking: every mark is a line on somebody who is **already dead**. Cut, Chain and Straw Doll add more, up to ten. Cut is **Hundred Cuts** meanwhile: twice a second, 6,000 and a line each, for no stored use. After 4 s, or when you press again, all open for 8,000 each | **Command,** 1 s: whoever runs may not move, whoever stands may not act, for 3 s. Disobeyed, all marks go off for 90,000. Press again for 45,000 at once |
| 3 | Chain, up to 25 yards: 15,000 and a mark, and pulls the enemy to you | Circle, uses up a mark: 25% more damage while you stand in it |
| 4, 20 s | **Seal** under the enemy: after 2 s its chains mark whoever is still inside and **hold them for 2.5 s** | the same |
| 5 | **Straw Doll,** uses up a mark: 15,000 up to 40 yards away, also through walls, and stops a cast | Silence, 3 s |
| 6 | Guard, 4 s: absorbs 25,000 and answers each hit with a mark. On 7 (melee), 9 (caster, healer) **Decoy**, every 40 s: ends a stun, and you are 8 yards further back | the same |
| 7 | | Wreath, a ring of fire for 8 s: whoever steps over its edge burns and gets a mark |
| 8 | **Cursed Blade**, 100 Malice, every 60 s, for 8 s: 50% more damage, and every Cut makes the marks hurt without using them up | **Domain**, 100 Malice, every 60 s, 1.2 s cast, 12 yards, 8 s: nobody aims in or out, and every ability costs an enemy inside damage and a mark. **Jackpot:** 1 in 4 of your own abilities is ready again at once and free |
| F | Dash | the same |
| Talents | **Black Spark** (Cut again exactly when its second blow lands) or **Seven to Three,** **Small Circle** (Shift+2) or **Own Flesh,** **Marked Step** (Shift+5) or **Two Chains** | |

**Psychic** (`psychic_caster`) moves people. Almost everything adds **Pressure**, and 100 pay for the ultimate.

| Key | Psychic, caster | Pressure |
|---|---|---|
| 1 | **Debris,** at once and on the move: 17,000 for one of your **five pieces of rubble**. One comes back every 2 s, and everybody can count them | +8 |
| 2, 12 s | **Meteor,** 1 s: all your pieces fall 0.7 s later within 6 yards of where the enemy stood, 15,000 each. **Twice that on whoever is stunned or thrown** | +15 |
| 3, 20 s | **Grip,** 0.6 s while walking: lifts and **stuns for 2.5 s**. Press again: **Throw,** 15 yards. A wall stuns them again and gives you two pieces | +10 each |
| 4, 20 s | **Gravity,** 5 s, 6 yards: 40% slower, nobody leaps or dashes. One blow of 5% of your health ends it. **From 50 Pressure on** it costs 50 and stuns for 2 s first | +10 |
| 5 | **Shockwave:** a second later everybody within 9 yards of that place flies 12 yards away from its middle, **you too** if you have stepped off it. Two pieces if it hits | +10 |
| 6 | Barrier, 6 s: absorbs 60,000 from the front only | |
| 7 | **Ghost:** stays where you stand for 20 s. Press again within 40 yards and you are back there, also out of a stun | |
| 9 | **Catch:** for 1 s the next ability on you is thrown back. Two pieces | |
| 8 | **Collapse,** every 60 s: after 1 s everybody within 12 yards of the enemy is pulled in, after 2 s the middle bursts | 100 |
| 0, 25 s | **Swap:** a clap of 0.5 s, then you change places with the enemy. Press again in the clap and it was a feint | |
| F | Dash | |
| Talents | **Breaking Point** (key 8 bursts around you, or is a shell if your wounds filled it) or **Moon** (Collapse takes your pieces in), **Orbit** or **Field,** **Float** or **Blink** | |

| Key | Psychic, support | Pressure |
|---|---|---|
| 1 | Pulse: a small hit that also heals the wounded of your side | +8 |
| 2 | Shield on a friend or you: absorbs 30,000 for 8 s, and **keeps what it takes for Push**, 60,000 at most. Put up less than 0.5 s before a blow, it is ready again | +8 |
| 3 | Pull a friend to you, 5 to 20 yards | +10 |
| 4 | Calm: takes two magic effects off | |
| 5 | **Push** an enemy 10 yards away. It gives back all that Shield has kept as damage, and heals the wounded of your side by as much | +10 |
| 6, 7 | Barrier and Ghost, as the caster's | |
| 9 | **Grip**, as the caster's: stuns for 2.5 s | +10 |
| 0, 20 s | **Reject**: the health of 4 s ago again, at most 100,000 more on a friend and 60,000 on yourself | |
| 8 | **Dome**, 8 s: your side takes half damage inside from everybody outside | 100 |
| F | Dash | |

| Key | Curse user, healer | Malice |
|---|---|---|
| 1 | Hex: a mark from a distance | |
| 2 | **Mend**, a 1.8 s cast: 22,000, or **44,000 on whoever has your Ward,** which it uses up | +10 |
| 3 | **Ward**, 12 s: heals at each of the next four direct hits, and whoever struck gets one of your marks. The fifth mark roots them for 2 s | +10 |
| 4 | Tithe, 8 s: whoever of your side strikes that enemy is healed by a quarter of it | +15 |
| 5 | Cleanse: takes two magic effects off | |
| 6 | Guard, as the melee's | |
| 7 | Detonate, 1 s: sets off all marks, 45,000 with five, twice that on whoever is stunned or thrown. **All of it heals the wounded of your side** | +15 for each mark |
| 0 | **Seal**, as the caster's | |
| 8 | **Return**, on a friend or yourself, 10 s: the blow that would kill gives 40% of all health instead | 100 |
| F | Dash | |

| Key | Living weapon, healer | Cost |
|---|---|---|
| 1, 5, 6, 9, F | Shard, Pin, Harden, Break Free and Dash, as the caster | |
| 2 | **Graft,** at once: 14,000, then 4,000 every 2 s for 12 s. Up to three grow on one person | 1 growth |
| 3 | Thread, on somebody else: 4,000 a second for 10 s, and half of all you heal them for heals you too. Tears beyond 30 yards, one patient at a time | 1 growth |
| 4 | Cocoon, also while stunned: absorbs 50,000 for 5 s. If nobody breaks it, it heals 39,000. **If enemies break it, it bursts** and throws everybody within 6 yards 10 yards away | 2 growths |
| 7 | Lunge to a friend, 5 to 30 yards | |
| 8 | **Overflow**, a 2 s cast: 118,000 shared by all wounded on your side within 40 yards | 100 Strain |
| 0 | Give Armour: what is left of your Harden goes to a friend for 8 s | |
| -, 12 s | **Regrow**, on a friend or yourself, a 1 s cast while walking: 30,000, and **25,000 more for each Graft**, which it uses up | |

**`=` takes an enemy out of the fight.** All casters and healers: a 1.5 s cast while standing, 25 yards, every 25 s, one enemy at a time. For the healer, while you go for the partner.

| Spec | Button | It lasts | What ends it early |
|---|---|---|---|
| Curse user, caster and healer | **Sleep** | 8 s | any damage, also your marks |
| Living weapon, caster and healer | **Swallow** | 8 s | any damage |
| Machine body, caster | **Blackout** | 8 s | any damage |
| Psychic, caster and support | **Stone Prison** | 5 s | no blow. No damage and no healing gets in |

The next one within 15 s lasts half as long, then a quarter, then not at all, whichever of the four it is. Break Free, Reboot and Decoy end it, and Ghost if you had left one before. A friend can cleanse it. A cleanse takes the two newest magic effects, so two newer ones on the sleeper hide it from the first cleanse. Your own auto attack stops when you cast one of the first three. **At your focus:** a macro `/cast [@focus,harm] Sleep`.

**Space** jumps, and **Space again in the air** jumps once more, the way your keys point ([PLANS §19](PLANS.md#19-double-jump-built-while-the-user-was-away)). All classes. To be played.
**A jump during Dash** carries you on at 12 yards a second, and Dash also works in the air, once until you land ([PLANS §66](PLANS.md#66-page-movement-that-forgives-and-flows-agreed-on-25-december-2026)). A jump pressed a moment before landing, or just after an edge, counts.

**F1** selects you, **F2 to F5** your friends. The small frames on both sides can be clicked. A heal goes to the friend you have selected, otherwise to yourself.

**Growths** are the blades on the forearms (melee), the crystals on the shoulders (caster) or the petals (healer), four at most. One comes back every 4 s (melee) or 3 s (caster), and a button 1 of the melee that hits brings the next 1 s closer. Button 3 uses all; Lash, Shard, Burst and Pin cost 1; the rest is free.
**Strain** begins at 50 and fills by 1 for each percent of a health bar dealt or taken, and by half of that for what your Harden takes. **Caster:** Infest, then three Shards, and Beam is ready again and twice as fast.
All numbers and the WoW spell behind each: [living weapon](audit/living-weapon-numbers.md).

**Awakening:** the second lit button that you use in a round awakens you for 10 s. Slows and roots end, everything lights up twice as often, and one ability becomes something else: **Slash** hits all around you, **Shard** fires three, **Graft** grows on every friend, **Strike** and **Piston Jab** fire shells, **Overload** has no cast and no cooldown, **Cut** is a Black Spark too, **Hex** strikes twice, **Mend** is at once, **Debris** throws three, **Pulse** breaks around the enemy. Two stars beside the name show how near you are.
**Lucky moments** light up a button for 8 s: living weapon **Own Will**, **Crystal Rain**, **Rebirth**; machine **Chambered**, **Zero Day**, **Counter-hack**; curse user **Grudge**, **Death Point**, **Resonance**, **Reversal**; psychic **Overflow**, **Second Meteor**, **Full Reflection**. The curse user also has **Ruin** (1 in 20: black lightning and two marks).
**Moving and casting:** Debris, Grip, Regrow, Swap and Wire always; Beam, Mend and Meteor in the first half. From half of a cast on, hiding behind a wall no longer saves.

**Buttons:** pale can be used, red is too far away, dark cannot be used now (too dear, too near, stunned, locked). Flames mean a lucky moment, and sink as its time runs out. A shining line around it means a full bonus, and a golden star the ultimate that is ready.

**Look at the village alone,** without a server: `apps/studio/studio fight tomoshibi -42 0 0 living_weapon_melee psychic_caster`. You begin at the gate.

**Once, before the first start of the server:** PostgreSQL 16, and its libraries for building.

```sh
sudo apt install postgresql libpq-dev
sudo -u postgres createuser --createdb "$USER"
createdb engine
mkdir -p local/server && echo engine > local/server/database.txt
echo engine > local/test-database.txt      # for the tests: they make databases of their own beside it, engine_test_..., and drop them
```

`auth` has a database of its own, that the game cannot read: `createdb engine_auth`, `mkdir -p local/auth && echo engine_auth > local/auth/database.txt`.

Both make their tables themselves. `tools/play.sh` copies both into `local/copies` before it starts servers that were built anew, and starts nothing when that fails. By hand, with one command for both: `server/schema/backup.sh FILE` writes `FILE` (the game) and `FILE.auth` (the accounts). Back into a new database, each by itself: `server/schema/restore.sh FILE NAME`.

**Walk in it together, and go from there into a match.** Each line in its own terminal, after `dub --skip-registry=all build --build=release` in `apps/auth`, `apps/server` and `apps/studio`. `auth` comes first: it makes the key that the server needs. **New account** in the first window: the mail with the code is a file in `local/auth/mail/`. "Stay logged in" is one file for the whole folder, `local/session.txt`, so with two windows on one computer say no to it in both. You come to the village.
**Find a match** at the top opens a sheet: the size, and **Practice** or **Rated**. The last row, **Hold the point, 6 against 6,** is the control point. When others are found everybody is asked "Your match is ready", and 10 s after the end all are back in the village. **One alone** gets computer players after 15 s, never in a rated match. Over the point the menu (Escape) has **Leave match**, and in the village then **Back to the match**. From a mission or a world **Go to the village** leads back. **Whoever has taken a mission** follows the blue lanterns to the gate, and there and on the mission a blue flame floats over what to go to. If it is not in the picture, a blue arrow points to it. **Right click** on somebody with a red name, from close by, to talk. `--loss` simulates 100 ms each way and 2% loss:

**Practise on the three posts:** from the gate over the bridge, north beside the ring's fence, and west through the gap in the wall. Tab or a click takes one, and everything but the talents of a match works on it. Under its frame stands what you did: in all, a second, and your biggest blow. The middle one chants every 6 s, for your interrupt. 5 s after the last blow a post is whole again; damage over time alone does not keep the fight going.

**Alone, all three at once:** `tools/play.sh` (also with `--loss`). It stops the servers when the game is closed; what they say is in `local/play/`. The game server gets a larger share of the processor than other programs, where systemd can give it one.

```sh
apps/auth/auth
systemd-run --user --scope -q -p CPUWeight=10000 apps/server/server --all
apps/studio/studio online --loss
apps/studio/studio online --loss
```

Look without a second window: one line is enough, also for a match against the computer. Both programs can be reached from this computer only, unless `local/address.txt` names a private network ([An evening with a friend](#an-evening-with-a-friend)). `local/shake.txt` holds the camera shake from 0 to 100. Ctrl+S turns the sound off.
Without `local/content.txt` the set is `wow`: WoW's Rogue and Mage with pictures from the client named in `local/wow.txt`. Our own classes are only in `free`.

## An evening with a friend

You run the servers, and the friend plays on them through Tailscale, a private network between computers that were invited. Nothing on your router is opened.

### What you do once

1. **Tailscale.** Install it on this computer from tailscale.com, log in, and read this computer's address with `tailscale ip -4`. It begins with 100 and stays the same.
2. **Only the two ports.** In the admin console, under Access controls, the rules come as one that allows everything to everybody (`"src": ["*"]`), and that would hold for your friend too. Put these two in its place. The first is the friend, the second your own computers:

   ```json
   "grants": [
       {"src": ["autogroup:shared"], "dst": ["*"], "ip": ["tcp:7400", "tcp:7401"]},
       {"src": ["autogroup:member"], "dst": ["*"], "ip": ["*"]}
   ]
   ```
3. **Invite.** Machines, the menu of this computer, Share, Copy invite link, without "Reusable link". Send him the link. He sees this computer and no other, and this computer cannot reach his.
4. **The address.** Write it alone on one line: `echo 100.x.y.z > local/address.txt`. The game and both servers read it. **From now on they only start while Tailscale runs.** To play alone without it, move the file away.
5. **Certificates for 180 days.** Yours were made for 30 days and are kept until they end. With the servers stopped, delete `certificate.pem` and `key.pem` in `local/auth` and in `local/server`, and nothing else there. The next start makes new ones. Do it before you make the first package: the package holds what his game knows your server by.

### Before every evening

1. **A new version begins with its package:** `tools/pack.sh main`. It first copies both databases into `local/copies`, a folder that it makes itself, then builds, prints what is inside and writes one zip into `build`.
   **If it fails, stop here.** Build and start nothing until it works: a new server changes the databases when it starts, and without a copy there is no way back. Without a new version go on with step 3.
2. Build `apps/auth`, `apps/server` and `apps/studio` from the same commit. Another version is told "You need the newest game." Look at the list of the package, and send the file yourself.
3. Start with `tools/play.sh`. The servers stop when your own game closes, so for an evening start `apps/auth/auth` and `systemd-run --user --scope -q -p CPUWeight=10000 apps/server/server --all` in terminals of their own first: then `tools/play.sh` uses them and leaves them on. What stands before the server gives it the larger share of the processor that `tools/play.sh` gives it, so that no fight waits for your own game or a build; without systemd leave it out. If it says that a program listens at another address, or is not the server of this folder, end that program: he could not reach it.
4. **His code.** No mail is sent. When he has made his account, open the newest file in `local/auth/mail` and read him the number. It is good for 30 minutes.

### After it

Control and C in both terminals ends the servers: everybody is told, and everything is saved. How the line was stands in `local/evening.txt` (your game) and `local/server/evening.txt` (the server), numbers only, and each new start writes over them. He has a `local/evening.txt` too, and it is his to send or not.
To end it for good: Machines, Share, Revoke invite. `tailscale down` closes the way at once.

### What the friend does

Send him this text with the package.

1. Install Tailscale from tailscale.com (Windows 10 or newer) and log in with an account of your own. Open the link I sent you, and accept. Tailscale must be on while we play.
2. Unpack the whole zip into a folder of its own, for example `C:\Games\game`. Do not start it from inside the zip.
3. Start `play.bat`. Windows does not know the game, since nobody has signed it, and says **"Windows protected your PC".** Choose **More info** and then **Run anyway.** If it says that **Smart App Control** has blocked it, there is no such button: tell me, and do not turn it off before we have talked, since that protects your whole computer.
4. Choose **New account,** and use a password that you use nowhere else. The game says that it has sent a mail, but it comes to me: ask me for the number, and type it in.
5. If a window says that a file is missing, unpack the zip again. If the game says that the login server does not answer, look whether Tailscale is on, and ask me whether the server runs.
6. For a new version: unpack it into a new folder. Your character is on my server. Your keys, bars and macros are `keys.txt`, `bars.txt` and `macros.txt` in the folder `local`: copy them over if you want to keep them.

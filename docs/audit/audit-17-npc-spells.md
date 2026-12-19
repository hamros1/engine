# Audit 17: what our classes can learn from WoW's NPC spells

19 December 2026. Bosses and creatures use the same kind of spell as players (audit 2), but theirs are made to be seen and answered. This lists the ones worth borrowing from.
**These are ideas and not decisions. Nothing here may be built before the user has put it into [DESIGN.md](../DESIGN.md).** The changes to the living weapon in section 2 are in
DESIGN.md already, because the user asked for that.

**Sources.** The spell ids in the 563 scripts of bosses and areas in CMaNGOS (5,559 different spells that exist), joined with name, cast time, effects and text from WoW 3.3.5a's own
Spell.dbc, which has 49,839. Generic ones such as Cleave were dropped by a script and the remaining 1,050 or so read as one line each. Where a spell only shows a dummy effect, its
tooltip is the source. What is marked **[memory]** was not looked up. Damage is never taken over: it is made for 10 to 40 players.

## 1. What they do better than player spells

1. **They warn.** Great attacks have 1 to 3 seconds of cast, or land later at a marked place: Bone Spike Graveyard 3 s (69057), Pound 3.2 s (53472), Column of Frost 2 s after its mark (70702).
   Our Impale, 1.5 s, is at the short end. That is right against a person who also has to answer it, but not shorter.
2. **The warning shows how much is left.** Overload's ball of lightning grows for 6 s and then explodes (61869). Our wind-ups do the same.
3. **They change the rules for a moment** instead of only doing damage: do not cast (Unchained Magic 69762), do not stand still (Biting Cold 62038), do not move (Arc Weld 59085), stay together (Brain Link 63802).
4. **Power has a price that everybody sees.** Iron Constructs get faster with heat, and break when they cool (65667, 62373, 62382).
5. **The opponent gets a choice.** Break the shield and make him stronger, or wait (Shield of Runes 62274).

**What not to take:** stuns of 5 to 10 s, taking control of a player, fear, silence for a whole group, and killing at once. They suit a fight that a group practises for weeks. Against a person they
only take the game away. DESIGN.md already says that control is never taken away for a show.

## 2. Living weapon: three changes

| Change | From | Why |
|---|---|---|
| **Strain shows on the body:** it grows in four steps, at 25, 50, 75 and 100 | Blood Power 72371: Saurfang grows with each point | The opponent sees an ultimate coming without a number. It changes no rule |
| **Talent, melee:** when an opponent breaks Harden, the next Impale within 10 s needs no wind-up. Instead of "hurts attackers" | Shield of Runes 62274: absorbed completely, it gives the caster more damage (62277) | Hurting attackers did nothing against a caster. Now both opponents have a choice: break it, or wait 5 s |
| **Infest goes on after a death:** whoever dies with it passes it to the nearest of their allies within 10 yards | Necrotic Plague 70337 jumps when its target dies | Horror, and a reason to keep apart. It does nothing in 1v1 |

**Looked at and left out**

| Idea | From | Why not |
|---|---|---|
| Pin holds the target on a spike until allies break it | Bone Spike Graveyard 69057, 69065 | Pin lasts 2 s, too short for anybody to help. Good for a later class or healer |
| Open Core as a beam that sweeps the ground | Dark Glare 26029, Focused Eyebeam 63346 | That is aiming at a place, and we chose tab targeting |
| Overgrowth costs health each second | Burning Adrenaline 18173 | It already makes you take 20% more. Two prices are hard to read |
| Crystals break out of the ground one after another | Crystal Spikes 47958, Pursuing Spikes 65920 | Good as the *look* of Burst, when effects are made |

## 3. Machine body: Heat

The best match of all. **Ulduar's Iron Constructs already are our idea.**

| Spell | Who | What it does | For us |
|---|---|---|---|
| Heat 65667, Molten 62373, Brittle 62382 | Ignis | Each stack gives 5% speed and haste. At ten the construct is Molten: twice as fast, and it burns those near. Water makes it Brittle: it cannot act, and a big hit shatters it | **The whole of Heat.** Faster with each step, then a moment of danger and glory, then helpless |
| Overload Circuit 62399, Systems Shutdown 62475 | Flame Leviathan | Too much load: off for 20 s, and 50% more damage taken | What overheating looks like, for 2 or 3 s instead |
| Exposed Heart 63849 | XT-002 | The machine opens, and its heart takes double damage | Vent opens the body: the heat leaves, and it can be hurt |
| Emergency Mode 65101 | Mimiron | More damage when things go badly | Its last stand |
| Blade Dance 30738, 30739 | Kargath | Runs at great speed from one to the next and strikes | Overdrive |
| Rapid Burst 63387 | Mimiron | Six short shots in a row | The caster's quick attack |
| Spinning Up 63414, Laser Barrage 63274 | Mimiron | 4 s of spinning barrels, then 10 s of fire | How Launcher warns: one hears and sees it load |
| Proximity Mines 63027 | Mimiron | Go off when somebody comes within 3 yards | The hacker guards a place |
| Remote Toy 37027 | Kael'thas's engineer **[memory]** | Again and again the target stops for a moment | **Virus.** A hacked body that stutters. As short slows, not stuns |
| Arc Weld 59085 | Bjarngrim | Hurts while the target moves | Virus as a choice: stand still or bleed |
| Curse of Torpor 71237 | Lady Deathwhisper **[memory]** | Cooldowns get 15 s longer | Glitch, with 2 or 3 s. Milder than locking an ability |

**An answer to the open question** how Heat can be both price and payment: let it be only one scale. The ultimate needs no payment, it *is* the top of the scale. At full heat you may go Molten on purpose,
and afterwards you are Brittle. Who reaches the top by accident only gets Brittle.

## 4. Psychic: Space

| Spell | Who | What it does | For us |
|---|---|---|---|
| Gravity Bomb 63024 | XT-002 | After 9 s the marked one draws everybody near into them | **Collapse.** The mark gives time to run from the target |
| Gravity Well 47756 | Telestra | For 6 s it pulls all near to the caster | Collapse as something held, that can be interrupted |
| Black Hole 46282 | M'uru | A hole that draws in what comes near | The look of it |
| Suspension 31719 | Black Stalker | The target floats. Any damage frees it | **Grip.** Good for a 2v2: one is out, as long as nobody hits them |
| Squeeze 64125, Stone Grip 62166 | Yogg-Saron, Kologarn | Holds somebody in the air until allies have done enough damage to the arm | Crush. **Allies can answer it,** which fits team modes |
| Shock Vortex 72037 | Prince Valanar **[memory]** | 1.5 s later a place throws everybody away | Shockwave at a place |
| Kinetic Bomb 72053 | The same | A ball sinks, and every hit lifts it again. On the ground it explodes | A tug of war over one thing. An objective, more than an ability |
| Throw Saronite 68788 | Garfrost | Throws a block. It stays, and one can hide behind it **[memory]** | **Debris that leaves cover.** Space in the truest sense, for both sides |
| Repelling Wave 74509 | Baltharus | Throws everybody far back after 1 s | Shockwave |
| Gravity Lapse 39432 | Kael'thas | Everybody floats | Too much for PvP, except as a map |
| Brain Link 63802 | Yogg-Saron | Two enemies are hurt while they are more than 20 yards apart | Ties two opponents. Strong idea for 2v2 and more |
| Protective Bubble 54306 | Ichoron | 99% less damage, and each hit takes a charge away | **Shield** for the support: many small hits break it, one big hit does not |

## 5. Curse user: Marks

The richest. Marks that are set off later are what bosses do most.

| Spell | Who | What it does | For us |
|---|---|---|---|
| Soul Reaper 69409 | The Lich King | A strike, and 5 s later a huge one | **Execute and Detonate:** the mark counts down, and everybody sees it |
| Unchained Magic 69762 | Sindragosa | Each spell the target casts adds to a blow that comes 5 s after it stops | **The best curse for PvP.** It forbids nothing, and makes every button a decision |
| Mark of the Fallen Champion 72256, 72293 | Saurfang | What others are hit by also hurts the marked one | Hit one, hurt all who are marked |
| Overlord's Brand 69172 | Tyrannus | What the branded one does to others is also done to its enemy | **Transfer,** for the healer |
| Hex of Mending 67534 | Grand champions | Healing the hexed one heals their enemies | A curse against healers |
| Incinerate Flesh 66237 | Jaraxxus | A shield that eats healing. If it is not healed away, everybody burns | The same, gives the healer a race |
| Grim Reprisal 63305 | Yogg-Saron | Attackers take 60% of what they do | Guard |
| Defile 72762 | The Lich King | A pool that grows each time somebody stands in it | **Seal:** the opponent's mistake makes it stronger |
| Rune of Power 61973 | Assembly of Iron | A circle where friend *and* enemy do more damage | Domain with a rule that holds for both, as in Jujutsu Kaisen |
| Harvest Soul 68980, Raging Spirit 69200, Stolen Soul 32346 | The Lich King, Maladaar | A part of the target's soul comes out and fights | The look of Beast: made of the opponent and not out of nothing |
| Sinister Reflection 45785, Image Projection 17651 | Kil'jaeden, Jandice | Copies of the target, or of the caster | Decoy |
| Necrotic Plague 70337, Boundless Agony 45032 | The Lich King, Kalecgos | Goes to another when removed | A curse that punishes a careless Cleanse |

**An answer to the open question** what the healer does with marks: it marks an *enemy*, and allies who hit the marked one are healed. Rune of Blood 72410 does that for Saurfang. The healer then has to
look at the enemy team as well, can be read by it, and has a reason to be near the fight. Tab targeting needs no second target for it.

## 6. My recommendation

| Class | Take first |
|---|---|
| Machine body | Heat, Molten and Brittle as one scale |
| Psychic | Debris that leaves cover, and a Grip that damage breaks |
| Curse user | Unchained Magic as its basic curse, and the healer's mark on an enemy |

Each is one idea that decides how the class is played. The user decides when the class is worked out, after the living weapon has been played.

## 7. Not checked

- Creatures that have no script in CMaNGOS: their spells are in its world database, which is not here. Most of them are ordinary.
- What the spells look like. Nothing was watched; the descriptions of looks are from tooltips.
- The script that dropped generic spells goes by name, so a special one with an ordinary name may be missing.
- Later versions of WoW.

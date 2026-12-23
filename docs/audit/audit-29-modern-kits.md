# Modern WoW: how many buttons, what they do, and what healers have

23 December 2026. Research only; nothing is decided here. Game: Midnight. Sources are listed at the end, as [C], [M] and so on.

## Short answer

- A max-level spec has **20 to 33 real buttons, typically 25** (mean 25.4). About 12 come with the class and spec, about 14 from talents. On top sit about 60 passive talents.
- Of those 25, only about 7 are the normal rotation and 3 are big cooldowns. The other 15 are for staying alive, control, movement and helping others.
- **Healers have 23 to 33 buttons (mean 26).** They have *fewer* pure self defences than damage specs (1.9 against 4.0) and less control (3.4 against 5.2). They have more ways to help others (3.7 against 1.6), and several of those also work on themselves.
- A healer survives a melee through five layers, not one button: instant heals, a strong defence, something that gets the attacker off, movement, and a PvP talent that stops one stun or one interrupt. A passive save is common.
- The healing that has the most play in it is **prepare, then pay off**: mark or store now, press one button later, and many things happen.

## 1. Buttons per spec

**How I counted.** Spell lists and talent trees from the client tables [C]. "Top build" means the baseline buttons plus every talent button that at least half of the top 3v3 players on murlok.io take [M]. A spell that replaces another counts once.
Not counted: PvP talents, professions, mounts, portals, called pets, tracking, resurrections outside combat, buffs, imbues and stances set once, racials, trinkets, potions, and the one-button assistant.
Which column a button belongs to is **my** sorting; a few could sit in two.

Columns: Rot = rotation, Big = big cooldown, Def = self defence, Ctl = control and interrupt, Mov = movement, Help = for others, Oth = taunt, purge, stealth, battle resurrection and so on. "Base + tal" = where the buttons come from.
Start = Blizzard's own starter build, without hero talents. Max = most buttons the tree allows. Off = extra buttons only for another form or weapon, not in the total. Pass = passive talents in the top build. N = players in the sample.

| Spec | Rot | Big | Def | Ctl | Mov | Help | Oth | Total | Base + tal | Start | Max | Off | Pass | N |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Mage Arcane | 5 | 2 | 5 | 6 | 1 | 2 | 3 | **24** | 10 + 14 | 21 | 27 | 2 | 61 | 50 |
| Mage Fire | 5 | 1 | 4 | 6 | 1 | 2 | 3 | **22** | 9 + 13 | 21 | 25 | 2 | 60 | 50 |
| Mage Frost | 5 | 1 | 4 | 6 | 1 | 2 | 3 | **22** | 8 + 14 | 21 | 25 | 1 | 60 | 36 |
| Paladin Holy | 8 | 3 | 2 | 2 | 1 | 5 | 2 | **23** | 14 + 9 | 23 | 25 |  | 64 | 50 |
| Paladin Protection | 6 | 3 | 4 | 3 | 1 | 5 | 2 | **24** | 11 + 13 | 24 | 26 |  | 59 | 7 |
| Paladin Retribution | 8 | 2 | 3 | 3 | 1 | 3 | 2 | **22** | 9 + 13 | 23 | 26 | 1 | 61 | 50 |
| Warrior Arms | 8 | 4 | 5 | 5 | 2 | 2 | 1 | **27** | 10 + 17 | 23 | 31 | 2 | 55 | 50 |
| Warrior Fury | 7 | 4 | 5 | 5 | 2 | 2 | 1 | **26** | 8 + 18 | 22 | 27 | 2 | 52 | 50 |
| Warrior Protection | 9 | 4 | 5 | 5 | 2 | 2 | 2 | **29** | 12 + 17 | 25 | 32 |  | 55 | 17 |
| Druid Balance | 7 | 3 | 4 | 6 | 5 | 1 | 3 | **29** | 15 + 14 | 28 | 36 | 4 | 56 | 50 |
| Druid Feral | 7 | 4 | 5 | 7 | 4 | 2 | 3 | **32** | 15 + 17 | 29 | 36 | 3 | 57 | 50 |
| Druid Guardian | 5 | 4 | 4 | 7 | 5 | 1 | 3 | **29** | 13 + 16 | 28 | 36 | 5 | 57 | 3 |
| Druid Restoration | 10 | 3 | 3 | 6 | 5 | 3 | 3 | **33** | 15 + 18 | 32 | 36 | 6 | 54 | 50 |
| Death Knight Blood | 7 | 3 | 5 | 6 | 2 | 1 | 2 | **26** | 11 + 15 | 22 | 28 |  | 62 | 13 |
| Death Knight Frost | 7 | 5 | 5 | 5 | 2 | 1 | 2 | **27** | 12 + 15 | 24 | 30 |  | 57 | 47 |
| Death Knight Unholy | 8 | 2 | 5 | 5 | 2 | 1 | 2 | **25** | 11 + 14 | 22 | 26 |  | 59 | 50 |
| Hunter Beast Mastery | 3 | 1 | 5 | 5 | 2 | 2 | 3 | **21** | 10 + 11 | 19 | 25 |  | 59 | 36 |
| Hunter Marksmanship | 7 | 2 | 5 | 5 | 2 | 2 | 4 | **27** | 14 + 13 | 24 | 29 |  | 59 | 50 |
| Hunter Survival | 5 | 2 | 5 | 5 | 3 | 2 | 3 | **25** | 13 + 12 | 22 | 27 | 1 | 58 | 50 |
| Priest Discipline | 9 | 2 | 2 | 2 | 1 | 5 | 3 | **24** | 10 + 14 | 22 | 26 |  | 59 | 50 |
| Priest Holy | 9 | 2 | 2 | 3 | 1 | 5 | 3 | **25** | 8 + 17 | 22 | 28 |  | 60 | 46 |
| Priest Shadow | 8 | 1 | 5 | 3 | 1 | 4 | 3 | **25** | 12 + 13 | 23 | 28 | 1 | 61 | 50 |
| Rogue Assassination | 10 | 3 | 5 | 6 | 1 | 0 | 3 | **28** | 20 + 8 | 27 | 30 |  | 62 | 49 |
| Rogue Outlaw | 9 | 3 | 5 | 6 | 2 | 0 | 3 | **28** | 21 + 7 | 28 | 32 |  | 66 | 42 |
| Rogue Subtlety | 11 | 2 | 5 | 6 | 1 | 0 | 4 | **29** | 22 + 7 | 28 | 31 |  | 69 | 50 |
| Shaman Elemental | 5 | 3 | 3 | 5 | 3 | 4 | 3 | **26** | 6 + 20 | 21 | 29 |  | 55 | 50 |
| Shaman Enhancement | 7 | 1 | 2 | 4 | 4 | 3 | 3 | **24** | 7 + 17 | 20 | 31 |  | 58 | 50 |
| Shaman Restoration | 9 | 3 | 1 | 4 | 3 | 2 | 3 | **25** | 8 + 17 | 22 | 30 |  | 54 | 50 |
| Warlock Affliction | 6 | 2 | 3 | 7 | 3 | 0 | 4 | **25** | 9 + 16 | 26 | 29 |  | 60 | 46 |
| Warlock Demonology | 5 | 2 | 3 | 6 | 3 | 0 | 4 | **23** | 8 + 15 | 24 | 28 |  | 59 | 42 |
| Warlock Destruction | 8 | 2 | 3 | 6 | 3 | 0 | 4 | **26** | 9 + 17 | 22 | 32 | 1 | 57 | 50 |
| Monk Brewmaster | 7 | 4 | 4 | 4 | 4 | 0 | 1 | **24** | 11 + 13 | 22 | 30 |  | 65 | 4 |
| Monk Windwalker | 7 | 2 | 4 | 5 | 5 | 1 | 1 | **25** | 14 + 11 | 24 | 27 |  | 66 | 50 |
| Monk Mistweaver | 11 | 4 | 2 | 3 | 4 | 2 | 1 | **27** | 11 + 16 | 26 | 29 |  | 58 | 50 |
| Demon Hunter Havoc | 6 | 4 | 2 | 4 | 3 | 0 | 3 | **22** | 13 + 9 | 20 | 22 |  | 63 | 50 |
| Demon Hunter Vengeance | 8 | 4 | 2 | 5 | 3 | 0 | 3 | **25** | 14 + 11 | 23 | 26 |  | 65 | 6 |
| Evoker Devastation | 6 | 3 | 3 | 5 | 2 | 3 | 1 | **23** | 10 + 13 | 21 | 24 |  | 61 | 50 |
| Evoker Preservation | 9 | 4 | 1 | 4 | 2 | 4 | 1 | **25** | 11 + 14 | 25 | 27 |  | 55 | 50 |
| Evoker Augmentation | 7 | 3 | 3 | 5 | 2 | 4 | 1 | **25** | 9 + 16 | 24 | 27 |  | 54 | 29 |
| Demon Hunter Devourer | 5 | 3 | 2 | 4 | 3 | 0 | 3 | **20** | 11 + 9 | 19 | 20 |  | 60 | 50 |

| Mean | Rot | Big | Def | Ctl | Mov | Help | Oth | Total |
|---|---|---|---|---|---|---|---|---|
| 27 damage specs | 6.7 | 2.5 | 4.0 | 5.2 | 2.4 | 1.6 | 2.7 | 25.1 |
| 7 healers | 9.3 | 3.0 | 1.9 | 3.4 | 2.4 | 3.7 | 2.3 | 26.0 |
| 6 tanks | 7.0 | 3.7 | 4.0 | 5.0 | 2.8 | 1.5 | 2.2 | 26.2 |

- **Weak samples:** Guardian 3 players, Brewmaster 4, Vengeance 6, Protection Paladin 7, Blood 13, Protection Warrior 17.
- Baseline passives come on top: 11 to 28 per spec. A player has 34 class, 34 spec and 13 hero points at level 90 [C].
- **Another count disagrees.** PC Games (30 December 2025, before 12.0) gives Devourer 14, Havoc 18, Holy Priest 20, Devastation 20, Assassination 30, Feral 33, Restoration Druid 35 [P]. It uses other rules and an older patch. The order is much the same.
- Blizzard's stated reason for removing buttons in Midnight: abilities that are always pressed together, or put in one macro, add no real play [B1].

## 2. The seven healers

Numbers are the client's base values, before talents [C], unless marked. "PvP" durations are the client's own. Counts such as 46/50 are players who take a talent [M].

### How each survives a melee

| Healer | Own defence | Save that also works on self | Gets the attacker off | Movement | Usual PvP talents | Instant buttons |
|---|---|---|---|---|---|---|
| Restoration Druid | Barkskin 60 s (-20%, 8 s, usable stunned), Bear Form, Frenzied Regeneration 36 s | Ironbark 90 s (-20%, 12 s) | Cyclone 5 s, Roots 6 s PvP, Typhoon, Incapacitating Roar, Ursol's Vortex, Maim | Travel Form, Cat, Dash, Wild Charge 15 s, Stampeding Roar | Forest Guardian 50/50, Early Spring 50/50, High Winds 26, Disentanglement 22 | 26 of 33 |
| Holy Paladin | Divine Shield 300 s (immune 8 s), Divine Protection 60 s | Protection 300 s (immune to physical, 10 s), Lay on Hands 600 s, Freedom 25 s | Hammer of Justice 45 s (5 s PvP), Blinding Light 90 s (4 s PvP) | Divine Steed 45 s | Divine Vision 46/50, Spellwarding 37, Searing Glare 15 (enemies miss for 4 s) | 20 of 23 |
| Holy Priest | Desperate Prayer 90 s (+25% health), Fade 30 s | Guardian Spirit 180 s (castable stunned) | Psychic Scream 40 s (6 s PvP), Chastise 60 s, Mind Control | Angelic Feather 3 charges; shield also speeds you up | Phase Shift 46/46 (Fade avoids everything for 1 s), Spirit of the Redeemer 46, Sanctified Ground 31 (no interrupts for 5 s) | 19 of 25 |
| Discipline | Desperate Prayer, Fade | Pain Suppression 180 s (-40%, 8 s, castable stunned) | Psychic Scream, Mind Control | Angelic Feather | Ultimate Radiance 48/50, Phase Shift 35, Inner Light 35 | 16 of 24 |
| Restoration Shaman | Astral Shift 120 s (-40%, 12 s; 90 s with a talent that 40 of 50 take) | Spirit Link 180 s | Wind Shear 30 s, Capacitor 60 s (3 s stun), Earthgrab 30 s, Hex 30 s (6 s PvP) | Ghost Wolf, Spirit Walk 60 s, Spiritwalker's Grace 120 s (15 s of casting while moving) | Grounding 49/50, Static Field 29, Lightning Lasso 20 | 19 of 25 |
| Mistweaver | Fortifying Brew (120 s as Mistweaver, 90 s with a talent that 46 of 50 take), Expel Harm 15 s | Life Cocoon 120 s (absorbs 48% of health), Restoral 180 s (castable stunned) | Leg Sweep 60 s (4 s PvP), Paralysis 45 s (3 s PvP), Song of Chi-Ji 30 s | Chi Torpedo 2 charges, Tiger's Lust 30 s, Transfer 45 s (teleport back) | Peaceweaver 50/50 (2 s magic immunity), Eminence 47 (teleport while stunned), Zen Spheres 50 | 20 of 27 |
| Preservation | Obsidian Scales 90 s (-30%, 12 s) | Time Dilation 60 s (delays 50% of damage), Rewind 240 s | Landslide 90 s (6 s PvP), Sleep Walk 6 s PvP, Tail Swipe, Oppressing Roar | Hover 35 s (cast while moving), Verdant Embrace (fly to an ally), Time Spiral | Nullifying Shroud 50/50 (blocks the next stun after Embrace), Emerald Communion 50 (heals through any control) | 20 of 25 |

**Passive saves:** Shaman, Nature's Guardian: below 35% health, heals 40%, every 45 s. Preservation, Time of Need: heals you or an ally below 30%, every 60 s. Holy Priest, Angelic Bulwark: below 30%, a shield of 25% health, every 90 s.

**What the table shows**

- Buttons in the four "stay alive" columns (Def, Ctl, Mov, Help): druid 17 of 33, all others 10 or 11 of 23 to 27.
- Two thirds or more of every healer's buttons are instant. An attacker can stop only the casts.
- Blizzard took interrupts away from every healer except Restoration Shaman, because watching enemy casts as well was too much to ask [B2]. The client agrees: the Shaman's spec passive adds 18 s to the 12 s cooldown.
- Midnight also limits control: immune after two of the same kind (12.0), with a 20 s reset instead of 16 (12.1) [B3].
- WoW does not solve this fully. Method says Discipline "historically suffers defensively" [G], and Skill Capped ranks Holy Paladin lowest of the seven in season 2 [S].

### What each one presses, and what is fun

The numbers after each name are cooldowns. "I" is instant.

**Restoration Druid: spread, then harvest.**
- *Buttons:* Rejuvenation (I), Lifebloom (I), Regrowth (1.5 s), Wild Growth 10 s, Swiftmend 15 s (I), Efflorescence (placed), and Moonfire, Wrath, Starfire and Starsurge for damage. Big: Nature's Swiftness 60 s, Tree of Life 180 s, Heart of the Wild 120 s. Others: Nature's Cure, Innervate.
- *Fun:* Swiftmend makes the next heal 60% stronger, and every fourth one gives 10 s of Tree. Nature's Swiftness makes one Regrowth put all the other heals on the target too. Attacks and Cyclone lengthen the running heals.
- *Interplay:* the heals keep working while you run, shift or are stunned, so preparing early is the defence.

**Holy Paladin: melee healer with a resource.**
- *Buttons:* Holy Shock 6 s (I, heals or hurts), Judgment 11 s, Flash of Light (1.5 s), Holy Light (2 s), Word of Glory and Light of Dawn (I, cost Holy Power), Shield of the Righteous, Consecration. Big: Divine Toll 60 s, Avenging Crusader 60 s, Aura Mastery 180 s. Others: Sacrifice 120 s, Cleanse.
- *Fun:* a critical Holy Shock makes Flash of Light instant and much stronger. In Avenging Crusader your blows heal up to five allies.
- *Interplay:* Sacrifice on a friend, then Divine Shield on yourself, so the moved damage hits nothing [G].

**Holy Priest: small heals bring the big one back.**
- *Buttons:* Flash Heal (1.5 s), Serenity 60 s (I), Sanctify 60 s (placed), Prayer of Mending 12 s (I), Shield 7.5 s (I), Smite, Holy Fire, Holy Nova, Shadow Word: Death. Big: Apotheosis 120 s, Divine Hymn 180 s. Others: Purify, Power Infusion, Leap of Faith 90 s, Mass Dispel.
- *Fun:* each Flash Heal takes 6 s off Serenity, and Smite takes 4 s off the stun. Prayer of Mending jumps when its target is hit. Leap of Faith pulls a friend out.
- *Interplay:* easy to read, and mostly reactive.

**Discipline: damage that heals.**
- *Buttons:* Penance 9 s, Shield (I), Radiance 18 s (2 s cast), Plea (I), Flash Heal, Shadow Word: Pain (I), Mind Blast, Smite, Shadow Word: Death. Big: Evangelism 90 s, Ultimate Penitence 240 s. Others: Purify, Power Infusion, Leap, Mass Dispel.
- *Fun:* healing puts a 15 s mark on friends, and 46% of your damage then heals everyone marked. Ultimate Penitence lifts you up with a shield as large as your health, immune to control.
- *Interplay:* mark, then attack. The risk is real: mark too late and the damage heals nobody. Penance also makes the next Shield bigger.

**Restoration Shaman: totems and prepared heals.**
- *Buttons:* Riptide 6 s (I), Unleash Life 20 s (I), Healing Wave (2 s), Healing Surge (1.5 s), Chain Heal (2 s), Healing Stream Totem 30 s, Flame Shock, Lava Burst 8 s, Lightning Bolt. Big: Healing Tide 180 s, Spirit Link 180 s, Ancestral Swiftness 30 s. Others: Purify Spirit, Tremor Totem.
- *Fun:* Unleash or Riptide first, then a faster or stronger Wave. Lava Burst makes the next Waves 30% stronger. Spirit Link evens out everybody's health.
- *Interplay:* Grounding Totem eats an enemy spell. This is a good guess rewarded, not a number.

**Mistweaver: heal from the front, or stand and channel.**
- *Buttons:* Renewing Mist 9 s (I), Rushing Wind Kick 10 s, Tiger Palm, Blackout Kick, Spinning Crane Kick, Crackling Jade Lightning, Enveloping Mist (2 s), Soothing Mist (channel), Sheilun's Gift (2 s), Thunder Focus Tea 30 s, Jade Statue. Big: Chi-Ji 120 s, Restoral 180 s, Mana Tea, Touch of Death. Other: Detox.
- *Fun:* the kick heals five friends who carry your mist. The tea changes what the *next* spell does, a different way for each spell. Sheilun's Gift collects a cloud every 8 s: use it now or let it grow.
- *Interplay:* leave a spirit somewhere safe, fight at the front, and swap back when attacked.

**Preservation: store, copy, release.**
- *Buttons:* Echo (I), Reversion 9 s (I), Dream Breath 30 s (charged), Fire Breath 30 s (charged), Verdant Embrace 24 s, Emerald Blossom 30 s, Living Flame (2 s), Disintegrate, Azure Strike (I). Big: Stasis 90 s, Rewind 240 s, Tip the Scales 120 s, Deep Breath 120 s. Others: Naturalize, Cauterizing Flame, Rescue 60 s.
- *Fun:* Echo copies your next heal at 70%. Stasis records three heals and releases them within 30 s. Rewind gives back 30% of the last 5 s of damage, three times as much outside raids. Charged breath: hold longer for more.
- *Interplay:* flying to a friend both moves you, heals, and protects you from the next stun. Method calls the spec "prepare, then heal" [G].

## 3. Damage specs with a satisfying loop

**No real player poll was found.** The choice is mine, from guides and a few weak lists and forum threads. The loops are from Method, patch 12.1.7 [G].

| Spec | Loop | Why each press matters |
|---|---|---|
| Fire Mage | Fireball, Fire Blast, instant Pyroblast; Combustion | One critical hit warms up. You *choose* to finish it with Fire Blast, and get the big blow at once |
| Arcane Mage | Missiles and Orb build to 20, Barrage spends; Touch and Surge | You wait for the full stack, and the mark stores the damage of the window |
| Enhancement Shaman | Stormstrike, Lava Lash, Crash Lightning, Lightning Bolt; Doom Winds | Blows build 10 charges. The bolt spends them and gives the blows back |
| Subtlety Rogue | Builder, Shadow Dance, Secret Technique, Eviscerate; Shadow Blades | A short window you open yourself; you must arrive with everything ready |
| Outlaw Rogue | Sinister Strike, Pistol Shot, Between the Eyes, Dispatch; Roll the Bones | Finishers shorten all cooldowns, so good play gives more play |
| Windwalker | Tiger Palm, Blackout Kick, Rising Sun Kick, Fists of Fury; Zenith | Never the same button twice, and kicks bring other kicks back |
| Unholy Death Knight | Festering Strike, Scourge Strike, Death Coil; Dark Transformation, Army | You prepare the target, then burst it, and the army shows it |
| Devourer | Consume, Reap, Void Ray, Metamorphosis, Collapsing Star | Few buttons (20 in all), and each one leads to a bigger one |

**Common to all eight:** 4 to 6 buttons; one builds, one spends, one opens a window; the pay-off is seen at once.

## 4. What it means for about 10 buttons and 3 rows of 2 talents

*Everything here is my judgement, not a fact from WoW.*

**Do not shrink WoW evenly.** 26 buttons cut to 10 gives a healer less than one defence. Protect the survival part first, and let buttons do two jobs. Minimum:

| Job | Buttons | Why |
|---|---|---|
| Instant heal, weak | 1 | Something to press while running or being hit |
| Strong heal, cast or charged | 1 | The risk: the attacker can stop it |
| Setup: a mark, a stored heal or a placed thing | 1 | Makes the next press matter |
| Attack that heals through the setup | 1 | Something to do when nobody is hurt; also the pay-off |
| Get the attacker off, **instant** | 1 | Without it a melee never leaves |
| Slower control that sets up the team's burst | 1 | The healer's part in winning |
| Escape | 1 | Best if it goes to a friend or a placed thing |
| Own defence, **usable while stunned** | 1 | Otherwise one stun is death |
| Save for a friend, **also usable on self** | 1 | The big decision: him or me? |
| Big healing moment | 1 | The burst |

That is 10: four to heal, one big moment, and five to survive and control. Removing harmful effects should ride on one of the heals or be a talent.

**If it must be fewer than ten,** merge first: escape with a heal (Verdant Embrace), shield with speed (Body and Soul), defence with the big moment (Ultimate Penitence). Do not cut the instant peel or the defence that works while stunned.

**The three talent rows** could each ask one question:
1. *How do I live?* For example: block the next stun after a heal, or be safe from interrupts for a few seconds.
2. *How does my setup pay off?* For example: one friend, much; or everyone, less.
3. *How do I help win?* For example: more control, or more damage that heals.

**Four mechanisms I would look at first:** marks that turn attacks into healing (Discipline); store and release (Preservation); a next-spell changer (Thunder Focus Tea); a placed spot to return to (Mistweaver).

**Leave out:** an interrupt for healers, many heals that differ only in size, and more than one long-cooldown rescue per target.

**How to test it:** one melee attacks only the healer. Measure how long the healer lives with good play, with random buttons, and with only heals. If the three are close, the buttons do not matter yet.

## What could not be verified

- Icy Veins, ArenaCoach and u.gg refused automatic reading; I did not use them as sources.
- Some client rows are encrypted and were skipped: 204 spell names, 249 spell records, 312 effects. A missing button is possible but none was noticed.
- Client build (12.1.5) and guides (12.1.7) differ by a small patch. Player data is labelled 12.1.
- Druid healing nerf in 12.1 PvP: Skill Capped says 10%, a search result said 5%.
- Whether Divine Shield works while stunned, and whether Penance can be cast while moving: the fields I read do not show it.
- "Fun" is my reading of guides and mechanics. I found no survey.

## Sources

- [C] Client tables, build 12.1.5.70961, read locally; talent texts in /home/hampus/engine-research/talents-and-anime/trees.txt.
- [M] murlok.io, 3v3 pages for all 40 specs, "Patch 12.1, Midnight Season 2", up to 50 players each, read 23 December 2026.
- [G] method.gg guides, patch 12.1.7, December 2026.
- [S] skill-capped.com PvP tier list and guides, season 2, August 2026.
- [B1] Blizzard, "Combat for Everyone in Midnight" (before 12.0). [B2] Blizzard post on healer interrupts, Midnight alpha, October 2025, read through copies at murlok.io and PCGamesN. [B3] warcraft.wiki.gg pages for patches 12.0.0 and 12.1.0; their class and PvP sections were cut off when read.
- [P] pcgames.de, button count, 30 December 2025, before 12.0.
- Page notes: /tmp/claude-1000/s/989495492293/scratchpad/kits/web. Counting scripts: /tmp/claude-1000/s/989495492293/scratchpad/kits/scripts.

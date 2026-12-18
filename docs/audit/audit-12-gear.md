# Audit 12: real level 80 PvP gear for one mage and one rogue

18 December 2026. Replaces the invented numbers in `loadout_stats.txt` and `loadout_weapons.txt`. Nothing in `data/` was changed: the finished rows are in section 7.

**Result.** Use season 8 (Wrathful Gladiator). Our invented gear was too weak in most stats, most of all resilience, the mage's haste and the rogue's attack power. But **gear does not explain the mage's wins**: with real gear on both sides the mage still wins 96 of 100. Missing poisons and above all missing rogue talents do. The mage also has a talent build that nobody could have.

## 1. Sources
- **Item stats:** AzerothCore's public table `item_template` (SQL text, downloaded, never run). 43 of the items, with all season 8 pieces, were compared with Wowhead's WotLK tooltips
  (`nether.wowhead.com/wotlk/tooltip/item/ID`): no differences in stats, armour or damage. All item links below go to Wowhead.
- **Gems, enchants, set bonuses, meta conditions, spells, talents:** the 3.3.5a DBC files (GemProperties, SpellItemEnchantment and its Condition file, ItemSet, Spell, Talent).
- **Which gear:** Warcraft Tavern's lists by season for [frost mage](https://www.warcrafttavern.com/wotlk/guides/frost-mage-pvp-gear-bis/) and [subtlety rogue](https://www.warcrafttavern.com/wotlk/guides/pvp-subtlety-rogue-best-in-slot-bis-pre-raid-gear/), its [mage gems](https://www.warcrafttavern.com/wotlk/guides/frost-mage-pvp-glyphs-gems-enchants-consumables/), [rogue gems](https://www.warcrafttavern.com/wotlk/guides/pvp-subtlety-rogue-gems-enchants-consumables/) and [mutilate](https://www.warcrafttavern.com/wotlk/guides/pvp-mutilate-rogue/) pages, [Legacy-WoW](https://legacy-wow.com/?p=15218) and a [player's subtlety guide](https://esqueciarotacao.blogspot.com/2019/02/pvp-rogue-subtlety-335.html). All were written years after 2010. **No armory snapshot from 2010 was found.**

Short names: sta stamina, int intellect, agi agility, sp spell power, ap attack power, resil resilience rating, arp armour penetration rating, spen spell penetration, arm armour.

## 2. Season 8: frost mage, and combat rogue with sword and dagger
Wrathful from the vendor, the Ashen Verdict ring, and one raid trinket each. The weapons are the item level 277 versions, which we believe needed a high arena rating.
The guides list subtlety and mutilate with two daggers. Our rogue has Sinister Strike, Aggression and Precision, so it gets a slow sword; the armour is the same. The dagger main hand is [51518](https://www.wowhead.com/wotlk/item=51518) Spike, 360-541 at 1.8 s.

| Slot | Mage: item | Stats | Gems (socket bonus); enchant | Rogue: item | Stats | Gems (socket bonus); enchant |
|---|---|---|---|---|---|---|
| Head | [51465](https://www.wowhead.com/wotlk/item=51465) Wrathful Gladiator's Silk Cowl | 182 sp, 195 sta, 87 int, 98 crit, 98 resil, 293 arm | 41285 40155 (+8 Resilience); +29 Spell Power and +20 Resilience | [51494](https://www.wowhead.com/wotlk/item=51494) Wrathful Gladiator's Leather Helm | 174 ap, 155 agi, 195 sta, 98 crit, 98 resil, 551 arm | 41398 40114 (+8 Critical Strike); +50 Attack Power and +20 Resilience |
| Neck | [51333](https://www.wowhead.com/wotlk/item=51333) Wrathful Gladiator's Pendant of Subjugation | 106 sp, 103 sta, 46 int, 60 haste, 60 resil | - | [51353](https://www.wowhead.com/wotlk/item=51353) Wrathful Gladiator's Pendant of Sundering | 181 ap, 136 sta, 60 arp, 60 resil | - |
| Shoulder | [51467](https://www.wowhead.com/wotlk/item=51467) Wrathful Gladiator's Silk Amice | 140 sp, 145 sta, 64 int, 77 crit, 85 resil, 271 arm | 40155 (+6 Stamina); +23 Spell Power and +15 Resilience | [51496](https://www.wowhead.com/wotlk/item=51496) Wrathful Gladiator's Leather Spaulders | 129 ap, 119 agi, 145 sta, 77 crit, 85 resil, 509 arm | 40158 (+4 Critical Strike); +40 Attack Power and +15 Resilience |
| Back | [51332](https://www.wowhead.com/wotlk/item=51332) Wrathful Gladiator's Cloak of Subjugation | 106 sp, 103 sta, 46 int, 60 haste, 60 resil, 177 arm | +35 Spell Penetration | [51356](https://www.wowhead.com/wotlk/item=51356) Wrathful Gladiator's Cloak of Victory | 181 ap, 136 sta, 60 hit, 60 resil, 177 arm | +22 Agility |
| Chest | [51463](https://www.wowhead.com/wotlk/item=51463) Wrathful Gladiator's Silk Raiment | 182 sp, 195 sta, 87 int, 98 crit, 114 resil, 361 arm | 40155 40128 (+9 Stamina); +20 Resilience | [51492](https://www.wowhead.com/wotlk/item=51492) Wrathful Gladiator's Leather Tunic | 174 ap, 155 agi, 195 sta, 98 crit, 114 resil, 678 arm | 40114 40158 (+6 Resilience); +10 All Stats |
| Wrist | [51339](https://www.wowhead.com/wotlk/item=51339) Wrathful Gladiator's Cuffs of Alacrity | 106 sp, 103 sta, 46 int, 60 haste, 60 resil, 155 arm | +30 Spell Power | [51370](https://www.wowhead.com/wotlk/item=51370) Wrathful Gladiator's Armwraps of Triumph | 92 ap, 90 agi, 103 sta, 60 crit, 60 resil, 291 arm | +50 Attack Power |
| Hands | [51464](https://www.wowhead.com/wotlk/item=51464) Wrathful Gladiator's Silk Handguards | 140 sp, 145 sta, 64 int, 77 crit, 85 resil, 225 arm | 40182 (+5 Spell Power); +28 Spell Power | [51493](https://www.wowhead.com/wotlk/item=51493) Wrathful Gladiator's Leather Gloves | 129 ap, 119 agi, 145 sta, 77 crit, 85 resil, 424 arm | 40114 (bonus lost); +44 Attack Power |
| Waist | [51337](https://www.wowhead.com/wotlk/item=51337) Wrathful Gladiator's Cord of Alacrity | 132 sp, 137 sta, 61 int, 72 haste, 80 resil, 199 arm | 40113 40155 (bonus lost) | [51368](https://www.wowhead.com/wotlk/item=51368) Wrathful Gladiator's Belt of Triumph | 122 ap, 112 agi, 137 sta, 72 crit, 80 resil, 374 arm | 40114 40114 (bonus lost) |
| Legs | [51466](https://www.wowhead.com/wotlk/item=51466) Wrathful Gladiator's Silk Trousers | 182 sp, 195 sta, 87 int, 98 crit, 114 resil, 316 arm | 40155 40182 (+7 Spell Power); +40 Resilience and +28 Stamina | [51495](https://www.wowhead.com/wotlk/item=51495) Wrathful Gladiator's Leather Legguards | 174 ap, 155 agi, 195 sta, 98 crit, 114 resil, 594 arm | 40114 49110 (+6 Agility); +75 Attack Power and +22 Critical Strike |
| Feet | [51338](https://www.wowhead.com/wotlk/item=51338) Wrathful Gladiator's Treads of Alacrity | 132 sp, 137 sta, 61 int, 72 haste, 80 resil, 243 arm | 40128 (+4 Resilience); +15 Stamina and 8% speed | [51369](https://www.wowhead.com/wotlk/item=51369) Wrathful Gladiator's Boots of Triumph | 122 ap, 112 agi, 137 sta, 72 crit, 80 resil, 457 arm | 40158 (+4 Resilience); +15 Stamina and 8% speed |
| Ring | [51336](https://www.wowhead.com/wotlk/item=51336) Wrathful Gladiator's Band of Dominance | 106 sp, 103 sta, 46 int, 60 crit, 60 resil | - | [50402](https://www.wowhead.com/wotlk/item=50402) Ashen Band of Endless Vengeance | 135 ap, 88 agi, 84 sta, 59 crit, 59 hit | 40158 (+4 Agility) |
| Ring | [50398](https://www.wowhead.com/wotlk/item=50398) Ashen Band of Endless Destruction | 101 sp, 73 sta, 73 int, 64 haste, 51 hit | 40155 (+5 Spell Power) | [51358](https://www.wowhead.com/wotlk/item=51358) Wrathful Gladiator's Band of Triumph | 181 ap, 136 sta, 60 crit, 60 resil | - |
| Trinket | [51377](https://www.wowhead.com/wotlk/item=51377) Medallion of the Alliance | 153 resil | - | [51377](https://www.wowhead.com/wotlk/item=51377) Medallion of the Alliance | 153 resil | - |
| Trinket | [54588](https://www.wowhead.com/wotlk/item=54588) Charred Twilight Scale | 184 haste | - | [54590](https://www.wowhead.com/wotlk/item=54590) Sharpened Twilight Scale | 184 arp | - |
| Main hand | [51398](https://www.wowhead.com/wotlk/item=51398) Wrathful Gladiator's Blade of Celerity | 99 sta, 66 int, 836 sp, 58 haste, 58 resil; **133-374 at 1.6 s** | 40113 (bonus lost); Black Magic | [51522](https://www.wowhead.com/wotlk/item=51522) Wrathful Gladiator's Longblade | 141 ap, 118 sta, 44 crit, 52 resil; **521-782 at 2.6 s** | 40114 (bonus lost); Berserking |
| Off hand | [51408](https://www.wowhead.com/wotlk/item=51408) Wrathful Gladiator's Grimoire | 111 sp, 109 sta, 48 int, 63 resil, 79 spen | - | [51442](https://www.wowhead.com/wotlk/item=51442) Wrathful Gladiator's Dirk | 141 ap, 118 sta, 44 crit, 52 resil; **245-456 at 1.4 s** | 40114 (bonus lost); Titanium Weapon Chain |
| Ranged | [51451](https://www.wowhead.com/wotlk/item=51451) Wrathful Gladiator's Wand of Alacrity | 60 sp, 58 sta, 26 int, 34 resil, 34 haste; **554-1029 at 1.9 s** | - | [51535](https://www.wowhead.com/wotlk/item=51535) Wrathful Gladiator's War Edge | 102 ap, 77 sta, 34 crit, 34 resil; **448-672 at 1.9 s** | - |

- **Mage set** [779](https://www.wowhead.com/wotlk/item-set=779), five pieces: 2 give +100 resil (56509) and +29 sp (71852); 4 give +88 sp (71860) and Polymorph 0.15 s faster (44302).
- **Rogue set** [776](https://www.wowhead.com/wotlk/item-set=776), five pieces: 2 give +100 resil (56449) and +50 ap (71850); 4 give +150 ap (71858) and +10 maximum energy (21975).
- **Mage gems:** 41285 Chaotic Skyflare (+21 crit, 3% critical damage; needs two blue, which the two 40182 are), 40155 +12 sp +10 haste, 40128 +20 haste, 40113 +23 sp, 40182 +10 haste +13 spen.
- **Rogue gems:** 41398 Relentless Earthsiege (+21 agi, 3% critical damage; needs one of each colour, which 49110 alone is), 40114 +40 ap, 40158 +20 ap +10 resil, 49110 +10 all stats. Against plate, players used 40117 (+20 arp) instead of 40114.

## 3. Starter gear (a fresh level 80, seasons 5-6)
Blue crafted pieces and the lowest epics with resilience. Neck, cloak and one ring are crafted epics; we think they came with patch 3.1, season 6. These sets are our own assembly, not from a guide.

| Slot | Mage: item | Stats | Gems (socket bonus); enchant | Rogue: item | Stats | Gems (socket bonus); enchant |
|---|---|---|---|---|---|---|
| Head | [41943](https://www.wowhead.com/wotlk/item=41943) Savage Gladiator's Silk Cowl | 73 sp, 88 sta, 39 int, 36 crit, 36 resil, 236 arm | 41285 40051 (+8 Resilience); +29 Spell Power and +20 Resilience | [41644](https://www.wowhead.com/wotlk/item=41644) Savage Gladiator's Leather Helm | 46 ap, 62 agi, 90 sta, 36 crit, 51 resil, 443 arm | 41398 39999 (+8 Critical Strike); +50 Attack Power and +20 Resilience |
| Neck | [45813](https://www.wowhead.com/wotlk/item=45813) Sky Sapphire Amulet | 50 sp, 42 sta, 29 int, 28 crit, 29 resil | - | [45812](https://www.wowhead.com/wotlk/item=45812) Emerald Choker | 86 ap, 64 sta, 28 crit, 29 resil | - |
| Shoulder | [41962](https://www.wowhead.com/wotlk/item=41962) Savage Gladiator's Silk Amice | 59 sp, 66 sta, 28 int, 31 crit, 38 resil, 218 arm | 40051 (+6 Stamina); +23 Spell Power and +15 Resilience | [41646](https://www.wowhead.com/wotlk/item=41646) Savage Gladiator's Leather Spaulders | 58 ap, 50 agi, 66 sta, 30 crit, 38 resil, 409 arm | 40054 (+4 Critical Strike); +40 Attack Power and +15 Resilience |
| Back | [45810](https://www.wowhead.com/wotlk/item=45810) Cloak of Crimson Snow | 50 sp, 42 sta, 29 int, 28 crit, 29 resil, 145 arm | +35 Spell Penetration | [45811](https://www.wowhead.com/wotlk/item=45811) Frostguard Drape | 86 ap, 64 sta, 28 crit, 29 resil, 145 arm | +22 Agility |
| Chest | [41949](https://www.wowhead.com/wotlk/item=41949) Savage Gladiator's Silk Raiment | 73 sp, 88 sta, 39 int, 36 crit, 51 resil, 290 arm | 40051 40016 (+9 Stamina); +20 Resilience | [41647](https://www.wowhead.com/wotlk/item=41647) Savage Gladiator's Leather Tunic | 78 ap, 62 agi, 90 sta, 36 crit, 51 resil, 545 arm | 39999 40054 (+6 Resilience); +10 All Stats |
| Wrist | [43974](https://www.wowhead.com/wotlk/item=43974) Frostsavage Bracers | 44 sp, 39 sta, 26 int, 25 crit, 26 resil, 123 arm | +30 Spell Power | [43435](https://www.wowhead.com/wotlk/item=43435) Eviscerator's Bindings | 26 resil, 39 agi, 50 ap, 38 sta, 26 crit, 230 arm | +50 Attack Power |
| Hands | [41968](https://www.wowhead.com/wotlk/item=41968) Savage Gladiator's Silk Handguards | 59 sp, 66 sta, 28 int, 22 crit, 30 resil, 181 arm | 40106 (+5 Spell Power); +28 Spell Power | [41643](https://www.wowhead.com/wotlk/item=41643) Savage Gladiator's Leather Gloves | 58 ap, 50 agi, 66 sta, 22 crit, 30 resil, 341 arm | 39999 (bonus lost); +44 Attack Power |
| Waist | [43969](https://www.wowhead.com/wotlk/item=43969) Frostsavage Belt | 60 sp, 51 sta, 34 int, 34 crit, 34 resil, 158 arm | 40106 | [43437](https://www.wowhead.com/wotlk/item=43437) Eviscerator's Waistguard | 51 sta, 51 agi, 68 ap, 34 resil, 34 crit, 296 arm | 39999 |
| Legs | [41956](https://www.wowhead.com/wotlk/item=41956) Savage Gladiator's Silk Trousers | 73 sp, 88 sta, 39 int, 36 crit, 52 resil, 254 arm | 40051 40106 (+7 Spell Power); +50 Spell Power and +30 Stamina | [41645](https://www.wowhead.com/wotlk/item=41645) Savage Gladiator's Leather Legguards | 78 ap, 62 agi, 90 sta, 36 crit, 51 resil, 477 arm | 39999 42702 (+6 Agility); +75 Attack Power and +22 Critical Strike |
| Feet | [43970](https://www.wowhead.com/wotlk/item=43970) Frostsavage Boots | 60 sp, 51 sta, 34 int, 34 crit, 34 resil, 193 arm | +15 Stamina and 8% speed | [43439](https://www.wowhead.com/wotlk/item=43439) Eviscerator's Treads | 51 agi, 51 sta, 58 ap, 34 resil, 34 crit, 362 arm | +15 Stamina and 8% speed |
| Ring | [45808](https://www.wowhead.com/wotlk/item=45808) Runed Mana Band | 50 sp, 43 sta, 28 int, 28 crit, 29 resil | - | [45809](https://www.wowhead.com/wotlk/item=45809) Scarlet Signet | 86 ap, 65 sta, 28 crit, 29 resil | - |
| Ring | [42110](https://www.wowhead.com/wotlk/item=42110) Hateful Gladiator's Band of Dominance | 59 sp, 57 sta, 24 int, 34 crit, 33 resil | - | [42112](https://www.wowhead.com/wotlk/item=42112) Hateful Gladiator's Band of Triumph | 100 ap, 73 sta, 34 crit, 33 resil | - |
| Trinket | [42123](https://www.wowhead.com/wotlk/item=42123) Medallion of the Alliance | 84 resil | - | [42123](https://www.wowhead.com/wotlk/item=42123) Medallion of the Alliance | 84 resil | - |
| Trinket | [44912](https://www.wowhead.com/wotlk/item=44912) Flow of Knowledge | 84 resil | - | [44914](https://www.wowhead.com/wotlk/item=44914) Anvil of Titans | 84 resil | - |
| Main hand | [42343](https://www.wowhead.com/wotlk/item=42343) Savage Gladiator's Spellblade | 42 sta, 28 int, 28 crit, 28 resil, 355 sp; **57-183 at 1.6 s** | +63 Spell Power | [42224](https://www.wowhead.com/wotlk/item=42224) Savage Gladiator's Slicer | 49 sta, 22 crit, 22 resil, 66 ap; **270-406 at 2.6 s** | Berserking |
| Off hand | [42524](https://www.wowhead.com/wotlk/item=42524) Hateful Gladiator's Endgame | 57 sta, 24 int, 34 crit, 33 resil, 59 sp | - | [42217](https://www.wowhead.com/wotlk/item=42217) Savage Gladiator's Shiv | 49 sta, 22 crit, 22 resil, 66 ap; **127-237 at 1.4 s** | Titanium Weapon Chain |
| Ranged | [42448](https://www.wowhead.com/wotlk/item=42448) Savage Gladiator's Touch of Defeat | 27 sta, 12 int, 16 crit, 16 resil, 28 sp; **318-591 at 1.9 s** | - | [42444](https://www.wowhead.com/wotlk/item=42444) Savage Gladiator's War Edge | 36 sta, 16 crit, 16 resil, 48 ap; **178-267 at 1.9 s** | - |

The set bonuses are the same as above. The enchants are the best ones, which a new player would hardly buy: without them the mage loses 223 sp and the rogue 259 ap.
Gems are rare quality: 40051 +9 sp +8 haste, 40016 +16 resil, 40106 +8 haste +10 spen, 39999 +32 ap, 40054 +16 ap +8 resil, 42702 +6 all.

## 4. Totals, without class base and without buffs
| Stat | Mage: ours now | Mage S8 | Mage starter | Rogue: ours now | Rogue S8 | Rogue starter |
|---|---|---|---|---|---|---|
| strength | - | 0 | 0 | - | 20 | 16 |
| agility | - | 0 | 0 | 1100 | 1178 | 492 |
| stamina | 1300 | 1958 | 907 | 1300 | 2092 | 973 |
| intellect | 800 | 908 | 441 | - | 20 | 16 |
| spirit | 200 | **0** | 0 | - | 20 | 16 |
| hitRating | 80 | 51 | 0 | 120 | 147 | 28 |
| critRating | 500 | 529 | 471 | 500 | 927 | 466 |
| hasteRating | 300 | 784 | 56 | 200 | **0** | 0 |
| resilienceRating | 800 | 1411 | 845 | 800 | 1372 | 820 |
| attackPower / spellPower | 2200 sp | 2984 sp | 1540 sp | 1400 ap | 3037 ap | 1683 ap |
| armour | 2200 | 2240 | 1798 | 4200 | 4055 | 3248 |
| not in our list | - | 140 spen | 65 spen | - | 244 arp | - |

On the character sheet, worked out with our conversions (for example the mage's health: 6963 + 20 + (59 + 1958 - 20) x 10 = 26,953):

| | Health | Mana | Power | Crit | Haste | Hit | Armour (reduction) | Resilience |
|---|---|---|---|---|---|---|---|---|
| Mage S8 | 26,953 | 19,323 | 2984 sp | 18.97% | 23.9% | 1.94% | 2326 (13.2%) | 14.97% |
| Rogue S8 | 29,434 | - | 4677 ap | 36.30% | 0 | 4.48% | 6789 (30.8%) | 14.55% |
| Mage starter | 16,443 | 12,318 | 1540 sp | 14.90% | 1.7% | 0 | 1884 (11.0%) | 8.96% |
| Rogue starter | 18,244 | - | 2633 ap | 18.03% | 0 | 0.85% | 4610 (23.2%) | 8.70% |

Talents come on top (Malice +5% crit, both Precisions).

## 5. Check against what players reported
| Reported | Source | Ours |
|---|---|---|
| Mage in best gear: 3150-3400 sp, 135 spen, 1000-1250 haste, **1000 resil** | [Warmane forum](https://forum.warmane.com/showthread.php?t=189465), a private server on the same items. Read only as a search extract; the page did not open for us | 2984 sp, 140 spen, 784 haste, 1411 resil |
| Resilience "around 1300" at most in the last phase; haste up to 1100; about 4000 sp with trinket procs | [Warcraft Tavern](https://www.warcrafttavern.com/wotlk/guides/pvp-frost-mage-stat-priority/) | 1411; 784; 2984 + 861 from the trinket = 3845 |
| Rogue: 164-178 hit, 950-1100 resil (or 1300 for the defensive choice) | the player's guide, [Warcraft Tavern](https://www.warcrafttavern.com/wotlk/guides/pvp-subtlety-rogue-stat-priority/) | 147 hit, 1372 resil |
| Season 5: "barely 900" resilience with everything in Deadly Gladiator | [Wrath 101, December 2008](https://www.engadget.com/2008-12-25-wrath-101-resilience-at-level-80.html) | 820-845 in weaker starter gear |

The gap to the mage's 1000 resilience is raid gear. Changing ring, belt, boots, main hand and off hand to 50664, 50613, 50699, 50732 and 50719 gives
resil 1411 - 60 - 80 - 80 - 58 - 63 = **1070**, sp 2984 + 4 + 8 + 8 + 57 + 8 = **3069** and haste 784 + 60 + 18 + 18 + 13 + 68 = **961**, before three more sockets. That matches the reported trade.
So our sets are the full PvP end of the range: 300-400 more resilience and somewhat less damage than the best players wore. **No reported health or attack power was found.**

## 6. What our model cannot express, and its value on this gear
| What | On this gear | Worth |
|---|---|---|
| Armour penetration | 244 rating / 15.3953 = 15.85% | Mage's reduction 13.2% -> 11.4%: **+2.1%** physical damage. Against the rogue's armour 30.8% -> 27.3%: +5.1% |
| Expertise | 0 on S8 gear | Guides add 40-60 rating: 5-7 points at 0.25% less dodge and parry each |
| Spell penetration | 140 (79 off hand, 35 cloak, 26 gems) | Nothing here: nobody has resistance yet. It answers resistance buffs |
| Set bonuses | stats are in the totals | Not expressed: +10 energy, Polymorph -0.15 s |
| Meta gem (39957) | +3% critical damage | A spell crit x1.545 instead of x1.5, melee x2.06 instead of x2: under 1% of all damage |
| PvP trinket 51377 | removes stuns, roots and snares (42292) | Not a number. It decides fights, and neither bot has it |
| Mage trinket 54588 (75473) | 10% chance: +861 sp for 15 s | If it runs 30% of the time: +258 sp, about +6.5% on Fireball |
| Rogue trinket 54590 (75456) | 35% chance: +1472 ap for 15 s | If it runs 30% of the time: +442 ap, about 32 damage per second before armour |
| Ashen rings; Berserking (59620) | 285 sp (72416) or 480 ap (72412) for 10 s; +400 ap and -5% armour for 15 s, once a minute in emulators | Berserking about +100 ap; the rings less than the trinkets |
| Black Magic (59626) | 35% chance: +250 haste for 10 s | +7.6% haste while it runs |
| Glove use effects, boot speed (8%) | speed only as a fixed amount | Matters for kiting |

The "30% of the time" is our assumption: the DBC has no internal cooldown for these procs. Everything here is a proc, a spell modifier or a stat; only armour penetration and expertise need new stats.

### Poisons
| | Wound Poison VII (main hand) | Crippling Poison (off hand) | Deadly Poison IX (mutilate's off hand) |
|---|---|---|---|
| Item, apply spell, enchant, hit spell | 43235, 57978, 3773, 57975 | 3775, 3408, 22, 3409 | 43233, 57973, 3771, 57970 |
| Effect | 231 + 4% of ap nature damage; healing taken -50% for 15 s | speed -70% for 12 s | (74 x 4) + 12% of ap over 12 s, a tick each 3 s; stacks to 5 |
| Chance per landed hit | 21.43 a minute: 21.43 x 2.6 / 60 = **92.9%** at 2.6 s, 64.3% at 1.8 s, 50% at 1.4 s | **50%** at any speed | **30%** at any speed |
| On S8 gear | 231 + 187 = **418** | - | 296 + 561 = **857** a dose; five doses 357 a second |

- The damage has no spell power share; it uses attack power and ignores armour. At five doses, each new Deadly Poison also applies the other weapon's poison (tooltip of 57973).
- The 21.43 comes from AzerothCore's enchant proc table and agrees with the [player's table](https://esqueciarotacao.blogspot.com/2019/02/pvp-rogue-subtlety-335.html) (1.3 s 46.43%, 1.8 s 64.29%). Flat chances are in the DBC.
- Which pair: [Legacy-WoW](https://legacy-wow.com/?p=15218) has Wound and Crippling for subtlety; the mutilate guide has Wound and Deadly. Instant Poison IX (57965: 300-400 + 10% of ap) is for PvE.
- Precision (13845) also gives poisons +5% hit. Shiv (5938) applies the off hand's poison for certain.

### The talents that matter most for damage and that we lack
| Mage (frost) | From Spell.dbc | Rogue (combat) | From Spell.dbc |
|---|---|---|---|
| Ice Shards 15047 | +100% frost critical damage bonus: x1.5 becomes x2 | Dual Wield Specialization 13852 | +50% off-hand damage |
| Shatter 12983 | +50% crit against frozen targets | Vitality 61329 | +25% energy regeneration |
| Fingers of Frost 44545 | 15% on chill effects: the next 2 spells treat the target as frozen (44544) | Combat Potency 35553 | off-hand hits: 20% chance of 15 energy (35548) |
| Winter's Chill 28593 | Frostbolt +3% crit; +1% spell crit on the target, 5 times (12579) | Lightning Reflexes 13789 | +10% melee speed, +6% dodge |
| Empowered Frostbolt 31683 | +10% of sp to damage, -0.2 s (our 85.7% share becomes 95.7%) | Savage Combat 58413 | +4% ap, and poisoned targets take +4% physical damage (58683) |

Next for the mage: Ice Lance's triple damage to frozen targets, Deep Freeze 44572; for fire, Ignite 12848 (40% of the crit over 4 s). Next for the rogue: Surprise Attacks 32601 (+10%), Prey on the Weak 51689
(+20% critical damage while healthier); for assassination Vile Poisons 16515 (+20%), Improved Poisons 14117 (+20% Deadly chance); for subtlety Sinister Calling 31220 (+15% agi), Master of Subtlety 31223 (+10%).

**Our mage is impossible in WoW.** Arcane Power needs 31 points in arcane, Ice Barrier 31 in frost, Critical Mass 23 in fire: 85 of the 71 that a level 80 has (Talent.dbc rows 7, 7 and 5). Our rogue's talents do fit.

## 7. Recommendation and finished rows
**Season 8.** Our spell ranks, talents and resilience rule are those of 3.3.5a, which is season 8; all guides found describe it; and its resilience sits right at the 15% where the critical damage cap (33%) is reached.
Starter gear is a good second table for new characters later. Both sides get the same kind of gear: vendor, reputation ring, one raid trinket.

`loadout_stats.txt` (these replace all rows; `mage_spirit` and `rogue_hasteRating` disappear, `rogue_strength` is new):

```
# WoW 3.3.5a, season 8: the sum of the items, gems, enchants and set bonuses in docs/audit/audit-12-gear.md. Without procs.
[mage_stamina]
class = mage
stat = stamina
value = 1958
[mage_intellect]
class = mage
stat = intellect
value = 908
[mage_hitRating]
class = mage
stat = hitRating
value = 51
[mage_critRating]
class = mage
stat = critRating
value = 529
[mage_hasteRating]
class = mage
stat = hasteRating
value = 784
[mage_resilienceRating]
class = mage
stat = resilienceRating
value = 1411
[mage_spellPower]
class = mage
stat = spellPower
value = 2984
[mage_armour]
class = mage
stat = armour
value = 2240
[rogue_strength]
class = rogue
stat = strength
value = 20
[rogue_agility]
class = rogue
stat = agility
value = 1178
[rogue_stamina]
class = rogue
stat = stamina
value = 2092
[rogue_hitRating]
class = rogue
stat = hitRating
value = 147
[rogue_critRating]
class = rogue
stat = critRating
value = 927
[rogue_resilienceRating]
class = rogue
stat = resilienceRating
value = 1372
[rogue_attackPower]
class = rogue
stat = attackPower
value = 3037
[rogue_armour]
class = rogue
stat = armour
value = 4055
```

`loadout_weapons.txt`:

```
[rogue_sword]   # 51522
class = rogue
hand = main
speedMs = 2600
normalizedSpeedMs = 2400
damageMin = 521
damageMax = 782
[rogue_dagger]  # 51442
class = rogue
hand = off
speedMs = 1400
normalizedSpeedMs = 1700
damageMin = 245
damageMax = 456
[mage_dagger]   # 51398
class = mage
hand = main
speedMs = 1600
normalizedSpeedMs = 1700
damageMin = 133
damageMax = 374
```

Tried in a copy outside the repository: they load. Two tests hold numbers from the old gear and must be worked out again: `numbers.d` line 22 and `situations.d` line 114.

## 8. Why does the mage win?
**By hand.** Time to kill = what must be removed / damage per second. The mage's Ice Barrier absorbs 3300 + 80.68% of sp: 5,075 with the old gear, 5,707 with S8. Damage per match and lengths are means of 200 bot fights on flat ground.

| | Mage must remove | at | Time | Rogue must remove | at | Time | Rogue slower by |
|---|---|---|---|---|---|---|---|
| Gear now | 21,514 | 21,427 / 37.4 s = 573 | 37.5 s | 20,373 + 5,075 = 25,448 | 20,051 / 37.4 s = 536 | 47.5 s | **27%** |
| S8 gear | 29,434 | 29,361 / 43.1 s = 681 | 43.2 s | 26,953 + 5,707 = 32,660 | 27,290 / 43.1 s = 633 | 51.6 s | **19%** |

Gear moves the gap from 27% to 19%, which is far from closing it. One Wound Poison hit on the S8 mage does 418 x (1 - 2 x 14.97%) = 293, or 272 with its 92.9% chance. About 17 landed main-hand hits in a fight give 17 x 272 = 4,600,
or 4,600 / 45 s = **+16% at most**; in the simulated fights it was 633 -> 700, +11%. So poison alone roughly closes the gap, and the talents (+50% off hand, +45% energy, +10% speed) go past it.

**Measured**, in a scratch copy of commit `ecc9bc4`, with 800 fights each (flat and arena, both sides). Poison and talents were **imitated with existing rows**, not implemented:

| Case | Mage wins |
|---|---|
| Gear now | 94.8% |
| S8 gear on both | **96.1%** |
| Starter gear on both | 95.8% |
| S8, and Wound Poison (as +373 main-hand weapon damage) | **70.9%** |
| S8, and the five rogue talents plus Surprise Attacks | **17.8%** |
| S8, both of those for the rogue | 6.4% |
| S8, and only the mage's missing talents (frost crit x2, Empowered Frostbolt, +18% crit for the rest) | 99.8% |
| S8, poison, and the missing talents of both | **22.8%** |
| S8, and the mage's talents made legal (no Arcane Power, Critical Mass, Improved Fireball) | 88.8% |
| S8, legal mage, and Wound Poison | 55.8% |
| S8, legal mage, poison, and the missing talents of both | 8.1% |

**Answer.** Gear: no. Poison: about a quarter of the mage's wins. Rogue talents: the largest part. The impossible mage build: some, 7 to 15 points.
The result flips easily: a 10% change in damage moves the win rate by 25 points, so do not tune anything from these numbers.
The last rows do **not** mean that rogues beat mages in WoW. The bots are unfair to the mage: its bot stands still, never kites or uses Blink, the Water Elemental, Deep Freeze or a shattered Ice Lance, and those win the real fight.

## 9. Decisions
1. Adopt the season 8 rows above? Recommended. 2. Give the mage a legal build: frost (drop Arcane Power and Critical Mass), since five of our spells are frost? Recommended.
3. Rogue build: stay combat with a sword (fits the spells we have), or go to subtlety with daggers, which is what arena players chose but needs Hemorrhage, Ambush, Shadowstep and Shadow Dance?
4. Order of work: poisons, then the rogue's five talents and the mage's five **together**. Adding one side alone will swing the fights.

## Not checked
- No recording, armory page or sheet from 2010. The only full set of reported numbers is a private server's, seen as a search extract. Health and attack power were never compared. Icy Veins refused automated reading and was left alone.
- Item prices, rating requirements, and when the starter items could be bought. Whether the third-party guides were right for 2010.
- Whether poisons can be critical hits, and their hit roll; internal cooldowns of trinkets, rings and enchants; the once-a-minute rate of Berserking beyond one emulator's table.
- Socket bonuses were applied by our own colour rule. Professions' own bonuses (ring enchants, belt and glove devices, extra sockets) are left out; with two professions a player gains roughly 80 ap or 46 sp.
- The imitation is rough: poison was multiplied by crits and Aggression (reduced by 1/1.2 for that), Combat Potency was a fixed +2 energy a second, Surprise Attacks also raised Eviscerate, Shatter was an average, and Ice Shards also raised fire crits.
- Scripts and raw output are in the session's scratch directory and will not last.

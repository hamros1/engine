# Audit 12: real level 80 PvP gear for one mage and one rogue

What it answers: what a mage and a rogue wore in season 8, what it adds up to, what players reported, and the numbers of poisons and the main damage talents.
**Used today:** the season 8 totals of section 4 are the rows of `data/baseline/loadout_stats.txt` and `loadout_weapons.txt`, for the Mage and Rogue that test the rules. The Living Weapon has the same totals without resilience (`data/classes`). Items themselves do not exist: gear is equal for everyone ([DESIGN](../DESIGN.md#decided)), so sections 2 and 3 are only the origin of the sums.

Short names: sta stamina, int intellect, agi agility, sp spell power, ap attack power, resil resilience rating, arp armour penetration rating, spen spell penetration, arm armour. WG, SG and HG are Wrathful, Savage and Hateful Gladiator's. An item number opens at `wowhead.com/wotlk/item=NUMBER`.

## 1. Sources
- **Item stats:** AzerothCore's public table `item_template` (SQL text, downloaded, never run). 43 of the items, with all season 8 pieces, were compared with Wowhead's WotLK tooltips
  (`nether.wowhead.com/wotlk/tooltip/item/ID`): no differences in stats, armour or damage. - **Gems, enchants, set bonuses, meta conditions, spells, talents:** the 3.3.5a DBC files (GemProperties, SpellItemEnchantment and its Condition file, ItemSet, Spell, Talent).
- **Which gear:** Warcraft Tavern's lists by season for [frost mage](https://www.warcrafttavern.com/wotlk/guides/frost-mage-pvp-gear-bis/) and [subtlety rogue](https://www.warcrafttavern.com/wotlk/guides/pvp-subtlety-rogue-best-in-slot-bis-pre-raid-gear/), its [mage gems](https://www.warcrafttavern.com/wotlk/guides/frost-mage-pvp-glyphs-gems-enchants-consumables/), [rogue gems](https://www.warcrafttavern.com/wotlk/guides/pvp-subtlety-rogue-gems-enchants-consumables/) and [mutilate](https://www.warcrafttavern.com/wotlk/guides/pvp-mutilate-rogue/) pages, [Legacy-WoW](https://legacy-wow.com/?p=15218) and a [player's subtlety guide](https://esqueciarotacao.blogspot.com/2019/02/pvp-rogue-subtlety-335.html). All were written years after 2010. **No armory snapshot from 2010 was found.**

## 2. Season 8: frost mage, and combat rogue with sword and dagger
Wrathful from the vendor, the Ashen Verdict ring, and one raid trinket each. The weapons are the item level 277 versions, which we believe needed a high arena rating.
The guides list subtlety and mutilate with two daggers. Our test rogue uses Sinister Strike, so it has a slow sword; the armour is the same. A dagger main hand would be 51518 Spike, 360-541 at 1.8 s.

| Slot | Mage: item | Stats | Gems (socket bonus); enchant | Rogue: item | Stats | Gems (socket bonus); enchant |
|---|---|---|---|---|---|---|
| Head | 51465 WG Silk Cowl | 182 sp, 195 sta, 87 int, 98 crit, 98 resil, 293 arm | 41285 40155 (+8 Resilience); +29 Spell Power and +20 Resilience | 51494 WG Leather Helm | 174 ap, 155 agi, 195 sta, 98 crit, 98 resil, 551 arm | 41398 40114 (+8 Critical Strike); +50 Attack Power and +20 Resilience |
| Neck | 51333 WG Pendant of Subjugation | 106 sp, 103 sta, 46 int, 60 haste, 60 resil | - | 51353 WG Pendant of Sundering | 181 ap, 136 sta, 60 arp, 60 resil | - |
| Shoulder | 51467 WG Silk Amice | 140 sp, 145 sta, 64 int, 77 crit, 85 resil, 271 arm | 40155 (+6 Stamina); +23 Spell Power and +15 Resilience | 51496 WG Leather Spaulders | 129 ap, 119 agi, 145 sta, 77 crit, 85 resil, 509 arm | 40158 (+4 Critical Strike); +40 Attack Power and +15 Resilience |
| Back | 51332 WG Cloak of Subjugation | 106 sp, 103 sta, 46 int, 60 haste, 60 resil, 177 arm | +35 Spell Penetration | 51356 WG Cloak of Victory | 181 ap, 136 sta, 60 hit, 60 resil, 177 arm | +22 Agility |
| Chest | 51463 WG Silk Raiment | 182 sp, 195 sta, 87 int, 98 crit, 114 resil, 361 arm | 40155 40128 (+9 Stamina); +20 Resilience | 51492 WG Leather Tunic | 174 ap, 155 agi, 195 sta, 98 crit, 114 resil, 678 arm | 40114 40158 (+6 Resilience); +10 All Stats |
| Wrist | 51339 WG Cuffs of Alacrity | 106 sp, 103 sta, 46 int, 60 haste, 60 resil, 155 arm | +30 Spell Power | 51370 WG Armwraps of Triumph | 92 ap, 90 agi, 103 sta, 60 crit, 60 resil, 291 arm | +50 Attack Power |
| Hands | 51464 WG Silk Handguards | 140 sp, 145 sta, 64 int, 77 crit, 85 resil, 225 arm | 40182 (+5 Spell Power); +28 Spell Power | 51493 WG Leather Gloves | 129 ap, 119 agi, 145 sta, 77 crit, 85 resil, 424 arm | 40114 (bonus lost); +44 Attack Power |
| Waist | 51337 WG Cord of Alacrity | 132 sp, 137 sta, 61 int, 72 haste, 80 resil, 199 arm | 40113 40155 (bonus lost) | 51368 WG Belt of Triumph | 122 ap, 112 agi, 137 sta, 72 crit, 80 resil, 374 arm | 40114 40114 (bonus lost) |
| Legs | 51466 WG Silk Trousers | 182 sp, 195 sta, 87 int, 98 crit, 114 resil, 316 arm | 40155 40182 (+7 Spell Power); +40 Resilience and +28 Stamina | 51495 WG Leather Legguards | 174 ap, 155 agi, 195 sta, 98 crit, 114 resil, 594 arm | 40114 49110 (+6 Agility); +75 Attack Power and +22 Critical Strike |
| Feet | 51338 WG Treads of Alacrity | 132 sp, 137 sta, 61 int, 72 haste, 80 resil, 243 arm | 40128 (+4 Resilience); +15 Stamina and 8% speed | 51369 WG Boots of Triumph | 122 ap, 112 agi, 137 sta, 72 crit, 80 resil, 457 arm | 40158 (+4 Resilience); +15 Stamina and 8% speed |
| Ring | 51336 WG Band of Dominance | 106 sp, 103 sta, 46 int, 60 crit, 60 resil | - | 50402 Ashen Band of Endless Vengeance | 135 ap, 88 agi, 84 sta, 59 crit, 59 hit | 40158 (+4 Agility) |
| Ring | 50398 Ashen Band of Endless Destruction | 101 sp, 73 sta, 73 int, 64 haste, 51 hit | 40155 (+5 Spell Power) | 51358 WG Band of Triumph | 181 ap, 136 sta, 60 crit, 60 resil | - |
| Trinket | 51377 Medallion of the Alliance | 153 resil | - | 51377 Medallion of the Alliance | 153 resil | - |
| Trinket | 54588 Charred Twilight Scale | 184 haste | - | 54590 Sharpened Twilight Scale | 184 arp | - |
| Main hand | 51398 WG Blade of Celerity | 99 sta, 66 int, 836 sp, 58 haste, 58 resil; **133-374 at 1.6 s** | 40113 (bonus lost); Black Magic | 51522 WG Longblade | 141 ap, 118 sta, 44 crit, 52 resil; **521-782 at 2.6 s** | 40114 (bonus lost); Berserking |
| Off hand | 51408 WG Grimoire | 111 sp, 109 sta, 48 int, 63 resil, 79 spen | - | 51442 WG Dirk | 141 ap, 118 sta, 44 crit, 52 resil; **245-456 at 1.4 s** | 40114 (bonus lost); Titanium Weapon Chain |
| Ranged | 51451 WG Wand of Alacrity | 60 sp, 58 sta, 26 int, 34 resil, 34 haste; **554-1029 at 1.9 s** | - | 51535 WG War Edge | 102 ap, 77 sta, 34 crit, 34 resil; **448-672 at 1.9 s** | - |

- **Mage set** 779, five pieces: 2 give +100 resil (56509) and +29 sp (71852); 4 give +88 sp (71860) and Polymorph 0.15 s faster (44302).
- **Rogue set** 776, five pieces: 2 give +100 resil (56449) and +50 ap (71850); 4 give +150 ap (71858) and +10 maximum energy (21975).
- **Mage gems:** 41285 Chaotic Skyflare (+21 crit, 3% critical damage; needs two blue, which the two 40182 are), 40155 +12 sp +10 haste, 40128 +20 haste, 40113 +23 sp, 40182 +10 haste +13 spen.
- **Rogue gems:** 41398 Relentless Earthsiege (+21 agi, 3% critical damage; needs one of each colour, which 49110 alone is), 40114 +40 ap, 40158 +20 ap +10 resil, 49110 +10 all stats. Against plate, players used 40117 (+20 arp) instead of 40114.

## 3. Starter gear (a fresh level 80, seasons 5-6)
Blue crafted pieces and the lowest epics with resilience. Neck, cloak and one ring are crafted epics; we think they came with patch 3.1, season 6. These sets are our own assembly, not from a guide.

| Slot | Mage: item | Stats | Gems (socket bonus); enchant | Rogue: item | Stats | Gems (socket bonus); enchant |
|---|---|---|---|---|---|---|
| Head | 41943 SG Silk Cowl | 73 sp, 88 sta, 39 int, 36 crit, 36 resil, 236 arm | 41285 40051 (+8 Resilience); +29 Spell Power and +20 Resilience | 41644 SG Leather Helm | 46 ap, 62 agi, 90 sta, 36 crit, 51 resil, 443 arm | 41398 39999 (+8 Critical Strike); +50 Attack Power and +20 Resilience |
| Neck | 45813 Sky Sapphire Amulet | 50 sp, 42 sta, 29 int, 28 crit, 29 resil | - | 45812 Emerald Choker | 86 ap, 64 sta, 28 crit, 29 resil | - |
| Shoulder | 41962 SG Silk Amice | 59 sp, 66 sta, 28 int, 31 crit, 38 resil, 218 arm | 40051 (+6 Stamina); +23 Spell Power and +15 Resilience | 41646 SG Leather Spaulders | 58 ap, 50 agi, 66 sta, 30 crit, 38 resil, 409 arm | 40054 (+4 Critical Strike); +40 Attack Power and +15 Resilience |
| Back | 45810 Cloak of Crimson Snow | 50 sp, 42 sta, 29 int, 28 crit, 29 resil, 145 arm | +35 Spell Penetration | 45811 Frostguard Drape | 86 ap, 64 sta, 28 crit, 29 resil, 145 arm | +22 Agility |
| Chest | 41949 SG Silk Raiment | 73 sp, 88 sta, 39 int, 36 crit, 51 resil, 290 arm | 40051 40016 (+9 Stamina); +20 Resilience | 41647 SG Leather Tunic | 78 ap, 62 agi, 90 sta, 36 crit, 51 resil, 545 arm | 39999 40054 (+6 Resilience); +10 All Stats |
| Wrist | 43974 Frostsavage Bracers | 44 sp, 39 sta, 26 int, 25 crit, 26 resil, 123 arm | +30 Spell Power | 43435 Eviscerator's Bindings | 26 resil, 39 agi, 50 ap, 38 sta, 26 crit, 230 arm | +50 Attack Power |
| Hands | 41968 SG Silk Handguards | 59 sp, 66 sta, 28 int, 22 crit, 30 resil, 181 arm | 40106 (+5 Spell Power); +28 Spell Power | 41643 SG Leather Gloves | 58 ap, 50 agi, 66 sta, 22 crit, 30 resil, 341 arm | 39999 (bonus lost); +44 Attack Power |
| Waist | 43969 Frostsavage Belt | 60 sp, 51 sta, 34 int, 34 crit, 34 resil, 158 arm | 40106 | 43437 Eviscerator's Waistguard | 51 sta, 51 agi, 68 ap, 34 resil, 34 crit, 296 arm | 39999 |
| Legs | 41956 SG Silk Trousers | 73 sp, 88 sta, 39 int, 36 crit, 52 resil, 254 arm | 40051 40106 (+7 Spell Power); +50 Spell Power and +30 Stamina | 41645 SG Leather Legguards | 78 ap, 62 agi, 90 sta, 36 crit, 51 resil, 477 arm | 39999 42702 (+6 Agility); +75 Attack Power and +22 Critical Strike |
| Feet | 43970 Frostsavage Boots | 60 sp, 51 sta, 34 int, 34 crit, 34 resil, 193 arm | +15 Stamina and 8% speed | 43439 Eviscerator's Treads | 51 agi, 51 sta, 58 ap, 34 resil, 34 crit, 362 arm | +15 Stamina and 8% speed |
| Ring | 45808 Runed Mana Band | 50 sp, 43 sta, 28 int, 28 crit, 29 resil | - | 45809 Scarlet Signet | 86 ap, 65 sta, 28 crit, 29 resil | - |
| Ring | 42110 HG Band of Dominance | 59 sp, 57 sta, 24 int, 34 crit, 33 resil | - | 42112 HG Band of Triumph | 100 ap, 73 sta, 34 crit, 33 resil | - |
| Trinket | 42123 Medallion of the Alliance | 84 resil | - | 42123 Medallion of the Alliance | 84 resil | - |
| Trinket | 44912 Flow of Knowledge | 84 resil | - | 44914 Anvil of Titans | 84 resil | - |
| Main hand | 42343 SG Spellblade | 42 sta, 28 int, 28 crit, 28 resil, 355 sp; **57-183 at 1.6 s** | +63 Spell Power | 42224 SG Slicer | 49 sta, 22 crit, 22 resil, 66 ap; **270-406 at 2.6 s** | Berserking |
| Off hand | 42524 HG Endgame | 57 sta, 24 int, 34 crit, 33 resil, 59 sp | - | 42217 SG Shiv | 49 sta, 22 crit, 22 resil, 66 ap; **127-237 at 1.4 s** | Titanium Weapon Chain |
| Ranged | 42448 SG Touch of Defeat | 27 sta, 12 int, 16 crit, 16 resil, 28 sp; **318-591 at 1.9 s** | - | 42444 SG War Edge | 36 sta, 16 crit, 16 resil, 48 ap; **178-267 at 1.9 s** | - |

The set bonuses are the same as above. The enchants are the best ones, which a new player would hardly buy: without them the mage loses 223 sp and the rogue 259 ap.
Gems are rare quality: 40051 +9 sp +8 haste, 40016 +16 resil, 40106 +8 haste +10 spen, 39999 +32 ap, 40054 +16 ap +8 resil, 42702 +6 all.

## 4. Totals, without class base and without buffs
| Stat | Mage S8 | Mage starter | Rogue S8 | Rogue starter |
|---|---|---|---|---|
| strength | 0 | 0 | 20 | 16 |
| agility | 0 | 0 | 1178 | 492 |
| stamina | 1958 | 907 | 2092 | 973 |
| intellect | 908 | 441 | 20 | 16 |
| spirit | **0** | 0 | 20 | 16 |
| hitRating | 51 | 0 | 147 | 28 |
| critRating | 529 | 471 | 927 | 466 |
| hasteRating | 784 | 56 | **0** | 0 |
| resilienceRating | 1411 | 845 | 1372 | 820 |
| attackPower / spellPower | 2984 sp | 1540 sp | 3037 ap | 1683 ap |
| armour | 2240 | 1798 | 4055 | 3248 |
| not in our list | 140 spen | 65 spen | 244 arp | - |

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

## 6. What our rules leave out, and its value on this gear
| What | On this gear | Worth |
|---|---|---|
| Armour penetration | 244 rating / 15.3953 = 15.85% | Mage's reduction 13.2% -> 11.4%: **+2.1%** physical damage. Against the rogue's armour 30.8% -> 27.3%: +5.1% |
| Expertise | 0 on S8 gear | Guides add 40-60 rating: 5-7 points at 0.25% less dodge and parry each |
| Spell penetration | 140 (79 off hand, 35 cloak, 26 gems) | Nothing here: nobody has resistance yet. It answers resistance buffs |
| Set bonuses | stats are in the totals | Not expressed: +10 energy, Polymorph -0.15 s |
| Meta gem (39957) | +3% critical damage | A spell crit x1.545 instead of x1.5, melee x2.06 instead of x2: under 1% of all damage |
| PvP trinket 51377 | removes stuns, roots and snares (42292) | Not a number. It decides fights |
| Mage trinket 54588 (75473) | 10% chance: +861 sp for 15 s | If it runs 30% of the time: +258 sp, about +6.5% on Fireball |
| Rogue trinket 54590 (75456) | 35% chance: +1472 ap for 15 s | If it runs 30% of the time: +442 ap, about 32 damage per second before armour |
| Ashen rings; Berserking (59620) | 285 sp (72416) or 480 ap (72412) for 10 s; +400 ap and -5% armour for 15 s, once a minute in emulators | Berserking about +100 ap; the rings less than the trinkets |
| Black Magic (59626) | 35% chance: +250 haste for 10 s | +7.6% haste while it runs |
| Glove use effects, boot speed (8%) | speed only as a fixed amount | Matters for kiting |

The "30% of the time" is our assumption: the DBC has no internal cooldown for these procs. Everything here is a proc, a spell modifier or a stat; only armour penetration and expertise need new stats.

### Poisons

Wound and Crippling Poison are built (`rogue_wound_poison`, `rogue_crippling_poison`).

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

### The talents that matter most for damage

All ten are built, and Ice Lance's triple damage to frozen targets.

| Mage (frost) | From Spell.dbc | Rogue (combat) | From Spell.dbc |
|---|---|---|---|
| Ice Shards 15047 | +100% frost critical damage bonus: x1.5 becomes x2 | Dual Wield Specialization 13852 | +50% off-hand damage |
| Shatter 12983 | +50% crit against frozen targets | Vitality 61329 | +25% energy regeneration |
| Fingers of Frost 44545 | 15% on chill effects: the next 2 spells treat the target as frozen (44544) | Combat Potency 35553 | off-hand hits: 20% chance of 15 energy (35548) |
| Winter's Chill 28593 | Frostbolt +3% crit; +1% spell crit on the target, 5 times (12579) | Lightning Reflexes 13789 | +10% melee speed, +6% dodge |
| Empowered Frostbolt 31683 | +10% of sp to damage, -0.2 s (our 85.7% share becomes 95.7%) | Savage Combat 58413 | +4% ap, and poisoned targets take +4% physical damage (58683) |

Not built, for the mage: Deep Freeze 44572; for fire, Ignite 12848 (40% of the crit over 4 s). For the rogue: Surprise Attacks 32601 (+10%), Prey on the Weak 51689
(+20% critical damage while healthier); for assassination Vile Poisons 16515 (+20%), Improved Poisons 14117 (+20% Deadly chance); for subtlety Sinister Calling 31220 (+15% agi), Master of Subtlety 31223 (+10%).

**A level 80 has 71 talent points.** Arcane Power needs 31 in arcane, Ice Barrier 31 in frost, Critical Mass 23 in fire (Talent.dbc rows 7, 7 and 5): 85 together. So our mage is frost, without Arcane Power, Improved Fireball and Critical Mass.

## 7. Was it the gear?

The mage won about 95 of 100 bot fights when this was written. **Gear was not the reason:** season 8 for both gave 96, starter gear 96. Imitated Wound Poison brought it to 71, the missing rogue talents to 18. A change of 10% in damage moved the win rate by about 25 points.
So **do not tune numbers from bot fights**: the bots stood still, and never kited or used Blink. Season 8 was chosen because our ranks, talents and resilience rule are those of 3.3.5a.

## Not checked

- No recording, armory page or sheet from 2010. The only full set of reported numbers is a private server's, seen as a search extract. Health and attack power were never compared. Icy Veins refused automated reading and was left alone.
- Item prices, rating requirements, and when the starter items could be bought. Whether the third-party guides were right for 2010.
- Whether poisons can be critical hits, and their hit roll; internal cooldowns of trinkets, rings and enchants; the once-a-minute rate of Berserking beyond one emulator's table.
- Socket bonuses were applied by our own colour rule. Professions' own bonuses (ring enchants, belt and glove devices, extra sockets) are left out; with two professions a player gains roughly 80 ap or 46 sp.

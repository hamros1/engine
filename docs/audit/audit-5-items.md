# Audit 5: items, economy and character progression

How WoW 3.3.5a stores characters and handles items, money, trade, mail, auctions, skills and achievements, and where the emulators lose or duplicate things.
**Used today: nothing.** Gear is equal, and there is no trade, vendor, auction or loot ([DESIGN.md](../DESIGN.md)). Fixed loadouts stand in for items (`loadout_stats`, `loadout_weapons`).
**Still needed later:** §2 and §21 for saving characters (step 6). The design that came out of this file is in SERVER.md, "Durable state" and "Item transactions".

**References.** `TC:` and `AC:` relative to `src/server/game`, `CM:`, `VM:` (1.12) and `AN:` relative to `src/game`, `DM:` dmangos `docs`, `WC:` client `Source`; where they are: [audit 1](audit-1-combat.md).

| Short name | Path |
|---|---|
| TC `Player.cpp` | `Entities/Player/Player.cpp` |
| TC `Item.cpp` | `Entities/Item/Item.cpp` |
| TC `SpellEffects.cpp` | `Spells/SpellEffects.cpp` |
| TC `Guild.cpp` | `Guilds/Guild.cpp` |
| TC `World.cpp` | `World/World.cpp` |
| TC `*Handler.cpp` | `Handlers/` |
| TC `AuctionHouseMgr.cpp` | `AuctionHouse/` |
| TC `Mail.cpp` | `Mails/` |
| WC `Player_C`, `Item_C`, `Bag_C`, `Trade_C` | `Object/ObjectClient/` |
| WC `*Rec.h` | `DB/Rec/` |

A default named "config" is the emulator's own. It is evidence, not proof, of Blizzard's number.

## 0. Main findings

1. **All emulators change memory first and save later.** Nothing checks that the write worked, except at character creation (TC:CharacterHandler.cpp:587-600).
2. **One transaction is right, but not enough.** Trade, mail, bids and guild bank moves already use one in TC. The losses and duplications come from what surrounds them: loot, purchases, quest rewards, crafting, refunds, deposits, reward mail (§21).

## 1. Character creation

- **Checks, in order:** faction, race and class allowed; expansion; name valid and not reserved; name free; account limit; realm limit; hero-class limits; then create (TC:CharacterHandler.cpp:273-615, again 431). 50 characters per account (config, TC:World.cpp:853-861).
- **The character gets** start level and money (TC:Player.cpp:462-468; money 0 or 2000, Death Knight level 55, TC:World.cpp:913-940), skills and spells (490-491), action buttons (494), an outfit by race, class and sex (498), then a second pass that equips what had no place in the first (540-570).
- **Data:** `playercreateinfo*` (TC:Globals/ObjectMgr.cpp:3899, 3985), CharStartOutfit. In code: the hero class id, and the number of food and drink items (TC:Player.cpp:515-525).
- **Avoid:** the name is checked against a cache just before saving (TC:CharacterHandler.cpp:549-552), which works only with one world process. A unique index must decide.

## 2. Saving, loading and what is persisted

- A save writes about 75 character columns at once, then inventory, quests, talents, spells, cooldowns, actions, auras, skills, achievements, reputation, equipment sets, glyphs and pet (TC:Player.cpp:18996-19320). Autosave: 15 minutes (TC:World.cpp:719). Only changed items are written (TC:Player.cpp:19438+). Trade uses a short save: inventory and the absolute gold value (19323-19335).
- **Loading** puts every item through the normal "can it go here" rules. A misfit is mailed back; an item whose bag is missing loses its inventory row and is only logged (17827-17960). Conjured items vanish after 15 minutes offline (17987). Items of finished holidays are deleted (18056-18068).
- **Easy to forget:** played time, rest, talent reset price and date, explored areas, taxi nodes, titles, bank slots, action buttons, drunk state, item durations, charges and durability.
- **Avoid:** enchantments and charges as strings of numbers in one column (TC:Item.cpp:349-363, 455-475). An unknown item id **deletes the player's item** at load (TC:Player.cpp:18086-18091), so a bad content release destroys property.

## 3. Levels, experience and rested bonus

- No XP when dead, XP-locked or at maximum level. Left-over XP carries over through several levels (TC:Player.cpp:2385-2432). A new level sets stats, skill maximums, talent points, glyph slots, full health and power, and may send a mail (2437-2527).
- **Kill XP:** audit 4 §11. Group bonus after a split by level (TC:Miscellaneous/Formulas.h:49-147, 218-234). Elites ×2, or ×2.75 in dungeons in TC (184-191); DM has ×2 and ×2.5 from old player notes, and reports that CMaNGOS uses 2.5 everywhere outside raids (DM:FORMULAS.md:196-235). The raid rate is a guess in TC (211-215).
- **Rest:** 5% of a level per 8 hours in an inn, about a quarter of that elsewhere offline; cap 1.5 levels; kills only (TC:Player.cpp:1086-1103, 9134-9144, 17425-17439, 20978-21006). Stored as half its displayed value.
- Primary stats depend on race, class and level, base health and mana on class and level (2446-2450).

## 4. Item templates and item instances

- An instance has id, template, owner, creator, gift sender, count, duration, up to 5 charge counters, flags, 12 enchantment places, random property and its seed, durability, played time and text (TC:Player.cpp:17829-17836; TC:Entities/Item/ItemDefines.h:149-163). The 12 places: permanent, temporary, three sockets, socket bonus, extra socket, five random properties.
- **Data:** ItemTemplate, SpellItemEnchantment, ItemRandomProperties, ItemRandomSuffix. The client caches templates it asks for.
- Loading "repairs" items from the current template (TC:Item.cpp:415-508): editing a template silently changes existing items.

## 5. Slots, bags, bank, keyring and currency tokens

- One numbered array: 19 equipment, 4 bags, 16 backpack, 28 bank, 7 bank bags, 12 buyback, 32 keys, 32 currency tokens (enum in TC:Entities/Player/Player.h).
- **Moving an item:** source exists and is not locked; slot type; bag family (quiver, herb bag); maximum count; limit category; merge into stacks first; then free slots (TC:Player.cpp:9943-10101, 10656+). A split makes a new item id (12515-12586). The client runs the same slot and family checks (WC:Player_C.cpp:10029-10104; WC:Bag_C.cpp:870-909).
- Bank slots have a rising price from data (TC:BankHandler.cpp:136-178), and the purchase is not saved at once (172-173). Tables: BankBagSlotPrices, CurrencyTypes.
- **Avoid:** slot numbers with hidden meaning; merging that compares only template and free space (TC:Item.cpp:836-850), not creator, binding and charges; currency as a hidden item in a hidden slot plus a bit mask (TC:Player.cpp:10053, 11724), while honor and arena points are separate fields.

## 6. Unique items, limit categories and binding

- Maximum owned, maximum equipped, and shared categories that limit either (TC:Player.cpp:9943-9974; ItemLimitCategory). Gems count for unique-equipped (24766-24796).
- Binding: on pickup, equip, use or quest; also by some enchants. Bound items cannot be traded, mailed or auctioned. Account-bound items can go to the same account (TC:Item.cpp:727-749, 1093-1111). Pickup binding happens when stored (TC:Player.cpp:11707-11710). The client asks before bind on equip and on use (WC:Player_C.cpp:10045-10066; WC:Item_C.cpp:1710-1716).

## 7. Refund and bind-on-pickup trade windows

- **Refund:** 2 hours of **played** time, for single items bought with an extended cost and flagged for it (TC:Item.cpp:1257-1259; TC:Player.cpp:21392-21399, 25970-26065). It looks up the current price list entry, not what was paid (25992).
- **Loot trade:** 2 hours of played time, for unstackable bound loot with more than one allowed looter, only to those looters (TC:Player.cpp:11637-11653; WC:Item_C.cpp:965-980). Enchanting or moving the item out of the inventory ends either window.
- Side rows are written **immediately**, before the item is saved (TC:Item.cpp:1175-1190; TC:Player.cpp:11650-11653).

## 8. Equipping, item stats and scaling

- **Checks, in order:** loot lock, ownership, count limit, stunned or charmed, no armour swap in combat or running arena, weapon swap timer, casting, scaling level, slot, requirements, unique-equipped, quiver, dual wield, two-hand (TC:Player.cpp:10980-11130). Then stats, spells, set count and enchants apply. A broken item gives nothing. The client mirrors requirements (WC:Player_C.cpp:6884-6935).
- **Heirlooms:** a distribution lists up to 10 stats with weights, and a table gives a budget per character level; stat = weight × budget / 10000 (7116-7136). Re-applied on level up (2475, 2497). Tables ScalingStatDistribution, ScalingStatValues.
- **Avoid:** stats added and removed by hand in a long switch (7056-7266), and the class that changes armour type at level 40 in code (11396-11412).

## 9. Random properties and suffixes

Rolled when the item is created: positive ids have fixed enchants, negative ids scale by a point budget from item level, quality and slot (TC:Entities/Item/ItemEnchantmentMgr.cpp:81-177; WC:Item_C.cpp:872-905, 1165-1177). The budget is recomputed from the template at each load (TC:Item.cpp:479-481). Tables ItemRandomProperties, ItemRandomSuffix, RandPropPoints, and a server-only chance table; chances that do not add to 100% use a second fallback roll.

## 10. Sockets, gems, enchantments and item sets

- An enchantment has up to three effects: stat, damage, equip spell, hit spell and so on. A gem points to an enchantment. Any colour fits a coloured socket; the socket bonus needs all colours matched. Meta gems fit only meta sockets and have conditions on gem counts (TC:ItemHandler.cpp:879-1049; TC:Item.cpp:940-974; TC:Player.cpp:21742-21861). The same gem given twice is checked (TC:ItemHandler.cpp:893-895).
- Permanent enchants overwrite; on a blank scroll they make a tradable scroll (TC:SpellEffects.cpp:2529-2589). Sets: count worn items, then apply spells at thresholds, sometimes with a required skill (TC:Item.cpp:43-119).
- **Data:** SpellItemEnchantment, GemProperties, SpellItemEnchantmentCondition, ItemSet.

## 11. Durability and repair

- Death in PvE: 10% of worn items (config, TC:World.cpp:624). Spirit healer: 25%, including bags (TC:NPCHandler.cpp:216). Each hit has a small chance to cost a point (config 0.5%, TC:World.cpp:637-655). At 0 the item stops working.
- Repair = lost points × cost by item level and type × quality factor, at least 1 copper (TC:Item.cpp:752-796; WC:Item_C.cpp:1240-1296). Tables DurabilityCosts, DurabilityQuality.
- TC's guild-paid repair fixes the items and then **ignores whether the guild paid** (TC:Player.cpp:4735-4740). AC puts debit and repaired items in one transaction (AC:Entities/Player/Player.cpp:4873-4898). CM checks rights and money before each item (CM:Entities/Player.cpp:5483-5514).

## 12. Using items: charges and cooldowns

- Use means "cast this spell, paid by this item". The client checks first: open, start quest, requirements, text, loot, equipped, broken, charges, bind question (WC:Item_C.cpp:1503-1717). On cast the server takes one charge; negative charges mean the item is used up at zero (TC:Spells/Spell.cpp:4728-4793). Reagents are taken after that (5035-5081).
- Cooldowns may be shared by category. Equipping an item with a use effect starts a 30 second cooldown (TC:Player.cpp:22605-22642).
- **Flaw:** stackable items with charges do not store the new count (Spell.cpp:4770-4773), and charge use is not saved until autosave.

## 13. Equipment manager

Up to 10 saved sets of item ids with ignored slots (TC:Entities/Player/EquipmentSet.h:55; TC:CharacterHandler.cpp:1475-1502). In combat only weapons change. The client finds each item and sends its position. Swaps run one at a time and the reply is always success (1515-1574), so a set can be half equipped with full bags.

## 14. Vendors, extended cost and buyback

- **Buying checks:** alive, allowed class, faction, distance, conditions, stock, reputation, all costs, money cap, reputation discount, space (TC:Player.cpp:21406-21575). Discount is 5% per rank above neutral, up to 20% (23159-23169). DM notes 10% from honored in older rules (DM:GAMEPLAY.md:615).
- An extended cost has honor, arena points, up to 5 items and an arena rating (WC:ItemExtendedCostRec.h). Selling gives the template price, less for used charges and damage (TC:Item.cpp:1148-1167). Buyback holds 12 sales; the oldest falls out (TC:Player.cpp:12978-13027) and all are lost on logout (19443-19465).
- **Flaw:** a purchase takes money, then costs, then creates the item, and **does not save** (21339-21402; AC is the same, AC:Entities/Player/Player.cpp:10959-11021).

## 15. Trade

- Both alive, not flying or stunned, same faction, within 11.11 yards (TC:TradeHandler.cpp:589-700; TC:Entities/Object/ObjectDefines.h:27). Six traded places, and a seventh that is shown but not given, for enchanting or lockpicking. Any change clears both accepts.
- When both accept: check distance, gold, caps, each item and free space for both; remove all; store all; move gold; cast the spell; save both in one transaction (TC:TradeHandler.cpp:251-547).
- Each offer has a version, and the client sends back the one it last saw (WC:Trade_C.cpp:140-146, 350-368). **TC ignores it** (TC:TradeHandler.cpp:251), so you can accept an offer that changed on the way. AC and CM check it (AC:TradeHandler.cpp:244-264; CM:Trade/TradeHandler.cpp:271); VM uses a time delay (VM:Handlers/TradeHandler.cpp:251-256).
- If an item does not fit after removal, TC tries to give it back; if that fails too it is only logged and lost, and the trade still goes on (TC:TradeHandler.cpp:181-200). AN never saves at all in its accept path and gives one side's items the wrong owner (AN:TradeHandler.cpp:208-305, line 271).

## 16. Mail

- Up to 12 items, gold, or cash on delivery (TC:Mails/Mail.h:34). 30 copper per item, or 30 without (TC:MailHandler.cpp:125). Receiver limit 100 (147-152). No bound, conjured or timed items, no full bags. Items and gold to another account arrive after 1 hour (270-283; config TC:World.cpp:1063). Mail expires after 30 days, cash on delivery after 3, GM mail after 90 (TC:Mail.cpp:200-216), then returns or is deleted.
- **Flaws:** online receivers have a second copy in memory (TC:Mail.cpp:249-283). Expired mail is returned with several separate statements (TC:Globals/ObjectMgr.cpp:6371-6410). Cash on delivery to a deleted sender disappears (TC:MailHandler.cpp:482-490). AN changes an offline player's gold by read, add, write (AN:MailSystem.cpp:536-542): the classic lost update.

## 17. Auction house

- 12, 24 or 48 hours (TC:AuctionHouseHandler.cpp:193-203). Deposit = vendor price × rate × 3 for each 12 hours, at least 1 silver (TC:AuctionHouseMgr.cpp:41, 88-118). Minimum raise 5% (880-883). The full bid is taken; the earlier bidder is repaid by mail. Seller gets bid + deposit − cut (219, 873-876), one hour later; the buyer's item comes at once (177-181, 232). In 1.12: 2, 8, 24 hours, 5% cut, 15% at neutral houses (DM:FORMULAS.md:909-930). The client computes the shown deposit (WC:Ui/AuctionHouse.cpp:2239).
- **Flaws:** the **deposit is taken later** by a batch that does not save (TC:AuctionHouseMgr.cpp:477-515); AC takes it in the same save (AC:Handlers/AuctionHouseHandler.cpp:303, 354-359). Merging stacks **deletes the old stacks in separate transactions** before the new one is saved (TC:AuctionHouseHandler.cpp:404-436; AC 405-433). All auctions live in world memory (TC:AuctionHouseMgr.cpp:306-412). Items of deleted owners are destroyed (183-186, 257-260).

## 18. Money and currencies

Copper in 32 bits, cap 2,147,483,647 (TC:Player.cpp:125), about 214,748 gold; guild banks far higher (TC:Guilds/Guild.h:62). Taking more than the balance **silently sets it to 0** and succeeds; going over the cap returns failure and callers often ignore it (TC:Player.cpp:22340-22363, TC:TradeHandler.cpp:516-519). Looted gold is lost at the cap, and so is the remainder of a division (TC:LootHandler.cpp:181-205). So: refuse, never clamp, and no "set gold" anywhere.

## 19. Guild bank

- 6 tabs of 98 places (TC:Guilds/Guild.h:50-51). Tab prices 100, 250, 500, 1000, 2500, 5000 gold, fixed in C++ (TC:Guild.cpp:98-105). Each rank has view, deposit and daily withdraw limits per tab, and a daily gold limit (2650-2699). Every move is logged.
- **Flaws:** moves are one transaction (1697-1769, 2747-2841), but buying a tab takes the gold **without saving it** (1467-1469; CM shows no save either, CM:Guilds/GuildHandler.cpp:1127). A failed store after the remove is ignored (TC:Guild.cpp:2834-2838, 972-975). Bank items have a separate table, so one item can appear in two.

## 20. Progression systems

### 20a. Skills and professions

- A skill has a value and maximum; ranks raise the maximum by 75. Two primary professions (config, TC:World.cpp:1028). Recipes are spells with yellow and grey points; green is halfway (TC:Player.cpp:5463-5490).
- **Chance to gain: the sources disagree.** TC uses steps 100, 75, 25, 0% (5452-5460; TC:World.cpp:1099-1102). AC and CM use a straight fall from yellow to grey (AC:Entities/Player/PlayerUpdates.cpp:788-800; CM:Entities/Player.cpp:6015-6023; DM:FORMULAS.md:329-345).
- Gathering goes yellow, green, grey at +25, +50, +100, and mining and skinning gains slow every 75 points (TC:Player.cpp:5496-5522). Fishing counts casts (5537-5557). Specialists can make extra items; some crafts discover recipes (TC:Skills/SkillExtraItems.cpp:223-241; TC:Skills/SkillDiscovery.cpp:158-259).
- **Data:** SkillLine, SkillLineAbility, SkillTiers, spell reagents. In code: gathering steps by skill id, the skinning formula (TC:SpellEffects.cpp:4235), bonus spell thresholds (TC:Player.cpp:5565).

### 20b. Talents, dual specialisation and glyphs

- One point per level from 10 (TC:Player.cpp:24620-24633). A talent needs 5 points spent per tier in its tree, and possibly another talent (24928-25022); only one of three prerequisites is checked (24969). Reset costs 1, 5, 10, then +5 gold up to 50, and falls 5 per month to 10 (3688-3720).
- Second specialisation from level 40 (config, TC:World.cpp:899); its index test is off by one (25671). Changing removes and re-learns all spells. The reset saves talents, while the caller takes the gold separately (3735-3801).
- Glyph slots open at levels 15, 15, 30, 50, 70, 80. By slot number the order is 15, 15, 50, 30, 70, 80 (TC:Player.cpp:24246-24255; TC:SpellEffects.cpp:3773-3782).
- **Data:** TalentTab, Talent (up to 3 prerequisites, 9 ranks, WC:TalentRec.h), GlyphProperties, GlyphSlot. A Death Knight map in code (TC:Player.cpp:24624).
- For our talents: work out the known spells from class, spec and talents each time, instead of learning and unlearning.

### 20c. Trainers

Each entry is known, available or not available: needs skill, level, up to 3 spells, earlier rank (TC:Entities/Creature/Trainer.cpp:25-231). Price has the reputation discount. Gold is taken, then the spell is learned, with no save (106-115).

### 20d. Reputation

−42000 to 42999, ranks at −6000, −3000, 0, 3000, 9000, 21000, 42000 (TC:Reputation/ReputationMgr.cpp:37-59). Start value by race and class; stored as difference from it (131-137). Gains spill to related factions (315-386). Hostile rank sets "at war" (417-420). Tables Faction, FactionTemplate. In code: dungeon tabards by level 80 (TC:Player.cpp:6406-6414).

### 20e. Achievements, statistics and titles

- A criterion has a type, asset, amount, and optional start, fail and time limit (WC:Achievement_CriteriaRec.h). Game code reports events; progress is added, set, or kept at its highest (TC:Achievements/AchievementMgr.cpp:779-854, 1371-1436). Statistics are achievements that only count (1523). Realm first has a one minute grace (2297-2323). Titles are a bit mask, granted again on load (636-640). Tables Achievement, Achievement_Criteria.
- **Flaws:** a title exception by achievement id (1549-1556). The reward mail is committed at once, but "completed" waits for the next save (1582+): a crash can **send the reward twice**.

## 21. Transaction safety: where things are lost

| Flow | TC behaviour | Risk |
|---|---|---|
| Trade | One transaction for both (TradeHandler.cpp:534-538), memory first | Stale accept; item lost if it fits neither side |
| Send mail, take item | One transaction (MailHandler.cpp:243-301, 501) | OK is sent before commit (234) |
| Expired mail | Separate statements | Items parted from letter |
| Auction create | Deposit later; stack deletes separate | Free deposit; lost stacks |
| Bid, buyout, cancel | One transaction (AuctionHouseHandler.cpp:511-590, 594-664) | Live data in memory |
| Guild bank move | One transaction | Failed store ignored |
| Guild tab | Gold not saved | Crash: tab and gold |
| Loot | Not saved until autosave (Player.cpp:24535-24614) | Up to 15 minutes lost |
| Loot from a lockbox | Loot row deleted at once, item saved later (24613) | Item lost. AC fixes it (AC:Handlers/LootHandler.cpp:105-130) |
| Purchase, trainer, crafting, quest reward | Memory only until autosave | Partial saves |
| Achievement reward | Mail before flag | Reward twice |

Trade can also duplicate if two saves of one item cross; not tested, because the checkouts have no database library.
**The lesson for matches and ratings,** which we do have: commit the result and every rating it changes together, under one key, so that a repeated request changes nothing.

## 25. Not checked

- The emulators' database layer (not in the checkouts): order of async saves, retry and failure behaviour.
- Nothing was run. Crash and duplication cases come from reading the order of statements. Blizzard's real values are unknown; where emulators agree, they may share an origin.
- AN: only trade, mail and auction paths. VM: only trade and save calls. AC and CM: only the points cited.
- Quest rewards, loot rules, guild ranks and pets, beyond where they touch items.
- The client's auction, guild bank, trainer and achievement screens, beyond the functions cited.
- Wrapped gifts, charters, barber shop, item text and recruit-a-friend.

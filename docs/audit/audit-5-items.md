# Audit 5: items, economy and character progression

WoW 3.3.5a, read for our own engine. Behaviour is described, not copied.

**References.** `TC:` trinity, `AC:` azeroth (both relative to `src/server/game`), `CM:` cmangos, `VM:` vmangos (1.12), `AN:` antrix (relative to `src/game`), `DM:` dmangos `docs`, `WC:` client `Source`.
Short names: TC `Player.cpp` = `Entities/Player/Player.cpp`, `Item.cpp` = `Entities/Item/Item.cpp`, `SpellEffects.cpp` = `Spells/SpellEffects.cpp`, `Guild.cpp` = `Guilds/Guild.cpp`, `World.cpp` = `World/World.cpp`, `*Handler.cpp` = `Handlers/`, `AuctionHouseMgr.cpp` = `AuctionHouse/`, `Mail.cpp` = `Mails/`. WC `Player_C`, `Item_C`, `Bag_C`, `Trade_C` = `Object/ObjectClient/`; `*Rec.h` = `DB/Rec/`. `GP` = our GAMEPLAY.md, `SV` = our SERVER.md, both with line numbers.
A default named "config" is the emulator's own default. It is evidence, not proof, of Blizzard's number.

## 0. Main findings

1. **All emulators change memory first and save later.** A command mutates the live player, tells the client, then queues a database write. Nothing checks that the write worked, except character creation (TC:CharacterHandler.cpp:587-600). Our rule "committed before the player is told" (SV:150) is stricter than any of them and needs a design they do not have: a **pending** state.
2. **The plan "one transaction" is right, but not enough.** Trade, mail, bids and guild bank moves already use one transaction in TC. The losses and duplications come from everything around it: loot, purchases, quest rewards, crafting, refunds, deposits, reward mail (section 21).
3. **"Partition by character id" (SV:85) contradicts "one database transaction" (SV:154).** Two characters, or a character and a mailbox, can be in different partitions.
4. **"Each item has one row and one owner" (SV:154) does not protect stacks or gold.** Neither is a unique row. Half of this area is fungible.
5. **GAMEPLAY.md has almost none of this area.** Items are one table line (GP:184). There is nothing on instances, inventory, binding, XP, skills, professions, reputation, vendors, trade, mail, auctions or achievements.

## 1. Character creation

1. **How.** Order of checks: faction, race and class allowed; expansion; name valid and not reserved; name free; account limit; realm limit; hero-class limits; then create (TC:CharacterHandler.cpp:273-615). Config default 50 characters per account (TC:World.cpp:853-861). The character gets: start level and money, with separate values for Death Knights (TC:Player.cpp:462-468; money 0 or 2000, level 55, TC:World.cpp:913-940); skills and spells (490-491); action buttons (494); an outfit by race, class and sex (498); then a second pass that equips what had no place in the first (540-570).
2. **Client/server.** The client shows legal combinations and the look. The server checks again (431) and owns the name.
3. **Data.** `playercreateinfo*` world tables (TC:Globals/ObjectMgr.cpp:3899, 3985), CharStartOutfit. Hardcoded: the hero class by its id, and the number of food and drink items (TC:Player.cpp:515-525).
4. **Flaws.** Class checks by id. The name query runs early and the name is checked a second time against a cache just before saving (TC:CharacterHandler.cpp:549-552), which only works with one world process. A unique index must decide.
5. **Port.** `game`: `StartingItemDef`, `StartingSpellDef`, `StartLocationDef`, `ClassDef.startLevel`, `startMoney`. `characters`: one creation transaction. **Partly covered** (GP:180, 240-246): no start position, money, skills, action buttons or equip slot.
6. **Depends on** items, skills, spells. 7. **Size** M. 8. **Priority** core. The slice can start from a fixed character.

## 2. Saving, loading and what is persisted

1. **How.** A save writes about 75 character columns at once, then inventory, quests, talents, spells, cooldowns, actions, auras, skills, achievements, reputation, equipment sets, glyphs and pet (TC:Player.cpp:18996-19320). Autosave defaults to 15 minutes (TC:World.cpp:719). Items have a dirty state and only changed items are written (TC:Player.cpp:19438+). Trade and similar use a short save: inventory and the absolute gold value (19323-19335).
   Loading puts every item through the normal "can it go here" rules. A misfit is mailed back; an item whose bag is missing loses its inventory row and is only logged (17827-17960). Conjured items vanish after 15 minutes offline (17987). Items of finished holidays are deleted (18056-18068).
2. **Client/server.** Server only. The client also keeps local settings.
3. **Data.** The list above is a good checklist of state. Missing from our plan: played time, rest, talent reset price and date, explored areas, taxi nodes, titles, bank slots, action buttons, drunk state, item durations, charges and durability.
4. **Flaws.** One wide row rewritten each time. Enchantments and charges are strings of numbers in one column (TC:Item.cpp:349-363, 455-475), so they cannot be queried or checked. An unknown item id **deletes the player's item** at load (TC:Player.cpp:18086-18091): a bad content release destroys property.
5. **Port.** `characters` + `store`: small tables with one job each, typed deltas with epoch. Unknown item ids are quarantined, never deleted. **Contradiction:** SV:150-152 has three durability classes and no row for item charges, durability, rest, reputation, skills, titles or explored areas.
6. **Depends on** everything. 7. **Size** L. 8. **Priority** core (SV build step 2, SV:240).

## 3. Levels, experience and rested bonus

1. **How.** No XP when dead, XP-locked or at maximum level. Left-over XP carries over through several levels (TC:Player.cpp:2385-2432). A new level sets stats, skill maximums, talent points, glyph slots, full health and power, and may send a mail (2437-2527).
   Kill base = 5 × own level + 45, 235 or 580 by content tier; +5% for each level the target is above, up to 4; lower targets fall to zero at a "grey" level (TC:Miscellaneous/Formulas.h:49-147). Group bonus 1, 1, 1.166, 1.3, 1.4 for 1 to 5 players, after a split by level (218-234). Elites: ×2, or ×2.75 in dungeons in TC (184-191). DM has ×2 and ×2.5 in dungeons from old player notes, and reports that CMaNGOS uses 2.5 everywhere outside raids (DM:FORMULAS.md:196-235). **They disagree.** The raid rate is marked as a guess in TC (211-215).
   Rest: 5% of a level per 8 hours in an inn, about a quarter of that elsewhere offline; cap 1.5 levels; kills only (TC:Player.cpp:1086-1103, 9134-9144, 17425-17439, 20978-21006).
2. **Client/server.** Server computes. Client shows the bar.
3. **Data.** XP per level and stats per level are tables. Formula constants, grey table, group and elite factors are C++.
4. **Flaws.** Rest is stored as half its displayed value. Online rest is added at random on 3% of updates. Level reward mail is called poor design by its own author (2509).
5. **Port.** `game`: `LevelDef { xpToNext, killBase, greyBelow }`, `GroupXpDef`, `RankDef.xpFactor`, `XpRules`. Rest as exact integer XP computed from timestamps. Level rewards react to a `LevelUp` event. **Missing** from GP. **Contradiction:** WoW's primary stats depend on race, class and level, and only base health and mana on class and level (TC:Player.cpp:2446-2450). `class_levels` (GP:178, 211-215) has no race.
6. **Depends on** stats, groups. 7. **Size** S. 8. **Priority** core; a flat XP table is enough for the slice.

## 4. Item templates and item instances

1. **How.** The template is shared data. An instance has id, template, owner, creator, gift sender, count, duration, up to 5 charge counters, flags, 12 enchantment places, random property and its seed, durability, played time and text (TC:Player.cpp:17829-17836; TC:Entities/Item/ItemDefines.h:149-163). The 12 places: permanent, temporary, three sockets, socket bonus, extra socket, five random properties.
2. **Client/server.** Client caches templates it asks for and gets instance fields as updates. Server creates all instances.
3. **Data.** ItemTemplate, SpellItemEnchantment, ItemRandomProperties, ItemRandomSuffix.
4. **Flaws.** One wide type for potions, swords, bags and letters. Load "repairs" items from the current template (TC:Item.cpp:415-508): editing a template silently changes existing items. Sometimes wanted, but must be a choice.
5. **Port.** `game`: `ItemDef` (class, quality, level, slot kind, stack size, binding, prices, requirements) with separate `ItemStatDef`, `ItemEffectDef { when: use, equip, hit, loot; spell; charges; cooldown }`, `WeaponDef`, `ArmourDef`, `ContainerDef`. `ItemInstance`: id, def, count, place, binding, creator; rare parts in their own tables: `ItemCharge`, `ItemEnchant`, `ItemRoll`, `ItemDurability`, `ItemTimer`. **Missing:** GP uses `ItemDef` and `ItemId` (GP:245) and never defines them.
6. **Depends on** spells, stats. 7. **Size** L. 8. **Priority** core, first after the slice. The slice needs `WeaponDef` only.

## 5. Slots, bags, bank, keyring and currency tokens

1. **How.** One numbered array: 19 equipment, 4 bags, 16 backpack, 28 bank, 7 bank bags, 12 buyback, 32 keys, 32 currency tokens (enum in TC:Entities/Player/Player.h). Moving an item: source exists and is not locked; slot type; bag family (quiver, herb bag); maximum count; limit category; merge into stacks first; then free slots (TC:Player.cpp:9943-10101, 10656+). A split makes a new item id (12515-12586). Bank slots have a rising price from data (TC:BankHandler.cpp:136-178).
2. **Client/server.** Client runs the same slot and family checks for feedback (WC:Player_C.cpp:10029-10104; WC:Bag_C.cpp:870-909). Server decides.
3. **Data.** Bag size and family, BankBagSlotPrices, CurrencyTypes. Slot ranges are constants in both programs.
4. **Flaws.** Slot numbers have hidden meaning everywhere. Merging compares only template and free space (TC:Item.cpp:836-850); creator, binding and charges are not compared. Currency is a hidden item in a hidden slot plus a bit mask (TC:Player.cpp:10053, 11724), while honor and arena points are separate fields: two systems for one idea. Bank slot purchase is not saved at once (TC:BankHandler.cpp:172-173).
5. **Port.** `game`: `ContainerKindDef { slots, accepts }`, place = `(container, slot)`, never a global number. Inventory is **plan, then apply**: a pure function returns a list of moves or a typed refusal, and the same code runs in client and server. Stacks merge only if every instance field is equal. `CurrencyDef` + `CurrencyBalance` for all non-item money. **Missing** from GP.
6. **Depends on** 4. 7. **Size** L. 8. **Priority** core. Bank later in core. Keyring, ammunition and quivers: skip; they were limits of old inventory design.

## 6. Unique items, limit categories and binding

1. **How.** Maximum owned, maximum equipped, and shared categories that limit either (TC:Player.cpp:9943-9974). Gems count for unique-equipped (24766-24796). Binding: on pickup, equip, use or quest; also by some enchants. Bound items cannot be traded, mailed or auctioned. Account-bound items can go to the same account (TC:Item.cpp:727-749, 1093-1111). Pickup binding happens when stored (TC:Player.cpp:11707-11710).
2. **Client/server.** The client asks before bind on equip and bind on use (WC:Player_C.cpp:10045-10066; WC:Item_C.cpp:1710-1716). The server binds.
3. **Data.** Template fields, ItemLimitCategory.
4. **Flaws.** Same question, "may this item go there", answered in different code for trade, mail, auction and bank.
5. **Port.** `LimitCategoryDef`, `Binding` (none, character, account) on the instance, and one function `canTransfer(item, from, to, reason)` used by all routes. **Missing.**
6. **Depends on** 4, 5. 7. **Size** S. 8. **Priority** core.

## 7. Refund and bind-on-pickup trade windows

1. **How.** Refund: 2 hours of **played** time, for single items bought with an extended cost and flagged for it (TC:Item.cpp:1257-1259; TC:Player.cpp:21392-21399, 25970-26065). Loot trade: 2 hours of played time, for unstackable bound loot with more than one allowed looter, only to those looters (TC:Player.cpp:11637-11653; WC:Item_C.cpp:965-980). Enchanting or moving an item out of the inventory ends the refund or the window.
2. **Client/server.** Client shows the time left. Server enforces.
3. **Data.** Two-hour limits are constants in both programs. Looter list and paid price are side rows.
4. **Flaws.** Side rows are written **immediately**, before the item is saved (TC:Item.cpp:1175-1190; TC:Player.cpp:11650-11653). A refund looks up the current price list entry, not what was paid (25992): editing a price changes the refund.
5. **Port.** `ItemPurchase { item, lines actually paid }`, `ItemTradeWindow { item, until, allowed characters }`, written in the same transaction as the item. **Missing.**
6. **Depends on** 6, 13, loot. 7. **Size** S. 8. **Priority** later. Loot trade matters with the first raid content; refund is comfort.

## 8. Equipping, item stats and scaling

1. **How.** Equip checks in order: loot lock, ownership, count limit, stunned or charmed, no armour swap in combat or running arena, weapon swap timer, casting, scaling level, slot, requirements, unique-equipped, quiver, dual wield, two-hand (TC:Player.cpp:10980-11130). Then stats, spells, set count and enchants apply. A broken item gives nothing.
   Heirlooms: a distribution lists up to 10 stats with weights, and a table gives a budget per character level; stat = weight × budget / 10000 (7116-7136). Re-applied on level up (2475, 2497).
2. **Client/server.** Client mirrors requirements (WC:Player_C.cpp:6884-6935) and shows red text. Server decides.
3. **Data.** Item stats, ScalingStatDistribution, ScalingStatValues. Hardcoded: which class changes armour type at level 40 (TC:Player.cpp:11396-11412).
4. **Flaws.** Stats are added and removed by hand in a long switch (7056-7266): the drift our C4 prevents. The safe way around is to remove and re-add everything.
5. **Port.** Equipped items give `Modifier` values to the stat recompute of GP section 3; no remove code at all. Scaling is one way to make those modifiers: `ScalingDef` + `StatBudgetDef`. Covered in principle (GP:135, 294). **Missing:** equip order, combat lock, swap cooldown.
6. **Depends on** stats. 7. **Size** M. 8. **Priority** equip stats core; scaling later.

## 9. Random properties and suffixes

1. **How.** Rolled when the item is created: positive ids have fixed enchants, negative ids scale by a point budget from item level, quality and slot (TC:Entities/Item/ItemEnchantmentMgr.cpp:81-177; WC:Item_C.cpp:872-905, 1165-1177).
2. **Client/server.** Server rolls. Client computes the suffix values for the tooltip.
3. **Data.** ItemRandomProperties, ItemRandomSuffix, RandPropPoints, and a server-only chance table.
4. **Flaws.** Property or suffix is told by the sign of a number. The budget is recomputed from the template at each load (TC:Item.cpp:479-481). Chances that do not add to 100% use a second fallback roll.
5. **Port.** `AffixDef`, `AffixPoolDef` (`cook` checks weights), `ItemRoll { affix, budget }` saved on the instance. The roll uses `game`'s seeded generator. **Missing.**
6. **Depends on** 4, 8. 7. **Size** S. 8. **Priority** later, but reserve `ItemRoll` now; cheap variety for a small team.

## 10. Sockets, gems, enchantments and item sets

1. **How.** An enchantment has up to three effects: stat, damage, equip spell, hit spell and so on. A gem points to an enchantment. Any colour fits a coloured socket; the socket bonus needs all colours matched. Meta gems fit only meta sockets and have conditions on gem counts (TC:ItemHandler.cpp:879-1049; TC:Item.cpp:940-974; TC:Player.cpp:21742-21861). Permanent enchants overwrite; on a blank scroll they make a tradable scroll (TC:SpellEffects.cpp:2529-2589). Sets: count worn items, then apply spells at thresholds, sometimes with a required skill (TC:Item.cpp:43-119).
2. **Client/server.** Client previews sockets and counts. Server checks all gems, ownership and limits again, including the same gem given twice (TC:ItemHandler.cpp:893-895).
3. **Data.** SpellItemEnchantment, GemProperties, SpellItemEnchantmentCondition, ItemSet.
4. **Flaws.** The gem in a socket is found backwards through its enchantment's source item. Conditions store operators as bare numbers. Sets use a counter that each path must keep right.
5. **Port.** `EnchantDef` + `EnchantEffectDef` rows (no triple columns), `GemDef`, `SocketKindDef { accepts, matches }`, `ItemSetBonusDef { set, pieces, spell }`. Recompute set and meta state from worn items. Store gem item ids, not enchantment ids. **One line only** in GP:184.
6. **Depends on** 4, 8, spells. 7. **Size** M. 8. **Priority** enchants and sets core; sockets and meta gems later.

## 11. Durability and repair

1. **How.** Death in PvE: 10% of worn items (config, TC:World.cpp:624). Spirit healer: 25%, including bags (TC:NPCHandler.cpp:216). Each hit has a small chance to cost a point (config 0.5%, TC:World.cpp:637-655). At 0 the item stops working. Repair = lost points × cost by item level and type × quality factor, at least 1 copper (TC:Item.cpp:752-796; WC:Item_C.cpp:1240-1296).
2. **Client/server.** Client computes the shown price with the same tables. Server charges.
3. **Data.** DurabilityCosts, DurabilityQuality. Loss rates are config.
4. **Flaws.** TC's guild-paid repair fixes the items and then **ignores whether the guild paid** (TC:Player.cpp:4735-4740). AC puts debit and repaired items in one transaction (AC:Entities/Player/Player.cpp:4873-4898). CM checks rights and money before each item (CM:Entities/Player.cpp:5483-5514).
5. **Port.** `RepairCostDef`, `DurabilityRules`. Repair is a normal paid transaction. **Missing.**
6. **Depends on** 4, money. 7. **Size** S. 8. **Priority** later, as a decision: it is a gold sink and a death penalty, not depth.

## 12. Using items: charges and cooldowns

1. **How.** Use means "cast this spell, paid by this item". The client has a long order of checks before it casts: open, start quest, requirements, text, loot, equipped, broken, charges, bind question (WC:Item_C.cpp:1503-1717). On cast the server takes one charge; negative charges mean the item is used up at zero (TC:Spells/Spell.cpp:4728-4793). Reagents are taken after that (5035-5081). Cooldowns may be shared by category. Equipping an item with a use effect starts a 30 second cooldown (TC:Player.cpp:22605-22642).
2. **Client/server.** Client predicts the cast. Server pays the cost.
3. **Data.** Spell, charges, cooldown and category for each item effect.
4. **Flaws.** The sign of the charge count means "delete when empty". On cast, stackable items with charges do not store the new count (Spell.cpp:4770-4773). Charge use is not saved until autosave.
5. **Port.** `ItemEffectDef.consume` (nothing, charge, item). The cost is part of the cast: checked at start and end, taken once at the cast point. Consistent with C6 (GP:296). **Missing:** GP's `SpellDef` has no reagents, tools or required item, although its own table lists reagents (GP:21).
6. **Depends on** spells, 4. 7. **Size** M. 8. **Priority** core; one potion is a good test in the slice.

## 13. Equipment manager

1. **How.** Up to 10 saved sets of item ids with ignored slots (TC:Entities/Player/EquipmentSet.h:55; TC:CharacterHandler.cpp:1475-1502). In combat only weapons change.
2. **Client/server.** The client finds each item and sends its position. The server swaps slot by slot.
3. **Data.** None. Saved per character.
4. **Flaws.** Swaps run one at a time and the reply is always success (1515-1574), so a set can be half equipped with full bags.
5. **Port.** Send the set id only. Server plans all moves with section 5's function, then applies all or none. **Missing.**
6. **Depends on** 5, 8. 7. **Size** S. 8. **Priority** later; very cheap once plans exist.

## 14. Vendors, extended cost and buyback

1. **How.** Buying checks: alive, allowed class, faction, distance, conditions, stock, reputation, all costs, money cap, reputation discount, space (TC:Player.cpp:21406-21575). Discount is 5% per rank above neutral, up to 20% (23159-23169). DM notes 10% from honored in older rules (DM:GAMEPLAY.md:615). An extended cost has honor, arena points, up to 5 items and an arena rating (WC:ItemExtendedCostRec.h). Selling gives the template price, less for used charges and damage (TC:Item.cpp:1148-1167). Buyback holds 12 sales; the oldest falls out (TC:Player.cpp:12978-13027).
2. **Client/server.** Client shows price and refuses early. Server checks everything.
3. **Data.** Vendor lists are server tables. Limited stock lives in creature memory.
4. **Flaws.** A purchase takes money, then costs, then creates the item, and **does not save** (21339-21402; AC is the same, AC:Entities/Player/Player.cpp:10959-11021). A crash undoes it, which is fair only because all parts are lost together; any later partial save breaks that. Sold items are deleted at the next save, so buyback is lost on logout (19443-19465).
5. **Port.** `VendorItemDef { vendor, item, cost, stock, restock, condition }`, `CostDef` + `CostLineDef { money, currency or item; amount }`. The same `CostDef` serves trainers, bank slots, guild tabs and repairs. Buyback is a container kind with an expiry. **Missing;** SV:150 does list purchases.
6. **Depends on** 4, 5, 18. 7. **Size** M. 8. **Priority** core; extended cost core since it is the same code.

## 15. Trade

1. **How.** Both alive, not flying or stunned, same faction, within 11.11 yards (TC:TradeHandler.cpp:589-700; TC:Entities/Object/ObjectDefines.h:27). Six traded places, and a seventh that is shown but not given, for enchanting or lockpicking. Any change clears both accepts. When both accept: check distance, gold, caps, each item and free space for both; remove all; store all; move gold; cast the spell; save both in one transaction (TC:TradeHandler.cpp:251-547).
2. **Client/server.** Each offer update has a version. The client sends back the version it last saw when it accepts (WC:Trade_C.cpp:140-146, 350-368).
3. **Data.** None. Sizes and distance are constants.
4. **Flaws.** **TC ignores the version** (TC:TradeHandler.cpp:251), so you can accept an offer that changed on the way. AC and CM check it (AC:TradeHandler.cpp:244-264; CM:Trade/TradeHandler.cpp:271); VM uses a time delay (VM:Handlers/TradeHandler.cpp:251-256). If an item does not fit after removal, TC tries to give it back; if that fails too it is only logged and lost, and the trade still goes on (TC:TradeHandler.cpp:181-200). AN never saves at all in its accept path and gives one side's items the wrong owner (AN:TradeHandler.cpp:208-305, line 271).
5. **Port.** `game`: `Trade { offers, versions, accepted }`. `accept(myVersion, theirVersion)`. The area builds one `ItemTransaction`, locks both sides, and waits for the result as a later input. **Plan holds** within one database and one area (an area has one thread). Two gaps: the version, and the pending lock.
6. **Depends on** 5, 6, 21. 7. **Size** M. 8. **Priority** core. First real test of the transaction design.

## 16. Mail

1. **How.** Up to 12 items, gold, or cash on delivery (TC:Mails/Mail.h:34). 30 copper per item, or 30 without (TC:MailHandler.cpp:125). Receiver limit 100 (147-152). No bound, conjured or timed items, no full bags. Items and gold to another account arrive after 1 hour (270-283; config TC:World.cpp:1063). Mail expires after 30 days, cash on delivery after 3, GM mail after 90 (TC:Mail.cpp:200-216), then returns or is deleted.
2. **Client/server.** Client shows price and list. Server does the rest; mail works for offline characters.
3. **Data.** Reward mail templates. Prices and limits are constants in both programs.
4. **Flaws.** Online receivers have a second copy in memory (TC:Mail.cpp:249-283). Expired mail is returned with several separate statements (TC:Globals/ObjectMgr.cpp:6371-6410), so a crash can part items from their letter. Cash on delivery to a deleted sender disappears (TC:MailHandler.cpp:482-490). AN changes an offline player's gold by read, add, write (AN:MailSystem.cpp:536-542): the classic lost update.
5. **Port.** Mail rows live in the database only; the area never holds them. Item owner becomes `mail(id)`. "Take" is a transaction from mail to character, conditional on the mail still owning it. **Contradiction:** SV:76 makes mail a service and SV:85 makes `characters` the only writer. Let the mail service own text, lists and expiry, and submit all item and gold moves to `characters`. **Missing** from GP.
6. **Depends on** 6, 21. 7. **Size** M. 8. **Priority** core: it is also the safe route for "bags full", rewards and auction payouts.

## 17. Auction house

1. **How.** 12, 24 or 48 hours (TC:AuctionHouseHandler.cpp:193-203). Deposit = vendor price × rate × 3 for each 12 hours, at least 1 silver (TC:AuctionHouseMgr.cpp:41, 88-118). Minimum raise 5% (880-883). The full bid is taken; the earlier bidder is repaid by mail. Seller gets bid + deposit − cut (219, 873-876), one hour later; the buyer's item comes at once (177-181, 232). In 1.12: 2, 8, 24 hours, 5% cut, 15% at neutral houses (DM:FORMULAS.md:909-930).
2. **Client/server.** Client computes the shown deposit (WC:Ui/AuctionHouse.cpp:2239). Server holds, searches and settles.
3. **Data.** AuctionHouse (faction, deposit, cut). Time steps and minimum are C++.
4. **Flaws.** In TC the item and auction are saved, but the **deposit is taken later** by a batch that does not save (TC:AuctionHouseMgr.cpp:477-515): a crash makes it free. AC takes it at once, in the same save (AC:Handlers/AuctionHouseHandler.cpp:303, 354-359). Merging stacks for sale **deletes the old stacks in separate transactions** before the new stack is saved (TC:AuctionHouseHandler.cpp:404-436; AC 405-433): a crash between them destroys items. All auctions live in world memory (TC:AuctionHouseMgr.cpp:306-412). Items of deleted owners are destroyed (183-186, 257-260).
5. **Port.** Market service with its own index for search; bids, buyouts and expiry are `ItemTransaction`s with the condition "auction is open and highest bid is N". Payout goes to mail in the same transaction. `AuctionHouseDef`, `AuctionDurationDef`. **Plan holds only with one database**; same contradiction as mail. **Missing** from GP.
6. **Depends on** 16, 21, search. 7. **Size** L. 8. **Priority** later: needs a population and mail first.

## 18. Money and currencies

1. **How.** Copper in 32 bits, cap 2,147,483,647 (TC:Player.cpp:125), about 214,748 gold. Guild banks use a far higher cap (TC:Guilds/Guild.h:62). Group loot gold is divided as whole numbers.
2. **Client/server.** Server owns. Client shows.
3. **Data.** CurrencyTypes for tokens.
4. **Flaws.** Taking more than the balance **silently sets it to 0** and succeeds; going over the cap returns failure and callers often ignore it (TC:Player.cpp:22340-22363). In the trade path the results are ignored (TC:TradeHandler.cpp:516-519). Looted gold is lost if the player is at the cap, and the division remainder is lost (TC:LootHandler.cpp:181-205).
5. **Port.** `core` or `game` type `Money` (long, never negative). No "set gold" anywhere: only transfers with two ends, including named sources and sinks (`loot`, `vendor`, `repair`). Refuse, never clamp. **Missing;** SV:207 asks for a log, which this gives for free.
6. **Depends on** nothing. 7. **Size** S. 8. **Priority** core, before items.

## 19. Guild bank

1. **How.** 6 tabs of 98 places (TC:Guilds/Guild.h:50-51). Tab prices 100, 250, 500, 1000, 2500, 5000 gold, fixed in C++ (TC:Guild.cpp:98-105). Each rank has view, deposit and daily withdraw limits per tab, and a daily gold limit (2650-2699). Every move is logged.
2. **Client/server.** Client shows tabs and limits. Server checks rank, limit and distance to the bank object.
3. **Data.** Nothing but constants.
4. **Flaws.** Moves are one transaction (1697-1769, 2747-2841), but buying a tab takes the gold from the live player **without saving it** (1467-1469). CM also shows no gold save at that point (CM:Guilds/GuildHandler.cpp:1127). A failed store after the remove is ignored (TC:Guild.cpp:2834-2838, 972-975). Bank items have a separate table, so one item can appear in two.
5. **Port.** Owner `guildTab(id)` in the same item table. Guild service owns ranks and limits; `characters` moves the item and checks the used-today counter in the same transaction. `GuildTabDef { cost }`. **Plan holds only if** limits and items are in one transaction. **Missing** from GP.
6. **Depends on** guilds, 21. 7. **Size** M. 8. **Priority** later.

## 20. Progression systems

### 20a. Skills and professions
1. **How.** A skill has a value and maximum; ranks raise the maximum by 75. Two primary professions (config, TC:World.cpp:1028). Recipes are spells with yellow and grey points; green is halfway (TC:Player.cpp:5463-5490). Chance to gain: **the sources disagree.** TC uses steps 100, 75, 25, 0% (5452-5460; TC:World.cpp:1099-1102). AC and CM use a straight fall from yellow to grey (AC:Entities/Player/PlayerUpdates.cpp:788-800; CM:Entities/Player.cpp:6015-6023; DM:FORMULAS.md:329-345). Gathering goes yellow, green, grey at +25, +50, +100, and mining and skinning gains slow every 75 points (TC:Player.cpp:5496-5522). Fishing counts casts (5537-5557). Specialists can make extra items; some crafts discover recipes (TC:Skills/SkillExtraItems.cpp:223-241; TC:Skills/SkillDiscovery.cpp:158-259).
2. **Client/server.** Client colours recipes, counts reagents and repeats casts. Server rolls.
3. **Data.** SkillLine, SkillLineAbility, SkillTiers, spell reagents. Hardcoded: gathering steps by skill id, the skinning formula (TC:SpellEffects.cpp:4235), bonus spell thresholds (TC:Player.cpp:5565).
4. **Flaws.** Skill ids in switches. Skill gain, created item and used reagents share no immediate save.
5. **Port.** `SkillDef`, `SkillTierDef`, `RecipeDef { spell, skill, required, yellow, grey }`, `GatherDef { required, yellow, green, grey }`, `SkillCurveDef`, `CraftBonusDef`, `DiscoveryDef`. Crafting is a spell with reagents. **Missing** from GP except proficiencies (GP:250).
6. **Depends on** 12, loot, trainers. 7. **Size** L. 8. **Priority** core for the skill table, one gathering and one crafting skill; the rest later. Weapon skill: skip.

### 20b. Talents, dual specialisation and glyphs
1. **How.** One point per level from 10 (TC:Player.cpp:24620-24633). A talent needs 5 points spent per tier in its tree, and possibly another talent (24928-25022). Reset costs 1, 5, 10, then +5 gold up to 50, and falls 5 per month to 10 (3688-3720). Second specialisation from level 40 (config, TC:World.cpp:899). Six glyph slots at 15, 15, 30, 50, 70, 80.
2. **Client/server.** Client lets you plan points and sends them. Server checks each one.
3. **Data.** TalentTab, Talent (up to 3 prerequisites, 9 ranks, WC:TalentRec.h), GlyphProperties, GlyphSlot. Hardcoded: glyph unlock levels, in two places (TC:Player.cpp:24246-24255; TC:SpellEffects.cpp:3773-3782); a Death Knight map (TC:Player.cpp:24624).
4. **Flaws.** Only one of three prerequisites is checked (24969). The index test for changing specialisation is off by one (25671). Changing removes and re-learns all spells. The reset saves talents, while the caller takes the gold separately (3735-3801).
5. **Port.** `TalentTreeDef`, `TalentDef`, `TalentRankDef`, `TalentRequirementDef`, `GlyphDef`, `GlyphSlotDef { unlockLevel, kind }`. Build the set of known spells from class, level, talents and glyphs each time (C4's idea applied to spells); then any number of loadouts is free. **Partly covered** (GP:181): no trees, tiers, points, reset or glyphs.
6. **Depends on** passive spells. 7. **Size** M. 8. **Priority** five talents in the slice; trees core; loadouts and glyphs later.

### 20c. Trainers
1. **How.** Each entry is known, available or not available: needs skill, level, up to 3 spells, earlier rank (TC:Entities/Creature/Trainer.cpp:25-231). Price has the reputation discount.
2. **Client/server.** Server sends states; client filters.
3. **Data.** Trainer lists are server tables.
4. **Flaws.** Gold is taken, then the spell is learned, with no save (106-115).
5. **Port.** `TrainerDef`, `TrainerSpellDef { spell, cost, requirements }`. **Contradiction:** SV:150-151 puts currency in "committed first" and learned abilities in "within a second": you can pay and not learn. `class_spells` (GP:182, 235-237) has no price.
6. **Depends on** 14, 18. 7. **Size** S. 8. **Priority** core, or skip if abilities come with levels: decide.

### 20d. Reputation
1. **How.** −42000 to 42999, ranks at −6000, −3000, 0, 3000, 9000, 21000, 42000 (TC:Reputation/ReputationMgr.cpp:37-59). Start value by race and class; stored as difference from it (131-137). Gains spill to related factions (315-386). Hostile rank sets "at war" (417-420).
2. **Client/server.** Client shows bars and reaction colours. Server decides hostility.
3. **Data.** Faction, FactionTemplate, server spillover and reward tables. Hardcoded: dungeon tabards by level 80 (TC:Player.cpp:6406-6414).
4. **Flaws.** Rank limits are fixed in C++.
5. **Port.** `FactionDef`, `ReputationRankDef { from, discount }`, `ReputationSpillDef`, `StartReputationDef`. **Missing** from GP.
6. **Depends on** factions. 7. **Size** S. 8. **Priority** core for ranks and gains; spillover and tabards later.

### 20e. Achievements, statistics and titles
1. **How.** A criterion has a type, asset, amount, and optional start, fail and time limit (WC:Achievement_CriteriaRec.h). Game code reports events; progress is added, set, or kept at its highest (TC:Achievements/AchievementMgr.cpp:779-854, 1371-1436). Statistics are achievements that only count (1523). Realm first has a one minute grace (2297-2323). Titles are a bit mask, granted again on load (636-640).
2. **Client/server.** Server counts. Client shows and links.
3. **Data.** Achievement, Achievement_Criteria, server conditions and rewards. Hardcoded: a title exception by achievement id (1549-1556).
4. **Flaws.** The reward mail is committed at once, but "completed" waits for the next save (1582+): a crash can **send the reward twice**. Calls are spread over the whole code. Offline characters make no progress.
5. **Port.** A listener on `GameEvent`s: `AchievementDef`, `CriterionDef { event, filter, amount, mode }`, `TitleDef`. It never changes rules. Completion and reward in one transaction, keyed by (character, achievement). **Missing.**
6. **Depends on** events, 16. 7. **Size** L, mostly content. 8. **Priority** later, but check now that `GameEvent`s carry enough.

## 21. Transaction safety: does our plan hold?

| Flow | TC behaviour | Risk | Does SERVER.md cover it? |
|---|---|---|---|
| Trade | One transaction for both (TradeHandler.cpp:534-538), memory first | Stale accept; item lost if it fits neither side | Yes, in one database |
| Send mail, take item | One transaction (MailHandler.cpp:243-301, 501) | OK is sent before commit (234) | Only if mail is an item owner |
| Expired mail | Separate statements | Items parted from letter | Must be one transaction |
| Auction create | Deposit later; stack deletes separate | Free deposit; lost stacks | Yes, if really one |
| Bid, buyout, cancel | One transaction (AuctionHouseHandler.cpp:511-590, 594-664) | Live data in memory | Needs "bid still N" condition |
| Guild bank move | One transaction | Failed store ignored | Rank limits must be inside |
| Guild tab | Gold not saved | Crash: tab and gold | Not mentioned |
| Loot | Not saved until autosave (Player.cpp:24535-24614) | Up to 15 minutes lost | "Items" yes; cost not considered |
| Loot from a lockbox | Loot row deleted at once, item saved later (24613) | Item lost | Not mentioned. AC fixes it (AC:Handlers/LootHandler.cpp:105-130) |
| Purchase, trainer, crafting, quest reward | Memory only until autosave | Partial saves | **Split across two classes** |
| Achievement reward | Mail before flag | Reward twice | Not mentioned |

Trade can also duplicate through async order if two saves of one item cross. I could not test this: the checkouts have no database library.

**Proposed core (`game` rules, `characters` commit):**

- `ItemTransaction { id, reason, lines[] }`. A line is a move, split, merge, mint, destroy or field change of an item, a transfer of money or currency, or a fact such as "quest 12 finished" or "spell 40 learned".
- Every line has a **precondition**: item is owned by X with count N and version V; balance ≥ M. If one fails, all fail.
- **Owner** is `(kind, id)`: character, mail, auction, guild tab. An item is never without an owner. One table for all.
- **Conservation.** For each item type and currency, sum of lines is zero unless the reason is a named source or sink. `characters` checks it. This is what protects stacks and gold.
- **Keys for mints.** Loot key = (area run, source, loot slot, winner); quest key = (character, quest, period); achievement key likewise. A repeated request finds the key and does nothing.
- **Pending.** The area applies a reservation: items are locked and shown greyed. The answer arrives as a later input (V1 holds). Only then do other systems see the item. Retries use the same id.
- **Batching.** Loot and crafting can send several transactions per commit. Measure before making loot weaker.

## 22. Problems in the design documents

1. SV:85 vs SV:154: partitions break single transactions. Use one database per realm until measured.
2. SV:76 vs SV:85: mail, market and guild services have no stated way to move items. Say: they request, `characters` writes.
3. SV:154: one row per item does not cover stacks, gold or mints. Add conservation, preconditions and mint keys.
4. SV:150 vs SV:151: quest XP, learned spells and skill gains are in a weaker class than the gold and items of the same action. The class must belong to the **transaction**, not the data type.
5. SV:125 vs SV:150: nothing says what the game does between request and commit. Define pending items and the player's view.
6. SV:197: "trades and area changes pause" when `characters` is down. Loot, purchases, crafting, quest turn-ins and mail must pause too, or the promise in SV:150 is broken.
7. SV:144 covers checked-out characters only. Define who changes gold and items of an **offline** character, and how a change reaches one who is online. Suggestion: only mail gives things to others.
8. SV:150-152: no class for charges, durability, timers, reputation, skills, rest, achievements.
9. SV:207 logs currency and items; make the log the transaction table itself, not a second write.
10. GP:178: `class_levels` cannot give race-dependent stats. Add a race modifier table or decide that race does not matter.
11. GP:245: `ItemDef` is used and never defined. GP:184 hides about 15 tables in one line.
12. GP:21: reagents are in WoW's list but not in `SpellDef`. Crafting, potions and class reagents need them, plus required item, tool and station.
13. GP:252-253: conversions are one step, from primary stats only. WoW also has an aura that turns **armour** into attack power (TC:Entities/Unit/StatSystem.cpp:482; type at TC:Spells/Auras/SpellAuraDefines.h:365), a derived stat feeding another. Allow a fixed order of stats and let `cook` refuse cycles, or decide not to have such effects.
14. GP:181: talents have no tree, tier, point or reset rules.
15. GP:240-246: starting items have no equip slot, and there is no start place, money or skills.
16. GP:296 is right and should add: enchants, gems, sets and crafting are spells too; **inventory is not**.
17. Missing entirely from GP: inventory, binding, XP, rest, skills, professions, reputation, currencies, vendors, trainers, trade, mail, auctions, guild bank, durability, achievements, titles.
18. No test rule for this area. Add: random sequences of inventory operations never change item totals, and replaying a transaction id changes nothing.

## 23. Suggested order

Money and `ItemTransaction`; item definitions and instances; inventory plan and equip; binding; loot; vendors; mail; trade; XP, skills and trainers; reputation; talents. Later: auction house, guild bank, sockets, affixes, scaling, loadouts, glyphs, achievements, refund. Skip: keyring, ammunition, weapon skill, currency as items.

## 24. Open decisions for the user

1. One database per realm for items and gold (recommended), or partitions with two-step transfers?
2. Is all loot committed before it is shown, or only above a quality (the rest within a second)?
3. All currencies as balances, not items? (recommended)
4. Does race change stats?
5. Spells from trainers for gold, or automatic on level?
6. Durability: keep, or another gold sink?
7. Skill gain: steps (TC) or straight fall (AC, CM)?
8. Delays and deposits (1 hour mail, auction deposit): keep? They slow theft and price games.
9. Should editing an item definition change existing items?
10. Timers for refund and loot trade: played time, as in WoW, or real time?
11. Account-bound items: they need an account owner across characters.

## 25. Not checked

- The emulators' database layer (not in the checkouts): order of async saves, retry and failure behaviour.
- Nothing was run. Crash and duplication cases come from reading the order of statements.
- Blizzard's real values. Where emulators agree, they may share an origin.
- AN: only trade, mail and auction paths. VM: only trade and save calls. AC and CM: only the points cited.
- Quest rewards, loot tables and loot rules, guild ranks and pets, beyond where they touch items.
- The client's auction, guild bank, trainer and achievement screens, beyond the functions cited.
- Wrapped gifts, charters, barber shop, item text and recruit-a-friend.

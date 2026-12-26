/// Forging on the rows of data/items, on any kind of Records. Coats, mantles and masks are the kinds 17, 18 and 19. Their looks are 115 to 123: each shape in
/// road cloth, lantern paper and learned shell.
module engine.server.test.forging;

import engine.game.colouring : Colouring;
import engine.game.deeds : FormKey, FormRewardDef, FormStanding, Gives, RewardWhen;
import engine.game.forging;
import engine.game.itemdefs : ItemId, ItemPlace;
import engine.game.looks : LookId;
import engine.game.talks : MissionId;
import engine.protocol.items;
import engine.server.characters;
import engine.server.items.bags;
import engine.server.items.forging;
import engine.server.test.bags : InMemory, Owner, withOwner;
import engine.server.test.records : Asker, Shelf;
import engine.server.test.support : forgeRows, item, itemRows;
import std.algorithm : canFind, map;
import std.array : array;
import std.exception : assertThrown;

private enum coat = ShapeId(1), mantle = ShapeId(2), mask = ShapeId(3), cloth = MaterialId(1), paper = MaterialId(2), shell = MaterialId(3);
private enum blood = ColourId(4), gold = ColourId(6), eye = SignId(1);

private Forged by(ulong maker, string name, Design design)
{
    return Forged(design, maker, name);
}

/// The same for all kinds of Records.
package void checkForged(Shelf delegate() made)
{
    auto shelf = made();
    auto asker = Asker(shelf);
    asker.run;
    auto erna = Owner(&asker, asker.account(1, "Erna")), bo = Owner(&asker, asker.account(2, "Bo"));
    erna.gets(item("test_coat"), 1, 3);

    // it goes into the bag, black, and says who made it
    const rain = Design(coat, cloth, blood, gold, eye, "Night Rain");
    assert(erna.does((ref Bags bags) => bags.forge(by(1, "Erna", rain), [cloth])) == ItemResult.done);
    const piece = erna.at(Box.backpack, 1);
    assert(piece.type == item("forged_coat") && piece.made == Forged(rain, 1, "Erna", false) && erna.goods.looks == [LookId(103)]);

    // asked twice there is one, and as a wish of its own there is another
    {
        auto bags = Bags(erna.rules, erna.goods, true);
        assert(bags.forge(by(1, "Erna", rain), [cloth]) == ItemResult.done);
        auto request = erna.asks(bags);
        request.number = asker.last + 1;
        erna.save(request);
        asker.records.ask(request);
        const again = asker.until(request.number);
        assert(again[$ - 1].result == Result.already && again[$ - 1].goods[0].goods == erna.goods && erna.goods.items.length == 3);
    }

    // worn for the first time it has its colours, and keeps them: 4 + 256 * 6 + 65,536 * 1 + 16,777,216 * 3
    assert(erna.does((ref Bags bags) => bags.use(piece.id)) == ItemResult.done && erna.at(Box.worn, 2).made == Forged(rain, 1, "Erna", true));
    assert(erna.rules.wornLooks(erna.goods) == [115] && coloursOf(erna.goods) == [50_398_724]);
    assert(erna.does((ref Bags bags) => bags.use(piece.id)) == ItemResult.done && erna.at(Box.backpack, 1).made.isWorn && !coloursOf(erna.goods).length);

    // made anew it is the same piece, of paper now. It cannot become a mantle
    const day = Design(coat, paper, gold, blood, SignId.init, "Åsas dag");
    assert(erna.does((ref Bags bags) => bags.remake(piece.id, day, [cloth])) == ItemResult.notKnown);
    assert(erna.does((ref Bags bags) => bags.remake(piece.id, Design(mantle, paper, gold, blood, SignId.init, "Åsas dag"), [cloth, paper])) == ItemResult.wrongPlace);
    assert(erna.does((ref Bags bags) => bags.remake(piece.id, day, [cloth, paper])) == ItemResult.done);
    assert(erna.at(Box.backpack, 1).id == piece.id && erna.at(Box.backpack, 1).made == Forged(day, 1, "Erna", true));

    // Bo makes a mask for her. It says so for ever
    assert(erna.does((ref Bags bags) => bags.forge(by(2, "Bo", Design(mask, cloth, blood, blood, eye, "For Erna")), [cloth])) == ItemResult.done);
    const gift = erna.at(Box.backpack, 3);
    assert(gift.made.maker == 2 && gift.made.makerName == "Bo" && !bo.goods.items.length);
    assert(erna.does((ref Bags bags) => bags.remake(gift.id, Design(mask, cloth, gold, gold, eye, "Still from Bo"), [cloth])) == ItemResult.done && erna.at(Box.backpack, 3).made.makerName == "Bo");

    // nobody changes a forged piece by another way, and nobody makes one so
    void refused(ItemChange change)
    {
        Request lie = {kind: Request.Kind.items, account: 1, change: change};
        assert(asker.answer(lie).fault.length && asker.look(1).goods == erna.goods);
    }
    Item other = erna.at(Box.backpack, 3);
    const before = other;
    other.made.design.name = "Mine";
    refused(ItemChange(Reason.moved, 0, [ItemLine(before, other)]));
    other = before;
    other.made.maker = 1;
    refused(ItemChange(Reason.forged, other.type.value, [ItemLine(before, other)]));
    other.id = 0;
    refused(ItemChange(Reason.first, 77, [ItemLine(Item.init, other)]));
    refused(ItemChange(Reason.forged, 17, [ItemLine(Item.init, Item(0, item("forged_coat"), 1, Spot(Box.waiting)))]));
    refused(ItemChange(Reason.moved, 0, [ItemLine(before)]));

    // melted it is gone, and nothing else is
    assert(erna.does((ref Bags bags) => bags.melt(gift.id)) == ItemResult.done && erna.goods.items.length == 3 && !erna.has(item("forged_mask")));
    assert(erna.does((ref Bags bags) => bags.melt(gift.id)) == ItemResult.notThere && erna.does((ref Bags bags) => bags.melt(erna.of("test_coat"))) == ItemResult.notThere);

    // also after the next start
    auto next = Asker(shelf);
    assert(next.look(1).goods == erna.goods);
}

unittest // in memory
{
    checkForged(() => new InMemory);
}

unittest // Its look belongs to the piece: a test coat cannot show it. The other way round it can, and then nobody sees its colours
{
    withOwner((ref Owner own) {
        const plain = own.of("test_coat");
        assert(own.does((ref Bags bags) => bags.use(own.of("test_bag"))) == ItemResult.done);
        assert(own.does((ref Bags bags) => bags.forge(by(1, "Erna", Design(coat, shell, blood, gold, eye, "Shell")), [shell])) == ItemResult.done);
        const forged = own.of("forged_coat");
        assert(own.does((ref Bags bags) => bags.show(plain, LookId(117))) == ItemResult.wrongPlace);
        assert(own.does((ref Bags bags) => bags.use(forged)) == ItemResult.done && own.rules.wornLooks(own.goods) == [117] && coloursOf(own.goods).length == 1);
        assert(own.does((ref Bags bags) => bags.show(forged, LookId(103))) == ItemResult.done && own.rules.wornLooks(own.goods) == [103] && !coloursOf(own.goods).length);
        // a set remembers what it showed, and nothing of it is touched in a fight
        assert(own.does((ref Bags bags) => bags.save(1, "Forged", ItemId.init, EquipmentSet.init)) == ItemResult.done);
        assert(own.does((ref Bags bags) => bags.show(forged, LookId.init)) == ItemResult.done && own.does((ref Bags bags) => bags.use(plain)) == ItemResult.done);
        assert(own.does((ref Bags bags) => bags.wear(1)) == ItemResult.done && own.rules.wornLooks(own.goods) == [103] && own.at(Box.worn, 2).made.isWorn);
        assert(own.does((ref Bags bags) => bags.melt(forged), false) == ItemResult.needsCalm);
        assert(own.does((ref Bags bags) => bags.remake(forged, Design(coat, shell, gold, gold, eye, "Shell"), [shell]), false) == ItemResult.needsCalm);
    });
}

unittest // Fifteen in the backpack beside the coat, then there is no room. Twenty in all, then no more, however much room there is
{
    const rules = new const ItemRules(itemRows, new const ForgeRules(forgeRows));
    const made = by(1, "Erna", Design(coat, cloth, blood, gold, eye, "One of many"));
    Goods own;
    ItemResult one()
    {
        auto bags = Bags(rules, own, true);
        const result = bags.forge(made, [cloth]);
        if (result == ItemResult.done)
            foreach (line; bags.change.lines)
            {
                Item piece = line.after;
                piece.id = own.items.length + 1;
                own.items ~= piece;
            }
        return result;
    }
    own.items = [Item(1, item("test_coat"), 1, Spot(Box.backpack, 5))];
    foreach (_; 0 .. 15)
        assert(one == ItemResult.done);
    assert(own.items.length == 16 && one == ItemResult.noRoom);
    own.items ~= Item(17, item("test_bag"), 1, Spot(Box.bagPlaces, 0));
    foreach (_; 0 .. 5)
        assert(one == ItemResult.done);
    assert(own.items.length == 22 && one == ItemResult.tooMany);
}

unittest // Who may choose what
{
    const forging = new const ForgeRules(forgeRows);
    const good = Design(mantle, paper, ColourId(12), ColourId(1), SignId(8), "Good");
    ItemResult asks(scope void delegate(ref Design) change)
    {
        Design one = good;
        change(one);
        return forging.answerTo(one, [cloth, paper]);
    }
    assert(asks((ref one) {}) == ItemResult.done && asks((ref one) { one.sign = SignId.init; }) == ItemResult.done);
    assert(asks((ref one) { one.material = shell; }) == ItemResult.notKnown && asks((ref one) { one.shape = ShapeId(4); }) == ItemResult.notKnown);
    assert(asks((ref one) { one.cloth = ColourId(13); }) == ItemResult.notKnown && asks((ref one) { one.edge = ColourId.init; }) == ItemResult.notKnown);
    assert(asks((ref one) { one.sign = SignId(9); }) == ItemResult.notKnown);
    foreach (name; ["", "Ab", "Two  spaces", "Abcdefghijklmnopqrstuvwxy", "Num8er"])
        assert(asks((ref one) { one.name = name; }) == ItemResult.badName, name);
    foreach (i, look; [115, 116, 117, 118, 119, 120, 121, 122, 123])
        assert(forging.lookOf(Design(ShapeId(cast(uint) i / 3 + 1), MaterialId(cast(uint) i % 3 + 1))) == LookId(look));
    assert(forgeRows.colours.length == 12 && forgeRows.signs.length == 8);
}

unittest // Everybody has road cloth. The oil cart, mission 1, gives paper, and Narai's second form, of mission 2, the shell. His first gives nothing to forge with
{
    import engine.core.tabletext : loadTables;
    import engine.game.forging : materialsOf;

    const rows = forgeRows;
    const rewards = [FormRewardDef(9, MissionId(2), 2, RewardWhen.won, Gives.material, 3)];
    MaterialId[] knows(FormStanding[] forms, MissionId[] done) { return materialsOf(rows.materials, rewards, forms, done); }
    assert(knows(null, null) == [cloth] && knows(null, [MissionId(1)]) == [cloth, paper] && knows(null, [MissionId(2)]) == [cloth]);
    const first = FormStanding(FormKey(MissionId(2), 1), true), second = FormStanding(FormKey(MissionId(2), 2), true), lost = FormStanding(FormKey(MissionId(2), 2), false);
    assert(knows([first, lost], null) == [cloth] && knows([first, second], [MissionId(1)]) == [cloth, paper, shell]);
}

unittest // Rows that make no sense are refused, and without rows nothing can be forged
{
    void bad(scope void delegate(ref ForgeTables) spoil)
    {
        auto rows = forgeRows;
        spoil(rows);
        assertThrown(new const ForgeRules(rows));
    }
    bad((ref rows) { rows.looks = rows.looks[1 .. $]; });
    bad((ref rows) { rows.looks[0].look = rows.looks[1].look; });
    bad((ref rows) { rows.looks[0].look = LookId(103); });
    bad((ref rows) { rows.shapes[0].item = item("test_coat"); });
    bad((ref rows) { rows.shapes[0].item = rows.shapes[1].item; });
    bad((ref rows) { rows.rules = null; });
    bad((ref rows) { rows.colours[0].id = ColourId(256); });
    const none = new const ItemRules(itemRows, new const ForgeRules(ForgeTables.init));
    auto bags = Bags(none, Goods.init, true);
    assert(bags.forge(by(1, "Erna", Design(coat, cloth, blood, gold, eye, "Nothing")), [cloth]) == ItemResult.notKnown);
}

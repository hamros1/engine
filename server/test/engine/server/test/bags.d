/// What may be done with the test pieces of data/items, on any kind of Records. Everybody gets, in this order: hood, veil, coat, gloves, sash, trousers, boots,
/// cloak, long coat, hat, two bags for 8, and 25 of the oil, of which 20 lie on a pile. That is 14 of the 16 places of the backpack.
module engine.server.test.bags;

import engine.core.random : Random;
import engine.game.itemdefs : ItemDef, ItemId, ItemPlace, ItemTables;
import engine.game.looks : LookId;
import engine.protocol.items;
import engine.server.characters;
import engine.server.items.bags;
import engine.server.items.forging : ForgeRules;
import engine.server.test.records : Asker, Shelf;
import engine.server.test.support : forgeRows, item, itemRows, mage;
import std.algorithm : all, any, canFind, count, countUntil, filter, map, sum;
import std.array : array;
import std.conv : text;

/// Somebody and what is theirs, as saved.
package struct Owner
{
    Asker* asker;
    ulong account;
    const ItemRules rules;
    Goods goods;

    this(Asker* asker, ulong account)
    {
        this.asker = asker;
        this.account = account;
        rules = new const ItemRules(itemRows, new const ForgeRules(forgeRows));
        goods = asker.look(account).goods;
    }

    Request asks(const ref Bags bags)
    {
        Request request = {kind: Request.Kind.items, account: account};
        if (bags.changed.number)
        {
            request.kind = Request.Kind.set;
            request.set = bags.changed;
        }
        else
            request.change = bags.change;
        return request;
    }

    /// Asked, and saved when it is possible.
    ItemResult does(scope ItemResult delegate(ref Bags) act, bool calm = true)
    {
        auto bags = Bags(rules, goods, calm);
        const result = act(bags);
        if (result == ItemResult.done)
            save(asks(bags));
        return result;
    }

    void save(Request request)
    {
        const answer = asker.answer(request);
        assert(!answer.fault.length, answer.fault);
        goods = answer.goods[0].goods;
    }

    /// Given, and then as much of it as there is room for.
    void gets(ItemId type, uint count, ulong cause, Story story = Story.init)
    {
        Request request = {kind: Request.Kind.items, account: account, change: gift(rules, type, count, Reason.first, cause, story)};
        save(request);
        does((ref Bags bags) { bags.collect; return ItemResult.done; });
    }

    void getsAll()
    {
        foreach (ref row; rules.firstItems)
            gets(row.item, row.count, row.id);
    }

    Item at(Box box, size_t slot = 0) const
    {
        const place = goods.items.countUntil!((ref const one) => one.spot == Spot(box, cast(ubyte) slot));
        return place < 0 ? Item.init : goods.items[place];
    }

    ulong of(string name, size_t n = 0) const
    {
        return goods.items.filter!((ref const one) => one.type == item(name)).array[n].id;
    }

    size_t waiting() const
    {
        return goods.items.count!((ref const one) => one.spot.box == Box.waiting);
    }

    uint has(ItemId type) const
    {
        return goods.items.filter!((ref const one) => one.type == type).map!((ref const one) => cast(uint) one.count).sum;
    }

    /// Whatever has happened: each thing is where it can be, and nowhere are two.
    void check() const
    {
        const bags = Bags(rules, goods, true);
        foreach (i, ref one; goods.items)
        {
            const def = rules.find(one.type);
            assert(one.count >= 1 && one.count <= def.most);
            if (one.spot.box == Box.waiting)
                continue;
            assert(one.spot.slot < bags.roomOf(one.spot.box), text(one));
            assert(one.spot.box != Box.worn || def.place == one.spot.slot + 1);
            assert(one.spot.box != Box.bagPlaces || def.place == ItemPlace.bag);
            assert(!goods.items[0 .. i].any!((ref const other) => other.spot == one.spot || other.id == one.id));
        }
    }
}

/// The same for all kinds of Records.
package void checkOwned(Shelf delegate() made)
{
    auto shelf = made();
    auto asker = Asker(shelf);
    asker.run;
    auto erna = Owner(&asker, asker.account(1, "Erna")), bo = Owner(&asker, asker.account(2, "Bo"));

    // a gift comes once, however often it is asked for, and in its place
    assert(!erna.goods.items.length);
    erna.getsAll;
    assert(erna.goods.items.length == 14 && erna.goods.given.length == 12 && erna.goods.looks.length == 10);
    assert(erna.at(Box.backpack, 0).type == item("test_hood") && erna.at(Box.backpack, 12).count == 20 && erna.at(Box.backpack, 13).count == 5);
    erna.getsAll;
    assert(erna.goods.items.length == 14 && erna.has(item("test_oil")) == 25 && !bo.goods.items.length);

    // the same request twice changes once, also when it says something that is not true any more
    {
        auto bags = Bags(erna.rules, erna.goods, true);
        assert(bags.use(erna.of("test_hood")) == ItemResult.done);
        auto request = erna.asks(bags);
        request.number = asker.last + 1;
        erna.save(request);
        assert(erna.at(Box.worn, 0).type == item("test_hood") && !erna.at(Box.backpack, 0).count);
        asker.records.ask(request);
        const again = asker.until(request.number);
        assert(again[$ - 1].result == Result.already && again[$ - 1].goods[0].goods == erna.goods);
        // and a new one that is not true is refused, and nothing of it is done
        request.change.lines ~= ItemLine(Item.init, Item(0, item("test_oil"), 1, Spot(Box.backpack, 0)));
        assert(asker.answer(request).fault.length);
        Request lie = {kind: Request.Kind.items, account: 1};
        const oil = erna.at(Box.backpack, 13), hat = erna.at(Box.backpack, 9);
        lie.change = ItemChange(Reason.moved, 0, [ItemLine(hat, Item(hat.id, hat.type, 1, Spot(Box.backpack, 0))), ItemLine(oil, Item(oil.id, oil.type, 5, Spot(Box.backpack, 0)))]);
        assert(asker.answer(lie).fault.length && asker.look(1).goods == erna.goods);        // two in one place
        lie.account = 2;
        assert(asker.answer(lie).fault.length);                                             // somebody else's
        lie.account = 77;
        assert(asker.answer(lie).fault.length);                                             // nobody's
    }

    checkDeals(asker, erna, bo);

    // two change places in one go, and a set comes back as it was saved
    assert(erna.does((ref Bags bags) => bags.move(erna.of("test_veil"), Spot(Box.backpack, 2), 0)) == ItemResult.done);
    assert(erna.at(Box.backpack, 2).type == item("test_veil") && erna.at(Box.backpack, 1).type == item("test_coat"));
    EquipmentSet more = {class_: mage, inMatches: [3, 0, 5], onMissions: [0, 9]};
    assert(erna.does((ref Bags bags) => bags.save(2, "Åsa", item("test_hat"), more)) == ItemResult.done);
    const saved = erna.goods.sets[0];
    assert(erna.goods.sets.length == 1 && saved.number == 2 && saved.name == "Åsa" && saved.class_ == mage && saved.inMatches == [3u, 0, 5] && saved.onMissions == [0u, 9]);
    assert(saved.pieces == [EquipmentSet.Piece(0, erna.of("test_hood"))]);

    // how it was earned stays with it, and what was earned otherwise lies on another pile
    const story = Story(4, [2, 0, 4_000_000_000]);
    erna.gets(item("test_oil"), 7, 5_000_000_000, story);
    assert(erna.goods.items[$ - 1].story == story && erna.goods.items[$ - 1].spot.box == Box.backpack && erna.at(Box.backpack, 13).count == 5);
    assert(erna.does((ref Bags bags) => bags.sorted) == ItemResult.done && erna.goods.items.filter!((ref const one) => one.story == story).array[0].count == 7);

    // also after the next start
    auto next = Asker(shelf);
    assert(next.look(1).goods == erna.goods);
    asker = next;
    asker.run;
    assert(erna.does((ref Bags bags) => bags.save(2, null, ItemId.init, more)) == ItemResult.done && !erna.goods.sets.length);

    // Whatever somebody does, nothing is lost and nothing comes from nothing
    playAround(erna, 200);
}

/// Several people in one request. Kinds of which there is one, or one for each. Erna and Bo are 1 and 2, and at the end neither has any of it.
private void checkDeals(ref Asker asker, ref Owner erna, ref Owner bo)
{
    const mask = item("horned_mask"), shell = item("shed_shell"), before = erna.goods, his = bo.goods;
    ItemDeal gives(ulong account, ItemId type, Reason reason = Reason.deed, ulong cause = 0)
    {
        return ItemDeal(account, Taking.init, gift(erna.rules, type, 1, reason, cause ? cause : type.value));
    }
    ItemDeal loses(ulong account, ItemId type)
    {
        return ItemDeal(account, taking(erna.rules, type));
    }
    Answer deal(ItemDeal[] deals, ulong number = 0)
    {
        Request request = {kind: Request.Kind.deal, deals: deals, number: number};
        if (!number)
            return asker.answer(request);
        asker.records.ask(request);
        return asker.until(number)[$ - 1];
    }
    void look()
    {
        erna.goods = asker.look(1).goods;
        bo.goods = asker.look(2).goods;
    }

    // one fight gives two pieces to one of them and one to the other. Asked again it gives nothing more
    const won = deal([gives(1, shell), gives(1, mask), gives(2, shell)]);
    look();
    assert(!won.fault.length && won.goods == [GoodsOf(1, erna.goods), GoodsOf(2, bo.goods)]);
    assert(erna.has(shell) == 1 && erna.has(mask) == 1 && bo.has(shell) == 1 && !bo.has(mask));
    const again = deal([gives(1, shell), gives(1, mask), gives(2, shell)], won.request.number);
    assert(!again.fault.length && again.goods == won.goods);
    // but with the same receipt something else is refused, and not forgotten
    auto two = gives(1, mask);
    two.change.lines ~= two.change.lines;
    assert(deal([two], won.request.number).fault.length);

    // the mask is worn when it goes, and Bo has it in the same moment. Asked again it stays with him, and he can lose it and win it again
    assert(erna.does((ref Bags bags) { bags.collect(); return bags.use(erna.of("horned_mask")); }) == ItemResult.done && erna.at(Box.worn, 1).type == mask);
    foreach (_; 0 .. 2)
    {
        const over = deal([loses(1, mask), gives(2, mask)]);
        assert(!over.fault.length && !deal([loses(1, mask), gives(2, mask)], over.request.number).fault.length);
        look();
        assert(!erna.has(mask) && !erna.at(Box.worn, 1).count && bo.has(mask) == 1 && !erna.goods.looks.canFind(LookId(114)) && bo.goods.looks.canFind(LookId(114)));
        const back = deal([loses(2, mask), gives(1, mask)]);
        assert(back.goods.map!(one => one.account).array == [2UL, 1]);
        look();
        assert(erna.has(mask) == 1 && !bo.has(mask));
    }

    // One set has the mask, another shows its look over the veil, and so she stands there when she loses it. Both sets stay, and the veil shows itself
    assert(erna.does((ref Bags bags) { bags.collect(); return bags.use(erna.of("horned_mask")); }) == ItemResult.done);
    assert(erna.does((ref Bags bags) => bags.save(1, "Own", ItemId.init, EquipmentSet.init)) == ItemResult.done);
    const veil = erna.of("test_veil");
    assert(erna.does((ref Bags bags) => bags.use(veil)) == ItemResult.done && erna.does((ref Bags bags) => bags.show(veil, LookId(114))) == ItemResult.done);
    assert(erna.does((ref Bags bags) => bags.save(2, "Shown", ItemId.init, EquipmentSet.init)) == ItemResult.done);
    const hood = EquipmentSet.Piece(0, erna.of("test_hood"));       // she wears it all the time
    assert(erna.goods.sets[0].pieces == [hood, EquipmentSet.Piece(1, erna.of("horned_mask"))] && erna.goods.sets[1].pieces == [hood, EquipmentSet.Piece(1, veil, LookId(114))]);
    deal([loses(1, mask), gives(2, mask)]);
    look();
    assert(!erna.has(mask) && erna.at(Box.worn, 1).id == veil && !erna.at(Box.worn, 1).look && !erna.goods.looks.canFind(LookId(114)));
    assert(erna.goods.sets.length == 2 && erna.goods.sets[0].pieces == [hood] && erna.goods.sets[1].pieces == [hood, EquipmentSet.Piece(1, veil)]);
    deal([loses(2, mask), gives(1, mask)]);
    look();
    foreach (ubyte number; 1 .. 3)
        assert(erna.does((ref Bags bags) => bags.save(number, null, ItemId.init, EquipmentSet.init)) == ItemResult.done);
    assert(erna.does((ref Bags bags) => bags.move(veil, Spot(Box.backpack, 1), 0)) == ItemResult.done);
    // what is not Sole keeps its look
    deal([loses(2, shell)]);
    look();
    assert(!bo.has(shell) && bo.goods.looks.canFind(LookId(112)));
    deal([gives(2, shell)]);
    look();

    // nobody is there to get it: then nobody loses it
    assert(deal([loses(1, mask), gives(77, mask)]).fault.length);
    const kept = erna.goods;
    look();
    assert(erna.goods == kept && erna.has(mask) == 1);
    // From somebody who has none, to the same one: asked again after a lost answer they still have it
    const round = deal([loses(2, mask), gives(2, mask)]);
    look();
    assert(!round.fault.length && bo.has(mask) == 1);
    assert(!deal([loses(2, mask), gives(2, mask)], round.request.number).fault.length);
    look();
    assert(bo.has(mask) == 1);
    deal([loses(2, mask)]);
    look();
    // whoever has none loses none, and only what is lost becomes less
    assert(!deal([loses(2, mask)]).fault.length && asker.look(2).goods == bo.goods);
    auto less = ItemDeal(1, Taking.init, loss(erna.goods, Taking(mask)));
    less.change.reason = Reason.deed;
    assert(deal([less]).fault.length);

    // The same cause for another reason is another cause. Erna had the first one, and the deed gives
    assert(erna.goods.given.canFind(Given(Reason.first, 1)));
    deal([gives(1, mask, Reason.deed, 1), gives(1, mask, Reason.first, 1)]);
    look();
    assert(erna.has(mask) == 2);

    deal([loses(1, mask), loses(1, shell), loses(2, shell)]);
    look();
    assert(erna.goods.items == before.items && erna.goods.given == before.given && bo.goods.items == his.items);
}

/// So many wishes by dice, possible or not. Three quarters of them are saved, the others only planned.
private void playAround(ref Owner owner, uint times)
{
    auto random = Random(5);
    uint[ItemId] before;
    foreach (ref row; itemRows.items)
        before[row.id] = owner.has(row.id);
    size_t done;
    foreach (_; 0 .. times)
    {
        const id = owner.goods.items[random.below(cast(uint) owner.goods.items.length)].id;
        const to = Spot(cast(Box)(1 + random.below(7)), cast(ubyte) random.below(16));
        const n = cast(ushort) random.below(8), number = cast(ubyte)(1 + random.below(3)), what = random.below(12);
        const calm = random.below(8) > 0;
        const result = owner.does((ref Bags bags) {
            switch (what)
            {
            case 0: .. case 5: return bags.move(id, to, n);
            case 6: .. case 7: return bags.use(id);
            case 8: return n < 2 ? bags.sorted : bags.use(id);
            case 9: return bags.show(id, LookId(101 + random.below(10)));
            case 10: return bags.save(number, text("Set ", number), ItemId.init, EquipmentSet.init);
            default: return bags.wear(number);
            }
        }, calm);
        done += result == ItemResult.done;
        owner.check;
        foreach (type, much; before)
            assert(owner.has(type) == much, text(type));
    }
    assert(done * 5 > times && done < times, text(done));
}

package final class InMemory : Shelf
{
    import engine.server.characters.memory : Memory;

    private Memory memory;

    this() { memory = new Memory; }
    Records open() { return memory; }
    void pass() {}
}

package void withOwner(scope void delegate(ref Owner) test, bool getsAll = true)
{
    auto asker = Asker(new InMemory);
    asker.run;
    auto owner = Owner(&asker, asker.account(1, "Erna"));
    if (getsAll)
        owner.getsAll;
    test(owner);
    owner.check;
}

unittest // in memory, and 20,000 wishes by dice
{
    checkOwned(() => new InMemory);
    withOwner((ref Owner own) { playAround(own, 20_000); });
}

unittest // Piles: 5 onto 20 changes nothing, 8 of the 20 onto the 5 make 12 and 13, and a third pile of 3 of them. Sorted they are 20 and 5 again
{
    withOwner((ref Owner own) {
        const big = own.at(Box.backpack, 12).id, small = own.at(Box.backpack, 13).id;
        assert(own.does((ref Bags bags) => bags.move(small, Spot(Box.backpack, 12), 0)) == ItemResult.done);
        assert(own.at(Box.backpack, 12).count == 20 && own.at(Box.backpack, 13).count == 5);
        assert(own.does((ref Bags bags) => bags.move(big, Spot(Box.backpack, 13), 8)) == ItemResult.done);
        assert(own.at(Box.backpack, 12).count == 12 && own.at(Box.backpack, 13).count == 13);
        assert(own.does((ref Bags bags) => bags.move(small, Spot(Box.backpack, 15), 3)) == ItemResult.done);
        assert(own.at(Box.backpack, 13).count == 10 && own.at(Box.backpack, 15).count == 3 && own.goods.items.length == 15);
        assert(own.does((ref Bags bags) => bags.move(big, Spot(Box.backpack, 0), 3)) == ItemResult.wrongPlace);        // a part does not change places
        assert(own.does((ref Bags bags) => bags.sorted) == ItemResult.done && own.goods.items.length == 14);
        // sole, living, cursed, awakened, named, then the corps by place, then the plain
        const names = ["test_long_coat", "test_coat", "test_veil", "test_cloak", "test_sash", "test_hood", "test_boots", "test_oil", "test_oil", "test_hat", "test_gloves", "test_trousers", "test_bag", "test_bag"];
        foreach (i, name; names)
            assert(own.at(Box.backpack, i).type == item(name), name);
        assert(own.at(Box.backpack, 7).count == 20 && own.at(Box.backpack, 8).count == 5);
        const before = own.goods;
        assert(own.does((ref Bags bags) => bags.sorted) == ItemResult.done && own.goods == before);
        // 12 and 13 onto one pile: 20 stay, 5 are left
        assert(own.does((ref Bags bags) => bags.move(own.at(Box.backpack, 7).id, Spot(Box.backpack, 15), 8)) == ItemResult.done);
        assert(own.does((ref Bags bags) => bags.move(own.at(Box.backpack, 7).id, Spot(Box.backpack, 15), 0)) == ItemResult.done);
        assert(own.at(Box.backpack, 15).count == 20 && !own.at(Box.backpack, 7).count);
    });
}

unittest // Bags: 16 places, 24 with one of them. A full one only changes places with another bag, and nothing goes into itself
{
    withOwner((ref Owner own) {
        const one = own.of("test_bag"), two = own.of("test_bag", 1), hat = own.of("test_hat");
        assert(own.does((ref Bags bags) => bags.move(hat, Spot(Box.bag1, 0), 0)) == ItemResult.wrongPlace);
        assert(own.does((ref Bags bags) => bags.use(one)) == ItemResult.done && own.at(Box.bagPlaces, 0).id == one);
        assert(own.does((ref Bags bags) => bags.move(one, Spot(Box.bag1, 0), 0)) == ItemResult.wrongPlace);
        assert(own.does((ref Bags bags) => bags.move(hat, Spot(Box.bag1, 7), 0)) == ItemResult.done);
        assert(own.does((ref Bags bags) => bags.move(hat, Spot(Box.bag1, 8), 0)) == ItemResult.wrongPlace);
        assert(own.does((ref Bags bags) => bags.use(one)) == ItemResult.bagNotEmpty);
        assert(own.does((ref Bags bags) => bags.move(two, Spot(Box.bag1, 3), 0)) == ItemResult.done);
        assert(own.does((ref Bags bags) => bags.move(two, Spot(Box.bagPlaces, 0), 0)) == ItemResult.wrongPlace);      // into what it holds
        assert(own.does((ref Bags bags) => bags.move(two, Spot(Box.backpack, 10), 0)) == ItemResult.done);
        assert(own.does((ref Bags bags) => bags.move(two, Spot(Box.bagPlaces, 0), 0)) == ItemResult.done);            // the hat stays where it was
        assert(own.at(Box.bagPlaces, 0).id == two && own.at(Box.backpack, 10).id == one && own.at(Box.bag1, 7).id == hat);
        assert(own.does((ref Bags bags) => bags.move(two, Spot(Box.bagPlaces, 2), 0)) == ItemResult.done && own.at(Box.bag3, 7).id == hat);
        assert(own.does((ref Bags bags) => bags.move(hat, Spot(Box.bagPlaces, 1), 0)) == ItemResult.wrongPlace);
        assert(own.does((ref Bags bags) => bags.move(999, Spot(Box.backpack, 1), 0)) == ItemResult.notThere);
    });
}

unittest // Clothes: each in its place, not in a fight, the old one into the place of the new one. 14 and 40 of the oil are 16 places, and what is worn finds none
{
    withOwner((ref Owner own) {
        const hood = own.of("test_hood"), hat = own.of("test_hat"), coat = own.of("test_coat");
        assert(own.does((ref Bags bags) => bags.use(hood), false) == ItemResult.needsCalm);
        assert(own.does((ref Bags bags) => bags.use(hood)) == ItemResult.done && own.at(Box.worn, 0).id == hood);
        assert(own.does((ref Bags bags) => bags.use(hat)) == ItemResult.done && own.at(Box.worn, 0).id == hat && own.at(Box.backpack, 9).id == hood);
        assert(own.does((ref Bags bags) => bags.move(coat, Spot(Box.worn, 0), 0)) == ItemResult.wrongPlace);
        assert(own.does((ref Bags bags) => bags.use(own.at(Box.backpack, 12).id)) == ItemResult.wrongPlace);
        assert(own.rules.wornLooks(own.goods) == [110]);
        // it may show the other look of its place, once that is known
        assert(own.does((ref Bags bags) => bags.show(hat, LookId(101))) == ItemResult.done && own.rules.wornLooks(own.goods) == [101]);
        assert(own.does((ref Bags bags) => bags.show(hat, LookId(103))) == ItemResult.wrongPlace);
        assert(own.does((ref Bags bags) => bags.show(hat, LookId.init), false) == ItemResult.needsCalm);
        assert(own.does((ref Bags bags) => bags.show(hat, LookId(110))) == ItemResult.done && own.rules.wornLooks(own.goods) == [110]);

        own.gets(item("test_oil"), 55, 100);          // 5 + 55 fill the open pile and two more places, and one is left: 15 + 20 + 20
        assert(own.at(Box.backpack, 13).count == 20 && own.at(Box.backpack, 0).count == 20 && own.at(Box.backpack, 14).count == 20 && !own.at(Box.backpack, 15).count && !own.waiting);
        own.gets(item("test_oil"), 45, 101);          // one place, and 25 wait on two piles
        assert(own.at(Box.backpack, 15).count == 20 && own.waiting == 2 && own.has(item("test_oil")) == 125);
        assert(own.does((ref Bags bags) => bags.use(hat)) == ItemResult.noRoom);
        assert(own.does((ref Bags bags) { bags.collect; return ItemResult.done; }) == ItemResult.done && own.waiting == 2);
        assert(own.does((ref Bags bags) => bags.use(own.of("test_bag"))) == ItemResult.done);         // 9 places more
        assert(own.does((ref Bags bags) { bags.collect; return ItemResult.done; }) == ItemResult.done && !own.waiting && own.has(item("test_oil")) == 125);
    });
}

unittest // A set goes on whole or not at all, with the looks that it was saved with
{
    withOwner((ref Owner own) {
        const hood = own.of("test_hood"), hat = own.of("test_hat"), coat = own.of("test_coat"), boots = own.of("test_boots");
        foreach (id; [hood, coat])
            assert(own.does((ref Bags bags) => bags.use(id)) == ItemResult.done);
        assert(own.does((ref Bags bags) => bags.show(hood, LookId(110))) == ItemResult.done);
        assert(own.does((ref Bags bags) => bags.save(1, "One", ItemId.init, EquipmentSet.init)) == ItemResult.done);
        assert(own.does((ref Bags bags) => bags.save(2, "one", ItemId.init, EquipmentSet.init)) == ItemResult.twice);
        assert(own.does((ref Bags bags) => bags.save(11, "x", ItemId.init, EquipmentSet.init)) == ItemResult.notThere);
        assert(own.does((ref Bags bags) => bags.save(2, "abcdefghijklmnopq", ItemId.init, EquipmentSet.init)) == ItemResult.badName);
        assert(own.does((ref Bags bags) => bags.show(hood, LookId.init)) == ItemResult.done);
        assert(own.does((ref Bags bags) => bags.use(hat)) == ItemResult.done && own.does((ref Bags bags) => bags.use(boots)) == ItemResult.done);
        assert(own.does((ref Bags bags) => bags.save(2, "Two", ItemId.init, EquipmentSet.init)) == ItemResult.done);
        assert(own.does((ref Bags bags) => bags.wear(1), false) == ItemResult.needsCalm);
        assert(own.does((ref Bags bags) => bags.wear(1)) == ItemResult.done && own.rules.wornLooks(own.goods) == [110, 103]);
        assert(!own.at(Box.worn, 6).count && own.at(Box.worn, 0).id == hood);
        assert(own.does((ref Bags bags) => bags.wear(2)) == ItemResult.done && own.rules.wornLooks(own.goods) == [110, 103, 107] && own.at(Box.worn, 0).id == hat);

        // no room for the boots: nothing changes. Three are worn, so 11 of 16 places are taken, and 100 of the oil fill what is left
        own.gets(item("test_oil"), 115, 100);
        assert(own.at(Box.backpack, 15).count && !own.waiting);
        const before = own.goods;
        assert(own.does((ref Bags bags) => bags.wear(1)) == ItemResult.noRoom && own.goods == before);
        assert(own.does((ref Bags bags) => bags.wear(3)) == ItemResult.notThere);

        // one of them is gone for good
        Goods without = {items: own.goods.items.filter!((ref const one) => one.id != hood).array, sets: own.goods.sets, looks: own.goods.looks};
        auto bags = Bags(own.rules, without, true);
        assert(bags.wear(1) == ItemResult.notWhole);
    });
}

unittest // What is in no table any more stays, and nobody moves it, sorts it or puts something in its place
{
    withOwner((ref Owner own) {
        auto rows = itemRows;
        rows.items = rows.items.filter!((ref const row) => row.id != item("test_veil")).array;
        rows.firstItems = null;
        const rules = new const ItemRules(rows);
        const veil = own.of("test_veil");
        auto bags = Bags(rules, own.goods, true);
        assert(bags.move(veil, Spot(Box.backpack, 15), 0) == ItemResult.notKnown && bags.use(veil) == ItemResult.notKnown);
        assert(bags.move(own.of("test_hat"), Spot(Box.backpack, 1), 0) == ItemResult.notKnown);
        assert(bags.sorted == ItemResult.done);
        assert(!bags.change.lines.any!((ref const line) => line.before.id == veil || line.after.spot == Spot(Box.backpack, 1)));
    });
}

unittest // Rows that make no sense are refused
{
    import std.exception : assertThrown;

    void bad(void delegate(ref ItemDef) spoil, string name)
    {
        auto rows = itemRows;
        foreach (ref row; rows.items)
            if (row.id == item(name))
                spoil(row);
        assertThrown(new const ItemRules(rows));
    }
    bad((ref ItemDef row) { row.most = 2; }, "test_hood");
    bad((ref ItemDef row) { row.room = 0; }, "test_bag");
    bad((ref ItemDef row) { row.room = 37; }, "test_bag");
    bad((ref ItemDef row) { row.look = LookId(103); }, "test_hood");
    new const ItemRules(itemRows);
}

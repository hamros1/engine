/// Items on a whole server: they come when somebody logs in, everybody near sees what is worn, and in a match nobody changes clothes.
/// The looks of the test pieces are 101 to 110, in the order of the rows.
module engine.server.test.desk;

import engine.core.math : Vec3;
import engine.game.defs : MapId;
import engine.game.itemdefs : FirstItemDef, ItemId;
import engine.game.people : PersonDef, PersonId;
import engine.game.talks : TalkDef, TalkId, TalkRows;
import engine.game.unit : Body, UnitId;
import engine.game.world : World;
import engine.protocol;
import engine.server.characters : ItemDeal, Reason, Story, Taking;
import engine.server.gate : GateRules;
import engine.server.items.bags : gift, ItemRules, taking;
import engine.server.people : PersonPlan;
import engine.server.test.house;
import engine.server.test.support;
import std.algorithm : canFind, count, countUntil, filter, map;
import std.array : array;

private struct Yard
{
    House house;
    Guest one, other;

    static Yard open(uint oil = 25)
    {
        auto rows = itemRows;
        foreach (ref row; rows.firstItems)
            if (row.item == item("test_oil"))
                row.count = cast(ushort) oil;
        PersonDef keeper = {id: PersonId(1), map: MapId(3), name: "Keeper", class_: mage, level: 80, keeps: true};
        PersonPlan[] people = [PersonPlan(keeper, [Body(Vec3(2, 0, 0), 0)], TalkRows(null, [TalkDef(id: TalkId(7), person: PersonId(1), order: 1)]))];
        Yard yard;
        yard.house = House.open(GateRules.init, true, people, false, null, null, null, null, new const ItemRules(rows));
        yard.one = yard.house.login(1);
        yard.other = yard.house.login(2);
        yard.run(1);
        return yard;
    }

    void run(double seconds)
    {
        house.run(seconds, &one, &other);
    }

    ulong of(string name) const
    {
        return one.own.items.filter!(row => row.item == item(name).value).array[0].id;
    }

    ItemResult asks(T)(T message)
    {
        static uint number = 100;
        message.request = ++number;
        const before = one.itemAnswers.length;
        one.send(message);
        run(0.2);
        assert(one.itemAnswers.length == before + 1 && one.itemAnswers[$ - 1].request == number);
        return one.itemAnswers[$ - 1].result;
    }
}

unittest // Everybody gets the test pieces once. What one wears the other sees, also whoever comes later, and it is there after the next login
{
    auto yard = Yard.open;
    with (yard)
    {
        assert(one.own.items.length == 14 && other.own.items.length == 14 && one.known.looks.length == 10 && !one.own.waiting);
        const you = one.area.you;
        assert(!(you in other.looks));
        assert(asks(UseItem(0, of("test_coat"))) == ItemResult.done && other.looks[you] == [103] && one.looks[you] == [103]);
        assert(asks(UseItem(0, of("test_hood"))) == ItemResult.done && other.looks[you] == [101, 103]);
        assert(asks(ShowLook(0, of("test_hood"), 110)) == ItemResult.done && other.looks[you] == [110, 103]);
        assert(asks(SaveSet(0, 1, " My  own ", item("test_hood").value, [5, 0, 5], [5])) == ItemResult.done);
        assert(one.sets.all.length == 1 && one.sets.all[0].name == "My own" && one.sets.all[0].inMatches == [5, 0, 5] && one.sets.all[0].onMissions == [5] && one.sets.all[0].class_ == mage.value);
        assert(asks(UseItem(0, of("test_coat"))) == ItemResult.done && other.looks[you] == [110]);
        assert(asks(WearSet(0, 1)) == ItemResult.done && other.looks[you] == [110, 103]);
        assert(asks(SortBags(0)) == ItemResult.done && asks(MoveItem(0, 12_345, Spot(Box.backpack, 0), 0)) == ItemResult.notThere);
        assert(asks(MoveItem(0, of("test_oil"), Spot(Box.waiting, 0), 0)) == ItemResult.wrongPlace);
        assert(asks(MoveItem(0, other.own.items[0].id, Spot(Box.backpack, 15), 0)) == ItemResult.notThere);        // it is not theirs

        const before = one.own;
        one.send(Goodbye(GoodbyeReason.leaving));
        run(0.2);
        one = house.login(1);
        run(1);
        assert(one.own == before && one.looks[one.area.you] == [110, 103] && one.sets.all.length == 1 && other.looks[one.area.you] == [110, 103]);
    }
}

unittest // Something comes while they are away, asked for twice: it is there once when they come back. The third deed gives while they stand there, and tells how
{
    auto yard = Yard.open;
    with (yard)
    {
        one.send(Goodbye(GoodbyeReason.leaving));
        run(0.2);
        foreach (_; 0 .. 2)
            house.matches.desk.give(1, item("test_hat"), 1, Reason.first, 100);
        run(0.2);
        one = house.login(1);
        run(1);
        assert(one.own.items.length == 15 && !one.own.waiting && one.own.items.filter!(row => row.item == item("test_hat").value).array.length == 2);
        house.matches.desk.give(1, item("test_hat"), 1, Reason.first, 101, Story(3, [1, 2, 0]));
        run(0.2);
        assert(one.own.items.length == 16 && one.own.items[$ - 1].story == 3 && one.own.items[$ - 1].numbers == [1, 2, 0]);
    }
}

unittest // 90 of the oil are 5 piles, and 4 places are free: one waits. The keeper has nothing to give while there is no room, and then all of it
{
    auto yard = Yard.open(90);
    with (yard)
    {
        assert(one.own.items.length == 16 && one.own.waiting == 1);
        const keeper = cast(ushort) one.units.byKeyValue.filter!(pair => pair.value.name == "Keeper").front.key;
        one.send(Talk(keeper));
        run(0.3);
        assert(one.own.waiting == 1 && one.pages.length == 1);
        assert(asks(UseItem(0, of("test_boots"))) == ItemResult.done && one.own.waiting == 1);
        one.send(Talk(keeper));
        run(0.3);
        assert(!one.own.waiting && one.own.items.length == 17);
        assert(one.own.items.filter!(row => row.item == item("test_oil").value).map!(row => cast(uint) row.count).array == [20u, 20, 20, 20, 10]);
    }
}

unittest // In a match everybody sees the clothes, and nobody changes them. Bags can be tidied there
{
    auto yard = Yard.open;
    with (yard)
    {
        assert(asks(UseItem(0, of("test_cloak"))) == ItemResult.done);
        one.send(SeekMatch(true, 1, 1));
        other.send(SeekMatch(true, 1, 1));
        run(1);
        assert(one.match.phase == MatchPhase.running && other.looks[one.area.you] == [108]);
        assert(asks(UseItem(0, of("test_hood"))) == ItemResult.needsCalm && asks(UseItem(0, of("test_cloak"))) == ItemResult.needsCalm);
        assert(asks(SaveSet(0, 1, "x")) == ItemResult.done && asks(WearSet(0, 1)) == ItemResult.needsCalm);
        assert(asks(SortBags(0)) == ItemResult.done && other.looks[one.area.you] == [108]);
    }
}

unittest // Ten wishes at once are done in their order, each on what the one before has left. More than 20 wait for nobody
{
    auto yard = Yard.open;
    with (yard)
    {
        const hood = of("test_hood");
        foreach (uint i; 0 .. 10)
            one.send(UseItem(200 + i, hood));
        run(0.5);
        assert(one.itemAnswers.map!(row => row.request).array == [200u, 201, 202, 203, 204, 205, 206, 207, 208, 209]);
        assert(one.itemAnswers.count!(row => row.result == ItemResult.done) == 10);
        assert(one.own.items[one.own.items.countUntil!(row => row.id == hood)].spot == Spot(Box.backpack, 0));          // on and off five times
    }
}

unittest // A deed gives a piece to one of them, and later it goes to the other. Both see it at once, without coming again. With full bags it waits
{
    auto yard = Yard.open(90);
    with (yard)
    {
        const mask = item("horned_mask");
        auto rules = new const ItemRules(itemRows);
        ItemDeal to(ulong account) { return ItemDeal(account, Taking.init, gift(rules, mask, 1, Reason.deed, mask.value)); }
        ItemDeal loses(ulong account) { return ItemDeal(account, taking(rules, mask)); }
        size_t masks(ref Guest who) { return who.own.items.count!(row => row.item == mask.value); }

        assert(one.own.waiting == 1 && other.own.waiting == 1);
        house.matches.characters.deal([to(1)]);
        run(0.2);
        assert(!masks(one) && one.own.waiting == 2);
        foreach (name; ["test_boots", "test_hat", "test_hood"])     // the hat goes into the bags again when the hood is put on
            assert(asks(UseItem(0, of(name))) == ItemResult.done);
        const keeper = cast(ushort) one.units.byKeyValue.filter!(pair => pair.value.name == "Keeper").front.key;
        one.send(Talk(keeper));
        run(0.3);
        assert(masks(one) == 1 && !one.own.waiting);
        const you = one.area.you;
        assert(asks(UseItem(0, of("horned_mask"))) == ItemResult.done && other.looks[you] == [101, 114, 107]);

        assert(other.own.waiting == 1 && one.known.looks.canFind(114) && !other.known.looks.canFind(114));
        house.matches.characters.deal([loses(1), to(2)]);
        run(0.2);
        assert(!masks(one) && other.looks[you] == [101, 107] && one.looks[you] == [101, 107]);
        assert(other.own.waiting == 2 && other.known.looks.canFind(114) && !one.known.looks.canFind(114));

        // whoever is away when it goes comes back without it, and without its look
        other.send(Goodbye(GoodbyeReason.leaving));
        run(0.2);
        house.matches.characters.deal([loses(2), to(1)]);
        run(0.2);
        assert(one.known.looks.canFind(114) && one.own.waiting + masks(one) == 1);
        other = house.login(2);
        run(1);
        assert(!masks(other) && other.own.waiting == 1 && !other.known.looks.canFind(114));
    }
}

unittest // The only mask goes to somebody else while its wearer has no line. In the village it leaves the body that waits there at once, and it is not there after coming
// back. In a match it is theirs no more, but it stays on the body until the match is over, and is not there in the village
{
    auto rules = new const ItemRules(itemRows);
    const mask = item("horned_mask");
    foreach (inMatch; [false, true])
    {
        auto yard = Yard.open(1);
        with (yard)
        {
            ItemDeal to(ulong account) { return ItemDeal(account, Taking.init, gift(rules, mask, 1, Reason.deed, mask.value)); }
            house.matches.characters.deal([to(1)]);
            run(0.3);
            assert(asks(UseItem(0, of("horned_mask"))) == ItemResult.done);
            if (inMatch)
            {
                one.send(SeekMatch(true, 1, 1));
                other.send(SeekMatch(true, 1, 1));
                run(1);
                assert(one.match.phase == MatchPhase.running);
            }
            const you = one.area.you;
            assert(other.looks[you] == [114]);
            one.link.close();
            house.run(0.5, &other);
            house.matches.characters.deal([ItemDeal(1, taking(rules, mask)), to(2)]);
            house.run(0.5, &other);
            const looks = inMatch ? [114u] : null;
            assert(other.looks[you] == looks && other.own.items.canFind!(row => row.item == mask.value));
            one = house.login(1);
            run(1);
            assert(other.looks[one.area.you] == looks && one.looks.get(one.area.you, null) == looks && !one.own.items.canFind!(row => row.item == mask.value));
            if (!inMatch)
                continue;
            const match = one.area.matchId;
            (cast(World) house.matches.stateOf(2)).unit(UnitId(other.area.you)).health = 1;
            one.send(CastSpell(1, spell("ice_lance"), other.area.you, 0));
            run(3);
            assert(one.match.phase == MatchPhase.over && one.area.matchId == match && !other.looks[you].length && !one.looks[you].length);
            foreach (_; 0 .. 12)
            {
                one.send(Ping(1, 0));                   // or the gate thinks that nobody is there
                other.send(Ping(1, 0));
                run(1);
            }
            assert(one.area.matchId != match && !one.looks.get(one.area.you, null).length && !other.looks.get(one.area.you, null).length);
        }
    }
}

unittest // The line goes in the moment in which a coat is put on. It is saved, so the body that waits wears it, and whoever comes back does
{
    auto yard = Yard.open;
    with (yard)
    {
        const you = one.area.you;
        one.send(UseItem(300, of("test_coat")));
        one.link.close();
        house.run(0.5, &other);
        one = house.login(1);
        run(1);
        const isWorn = one.own.items.canFind!(row => row.item == item("test_coat").value && row.spot.box == Box.worn);
        assert(other.looks.get(one.area.you, null) == (isWorn ? [103u] : null) && one.looks.get(one.area.you, null) == (isWorn ? [103u] : null));
    }
}

unittest // Another name for a set changes nothing in it. Numbers that no talent has never reach the database: they are empty sockets
{
    auto yard = Yard.open;
    with (yard)
    {
        assert(asks(UseItem(0, of("test_coat"))) == ItemResult.done && asks(SaveSet(0, 1, "Duel", item("test_coat").value)) == ItemResult.done);
        const pieces = one.sets.all[0].pieces.dup;
        assert(pieces.length == 1 && asks(UseItem(0, of("test_coat"))) == ItemResult.done && asks(UseItem(0, of("test_hood"))) == ItemResult.done);
        assert(asks(SaveSet(0, 1, "Festival", item("test_hood").value, null, null, true)) == ItemResult.done);
        assert(one.sets.all[0].name == "Festival" && one.sets.all[0].icon == item("test_hood").value && one.sets.all[0].pieces == pieces);
        assert(asks(SaveSet(0, 1, "Festival", 0)) == ItemResult.done && one.sets.all[0].pieces != pieces);
        assert(asks(SaveSet(0, 2, "Forged", 0, [5, uint.max, 1u << 31], [60_000, 5])) == ItemResult.done);
        assert(one.sets.all[1].inMatches == [5, 0, 0] && one.sets.all[1].onMissions == [0, 5]);
    }
}

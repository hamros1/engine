/// Records in PostgreSQL: the shared tests, lines that are cut, a second server, and a database that does not answer.
module engine.server.test.tables;

import core.sync.semaphore : Semaphore;
import engine.game.defs : ClassId, TalentId;
import engine.game.forging;
import engine.game.spiritdefs : Ground;
import engine.game.spirits : Worn;
import engine.game.itemdefs : ItemId;
import engine.game.looks : LookId;
import engine.game.talks : MissionId;
import engine.protocol.items : Box, Spot;
import core.time : MonoTime, msecs, seconds;
import engine.core.log : Log, LogLine, Severity;
import engine.server.characters;
import engine.server.characters.tables : Tables;
import engine.game.deeds : FormKey, FormRewardDef, Gives, MarkWareDef, RewardWhen;
import engine.server.test.deedrecords : asking, fought, piece;
import engine.server.test.bags : checkOwned;
import engine.server.test.ends : endOf, ratedEnd;
import engine.server.test.forging : checkForged;
import engine.server.test.records;
import engine.server.test.support : mage, rogue, savingRow;
import engine.protocol.social : Wish;
import engine.store;
import engine.store.testing : TestDatabase;
import std.algorithm : canFind, count, map;
import std.array : array;
import std.conv : text;

/// A database that starts with nothing in it.
package final class InTables : Shelf
{
    TestDatabase made;
    Tap tap;
    private Tables tables;
    private Semaphore rest;

    this(TestDatabase made)
    {
        this.made = made;
        rest = new Semaphore;
    }

    Tables open()
    {
        if (tables)
            assert(tables.close());
        return tables = new Tables(made.address, Log.init, tap);
    }

    void pass()
    {
        rest.wait(1.msecs);
    }

    void drop()
    {
        if (tables)
            tables.close();
        made.drop();
    }
}

package void withTables(scope void delegate(InTables) test)
{
    auto made = TestDatabase.made("..");
    if (!made)
        return;
    auto shelf = new InTables(made);
    scope (exit)
        shelf.drop();
    test(shelf);
}

unittest // The same as in memory
{
    InTables[] all;
    scope (exit)
        foreach (shelf; all)
            shelf.drop();
    withTables((InTables _) {
        checkRecords({
            all ~= new InTables(TestDatabase.made(".."));
            return all[$ - 1];
        });
        checkOwned({
            all ~= new InTables(TestDatabase.made(".."));
            return all[$ - 1];
        });
        checkForged({
            all ~= new InTables(TestDatabase.made(".."));
            return all[$ - 1];
        });
    });
}

unittest // The line is cut before each statement of each request, and once more when it is saved but the answer has not come. Everything is there once
{
    withTables((InTables shelf) {
        int serving;
        size_t seen, cutAt;
        bool afterCommit;
        size_t cuts;
        shelf.tap = (string sql, bool done) {
            if (!cutAt || done != afterCommit || afterCommit && sql != "commit")
                return;
            if (++seen < cutAt)
                return;
            cutAt = 0;
            cuts++;
            shelf.made.cut(serving);
            if (afterCommit)
                throw new StoreException(Trouble.lost, "the answer is lost");
        };
        // which process it is, from a second connection: the only other one in this database but for PostgreSQL's own
        auto other = new Database(shelf.made.address);
        scope (exit)
            other.close();
        void look()
        {
            serving = other.run("select pid from pg_stat_activity where datname = current_database() and pid <> pg_backend_pid() and backend_type = 'client backend'").get!int(0, 0);
        }
        auto asker = Asker(shelf);
        uint run = asker.run;
        const bo = asker.account(1, "Bo"), other_ = asker.account(2, "Olaf");
        asker.character(bo, mage);
        uint matches, names, missions;
        size_t[17] statements;
        uint fights, gifts, forged;
        foreach (kind; 0 .. 17)
            foreach (after; [false, true])
                foreach (at; 1 .. 100)
                {
                    if (kind == 0)
                        asker = Asker(shelf);       // a server asks for its number once
                    look();
                    seen = 0;
                    afterCommit = after;
                    cutAt = at;
                    const before = cuts;
                    final switch (kind)
                    {
                    case 0:
                        const next = asker.run;
                        assert(next > run);
                        run = next;
                        break;
                    case 1:
                        const name = text("Erna", ++names);
                        assert(asker.account(2 + names, name) == 2 + names);
                        assert(other.run("select 1 from players join characters using (account) where auth_account = $1 and name = $2", 2 + names, name).length == 1);
                        break;
                    case 2:
                        const class_ = at % 2 ? rogue : mage;
                        Request play = {kind: Request.Kind.play, account: bo, class_: class_};
                        assert(!asker.answer(play).fault.length);
                        assert(other.run("select class from characters where name = 'Bo'").get!uint(0, 0) == class_.value);
                        break;
                    case 3:
                        const answer = asker.ended(ratedEnd(run, ++matches, [bo, other_], 0));
                        assert(answer.ratings.length == 2 && answer.ratings[0].played == matches && answer.ratings[0].won == matches && answer.ratings[1].won == 0);
                        assert(other.run("select 1 from match_players where rating_after is not null").length == 2 * matches);
                        assert(answer.played.length == 2 && answer.played[0] == matches);
                        assert(answer.result == (after && cuts > before ? Result.already : Result.done));
                        break;
                    case 4:
                        assert(asker.look(bo).played == matches);
                        break;
                    case 5:                 // friends and not, in turn. The second time it is so already
                        const asks = other.run("select 1 from relations").length == 0;
                        Request wish = {kind: Request.Kind.relate, account: bo, wish: asks ? Wish.ask : Wish.part, name: "Olaf"};
                        assert(!asker.answer(wish).fault.length);
                        assert(other.run("select 1 from relations").length == (asks ? 1 : 0));
                        break;
                    case 6:
                        Request won = {kind: Request.Kind.missionWon, end: endOf(run, 1000 + ++missions, [bo, other_]), mission: MissionId(missions)};
                        assert(asker.answer(won).isNew == [true, true]);
                        assert(other.run("select 1 from missions_done").length == 2 * missions);
                        break;
                    case 7:                 // the whole choice each time, and nothing of the one before
                        Request keep = {kind: Request.Kind.keep, account: bo, kept: [TalentId(at), TalentId(1000 + at)], worn: [Worn(ClassId(1), Ground.missions, [TalentId(at)])]};
                        assert(!asker.answer(keep).fault.length);
                        const rows = other.run("select talent from talents_kept order by talent");
                        assert(rows.length == 2 && rows.get!uint(0, 0) == at && rows.get!uint(1, 0) == 1000 + at);
                        const whole = other.run("select talent from choices_kept");
                        assert(whole.length == 1 && whole.get!uint(0, 0) == at);
                        break;
                    case 8:                 // one more of a kind each time, and never two
                        Request gift = {kind: Request.Kind.items, account: bo};
                        gift.change = ItemChange(Reason.first, ++gifts, [ItemLine(Item.init, Item(0, ItemId(12), 5, Spot(Box.waiting)))], [LookId(gifts)]);
                        const mine = asker.answer(gift);
                        assert(!mine.fault.length && mine.goods[0].goods.items.length == gifts && mine.goods[0].goods.looks.length == gifts);
                        assert(mine.result == (after && cuts > before ? Result.already : Result.done));
                        assert(other.run("select count(*), sum(count_after) from item_lines join item_transactions on transaction = id").get!uint(0, 1) == 5 * gifts);
                        break;
                    case 9:
                        Request set = {kind: Request.Kind.set, account: bo, set: EquipmentSet(1, text("Set ", at), ItemId.init, [EquipmentSet.Piece(0, 1, LookId.init)], mage, null, [7])};
                        const kept = asker.answer(set);
                        assert(!kept.fault.length && kept.goods[0].goods.sets == [set.set]);
                        break;
                    case 10:                // the only one of its kind goes from Olaf to Bo: never two have it, and never nobody
                        ItemDeal gives(ulong account)
                        {
                            return ItemDeal(account, Taking.init, ItemChange(Reason.deed, 16, [ItemLine(Item.init, Item(0, ItemId(16), 1, Spot(Box.waiting)))]));
                        }
                        Request over = {kind: Request.Kind.deal, deals: [ItemDeal(other_, Taking(ItemId(16), LookId(114))), gives(bo)]};
                        Request back = {kind: Request.Kind.deal, deals: [ItemDeal(bo, Taking(ItemId(16), LookId(114))), gives(other_)]};
                        cutAt = 0;
                        assert(!asker.answer(back).fault.length);
                        look();
                        seen = 0;
                        cutAt = at;
                        const done = asker.answer(over);
                        assert(!done.fault.length && done.goods.length == 2);
                        const holder = other.run("select name from items join characters using (account) where item = 16");
                        assert(holder.length == 1 && holder.get(0, 0) == "Bo");
                        break;
                    case 11:                 // both win a form that nobody had won
                        const answer = asker.answer(asking(0, fought(RunArea(run, 5000 + ++fights), [FightPart(bo, 4), FightPart(other_, 4)], 1000, true, FormKey(MissionId(100 + fights), 3)))).deed;
                        assert(answer.fought.length == 2 && answer.fought[0].isFirst && answer.fought[0].gain.marks == 6 && answer.fought == [answer.fought[0], answer.fought[0]]);
                        assert(other.run("select 1 from first_wins").length == fights && other.run("select 1 from form_fights").length == 2 * fights);
                        break;
                    case 12:                // the piece of the fastest goes from Olaf to Bo, always a second faster. Both tables say so
                        Answer faster(ulong who)
                        {
                            fights++;
                            return asker.answer(asking(0, fought(RunArea(run, 5000 + fights), [FightPart(who, 4, [80])], 1_000_000 - 1000 * fights)));
                        }
                        cutAt = 0;
                        assert(faster(other_).deed.fought[0].isBest);
                        look();
                        seen = 0;
                        cutAt = at;
                        const answer = faster(bo);
                        assert(!answer.fault.length && answer.deed.fought[0].isBest && answer.deed.records[0].holder == bo && answer.goods.length == 2);
                        foreach (table; ["deed_items", "items"])
                        {
                            const owner = other.run("select auth_account from " ~ table ~ " join players using (account) where item = 5");
                            assert(owner.length == 1 && owner.get!ulong(0, 0) == bo, table);
                        }
                        break;
                    case 13:                // one mark each time
                        const had = other.run("select marks from deed_marks join players using (account) where auth_account = $1 and mission = 2", bo).get!uint(0, 0);
                        DeedRequest buy = {kind: DeedRequest.Kind.buy, ware: MarkWareDef(1, typeof(MarkWareDef.person)(2), MissionId(2), 3, 1, 100 + ++fights), gifts: [piece(100 + fights)]};
                        assert(asker.answer(asking(bo, buy)).deed.bought == Bought.done);
                        assert(other.run("select 1 from items where item = $1::integer", 100 + fights).length == 1);
                        assert(other.run("select marks from deed_marks join players using (account) where auth_account = $1 and mission = 2", bo).get!uint(0, 0) == had - 1);
                        break;
                    case 14:
                        DeedRequest wear = {kind: DeedRequest.Kind.wear, worn: WornDeeds(at, 3000 + at, 1000 + at, 2000 + at)};
                        assert(asker.answer(asking(bo, wear)).deed.books[0].book.worn == wear.worn);
                        break;
                    case 15:                // a title and a piece that came into the rows after the win
                        fights++;
                        const later = FormKey(MissionId(2), 3);
                        DeedRequest owed = {kind: DeedRequest.Kind.owed, gifts: [piece(10_000 + fights)], owed: [FormRewardDef(1, later.mission, later.form, RewardWhen.won, Gives.title, 10_000 + fights),
                            FormRewardDef(2, later.mission, later.form, RewardWhen.won, Gives.item, 10_000 + fights)]};
                        assert(!asker.answer(asking(bo, owed)).fault.length);
                        foreach (table; ["titles_known where title", "deed_items where item", "items where item"])
                            assert(other.run("select 1 from " ~ table ~ " = $1::integer", 10_000 + fights).length == 1, table);
                        break;
                    case 16:                // Olaf forges one for Bo: never two, and never one of which nobody knows who made it
                        Request forge = {kind: Request.Kind.items, account: bo};
                        const design = Design(ShapeId(1), MaterialId(1), ColourId(1), ColourId(2), SignId(3), text("Coat ", at));
                        forge.change = ItemChange(Reason.forged, 17, [ItemLine(Item.init, Item(0, ItemId(17), 1, Spot(Box.waiting), LookId.init, Story.init, Forged(design, other_, "Olaf")))]);
                        const made = asker.answer(forge);
                        assert(!made.fault.length && made.goods[0].goods.items[$ - 1].made == Forged(design, other_, "Olaf"));
                        assert(other.run("select 1 from forged").length == ++forged && other.run("select 1 from items where item = 17").length == forged);
                        break;
                    }
                    cutAt = 0;
                    if (cuts == before)
                        break;              // it has no more statements than that
                    if (!after)
                        statements[kind]++;
                }
        // begin, commit and what is between: the number of the run. A new name: the run, whom they have, two rows, and what they have now.
        // To play: the run and one row. The end: the run and the match, for each of the two the receipt, their place in it, their count, the rating
        // read, the place and the rating written, and what they have now. To look: the run, the character, the others and the ratings. A wish: the run, both
        // characters, how many there are, one bond each way and the row that changes. What they have is the character, what it chose (2), the missions, five times deeds and its levels. A mission: the run, and
        // for each of the two who they are, the row, and whether it is this one's.
        // A choice: the run, who they are, the old one out, and a row for each of the two talents. What they own is four more: items, looks, what came once, and sets.
        // A gift: the run, who they are, the receipt, the item, its line, a look, and once more who they are with the four. A set: the run, who they are, the old one out, the set, one piece,
        // one talent, and the four, with two more since there is a set. A piece goes to somebody else: the run; who had it, whether it was done, their four, the receipt, the item, its line;
        // who gets it, the receipt, the item, its line; and who each of them is and what they have, which is four and six. The look that is gone with it: what they know, what their sets show, and the piece in them
        // The whole choice of spirits goes with the kept talents: the old one out, and one row. Whoever is told who they are is told that too, which is one more
        // Deeds of somebody are five: forms with marks, titles, vows, pieces, what they show. The records are two. A fight of two: who they are (2), the receipt and the deeds of both (12), who is
        // first (3), and for each a form, marks, the mission asked and written, the receipt, its pieces and vows (14), then the deeds of both and the records (12). Alone and faster than somebody else: who (1), receipt
        // and deeds (6), first (1), form, marks, mission twice and vow (5), the title and the piece of a win once more, which they have (2), the fastest (3), who that was, their piece, one's own, receipt, pieces and vows (6), deeds of both and records (12);
        // then the piece itself as above, without asking again who has it: 12 to take it and its look, 5 to give both and 12 for what both have now.
        // Forged: the run, who they are, the receipt, the item, how it was forged, its line, and once more who they are with the six
        // To buy: who, whether it was bought, the deeds, the marks, the piece, deeds and records, and 4 to give it and 7 for what they have. To wear: who, the row and the deeds.
        // What the rows owe: who, the deeds, a title, whether the piece was given, the piece, deeds and records, and 11 as when it is bought
        assert(statements == [3, 20, 4, 18, 19, 9, 9, 9, 13, 14, 31, 46, 68, 30, 10, 30, 15], text(statements));
        assert(other.run("select matches_played from characters where name = 'Bo'").get!uint(0, 0) == matches);
        assert(other.run("select count(*) from receipts join characters using (account) where name = 'Bo'").get!uint(0, 0) == matches);
        assert(other.run("select count(*) from players").get!uint(0, 0) == other.run("select count(*) from characters").get!uint(0, 0));
        assert(other.run("select count(*) from players").get!uint(0, 0) == names + 2);
    });
}

package StoreException thrown(scope void delegate() what)
{
    try
        what();
    catch (StoreException problem)
        return problem;
    assert(0, "nothing was thrown");
}

unittest // A second server says so and does not start. When the first has lost its line and another has begun, the first is refused
{
    withTables((InTables shelf) {
        auto asker = Asker(shelf);
        const run = asker.run, erna = asker.account(1, "Erna");
        const problem = thrown({ new Tables(shelf.made.address, Log.init); });
        assert(problem.trouble == Trouble.over && problem.msg == "another server is running on this database");
        assert(asker.character(erna, mage).name == "Erna");

        auto second = takenOver(shelf);
        scope (exit)
            second.close();
        second.ask(Request(Request.Kind.run, 1));
        Answer answer;
        while (!second.next(answer))
            shelf.pass();
        assert(answer.run > run);
        assert(thrown({ asker.ended(endOf(run, 1, [erna])); }).msg == "another server has taken this database over");

        // and the first one is refused also when nobody is there any more
        assert(second.close());
        auto late = new Database(shelf.made.address);
        assert(!late.run("select 1 from receipts").length);
        late.close();
    });
}

/// The process that serves whoever has the lock of a server, or 0.
private int servingOf(InTables shelf)
{
    auto other = new Database(shelf.made.address);
    scope (exit)
        other.close();
    const rows = other.run("select pid from pg_locks where locktype = 'advisory' and granted and database = (select oid from pg_database where datname = current_database())");
    return rows.length ? rows.get!int(0, 0) : 0;
}

/// A second server that was faster than the first when the connection of that was cut.
package Tables takenOver(InTables shelf)
{
    foreach (_; 0 .. 100)
    {
        if (const serving = servingOf(shelf))
            shelf.made.cut(serving);
        try
            return new Tables(shelf.made.address, Log.init);
        catch (StoreException problem)          // the first has just looked, and has the lock again
            assert(problem.trouble == Trouble.over);
    }
    assert(0, "the first one was always faster");
}

unittest // Nobody asks anything. The first server loses its connection and has the lock again within 5 s. Then a second is faster, and the first says so by itself
{
    withTables((InTables shelf) {
        auto first = shelf.open;
        const before = servingOf(shelf);
        shelf.made.cut(before);
        const from = MonoTime.currTime;
        int after;
        while (!after)
        {
            after = servingOf(shelf);
            shelf.pass();
            assert(MonoTime.currTime - from < 5.seconds);
        }
        assert(after != before);
        assert(thrown({ new Tables(shelf.made.address, Log.init); }).trouble == Trouble.over);

        // it knows by the number of the start
        Answer answer;
        void begin(Tables tables)
        {
            tables.ask(Request(Request.Kind.run, 1));
            while (!tables.next(answer))
                shelf.pass();
        }
        begin(first);
        auto second = takenOver(shelf);
        scope (exit)
            second.close();
        begin(second);
        assert(thrown({
            foreach (_; 0 .. 5000)
            {
                assert(!first.next(answer));
                shelf.pass();
            }
        }).trouble == Trouble.over);
    });
}

unittest // Somebody else has a lock on the tables for 3 s. PostgreSQL ends the wait for it after 2, the change is tried again, and then everything is saved once
{
    withTables((InTables shelf) {
        auto characters = new Characters(shelf.open, 80, savingRow);
        auto other = new Database(shelf.made.address);
        scope (exit)
            other.close();
        const start = MonoTime.currTime;
        double now() { return (MonoTime.currTime - start).total!"usecs" / 1e6; }
        enum erna = 77UL;
        characters.load(erna);
        while (characters.step(now) != [erna])
            shelf.pass();
        characters.create(erna, "Erna", mage);
        while (!characters.of(erna).number)
        {
            shelf.pass();
            characters.step(now);
        }

        other.run("begin");
        other.run("lock table characters in access exclusive mode");
        const from = now;
        uint area;
        while (now - from < 3)
        {
            characters.step(now);
            if (area < 100)
                characters.ended(endOf(characters.run, ++area, [erna]));
            shelf.pass();
        }
        assert(characters.storage == Storage.slow && characters.played(erna) == 0);
        other.run("rollback");
        while (!characters.open.empty)
        {
            characters.step(now);
            shelf.pass();
            assert(now - from < 20);
        }
        assert(area == 100 && characters.played(erna) == 100 && characters.storage == Storage.well);
    });
}

unittest // What the database refuses is a fault of ours: it stands in the log in full, whoever waits for it is told, and those behind it go on
{
    withTables((InTables shelf) {
        LogLine[] lines;
        auto characters = new Characters(shelf.open, 80, savingRow, Log((const LogLine line) { lines ~= line; }, "server"));
        while (!characters.run)
        {
            characters.step(0);
            shelf.pass();
        }
        characters.ended(endOf(characters.run, 1, [99]));
        characters.load(1);
        while (characters.step(0) != [1UL])
            shelf.pass();
        assert(lines.length == 1 && lines[0].severity == Severity.error && lines[0].message.canFind("a match played by the accounts [99]")
            && lines[0].message.canFind("account 99 has no character"), text(lines));

        // whoever waits: a name that PostgreSQL cannot keep. The rules for names never let it come so far
        foreach (round; 1 .. 3)
        {
            characters.step(0);
            characters.create(1, "Er\0na", mage);
            while (characters.turnedAway != [1UL])
            {
                assert(!characters.made.length);
                characters.step(0);
                shelf.pass();
            }
            assert(characters.open.empty && lines.length == 1 + round && !characters.of(1).number);
        }
    });
}

unittest // The step to one row for each win, on a database from before it with two missions done: both are kept with their receipts, and the next win is a second row
{
    import engine.game.talks : MissionDone;
    import engine.server.characters.tables : schema;

    withTables((InTables shelf) {
        {
            auto before = new Database(shelf.made.address);
            scope (exit)
                before.close();
            bringUp(before, schema[0 .. 7]);
            before.run("insert into server_runs default values");
            before.run("insert into players (auth_account) values (700)");
            before.run("insert into missions_done (account, mission, run, area, at) select account, 2, 1, 5, now() - interval '2 days' from players");
            before.run("insert into missions_done (account, mission, run, area, at) select account, 1, 1, 8, now() - interval '1 day' from players");
        }
        auto asker = Asker(shelf);
        const run = asker.run;
        assert(asker.answer(named(700, "Erna")).made == Made.done);
        assert(asker.look(700).done == [MissionDone(MissionId(2), 1), MissionDone(MissionId(1), 1)], text(asker.look(700)));
        Request again = {kind: Request.Kind.missionWon, end: endOf(run, 5, [700]), mission: MissionId(2)};
        const won = asker.answer(again);
        assert(won.isNew == [false] && won.times == [2]);
        assert(asker.look(700).done == [MissionDone(MissionId(2), 2), MissionDone(MissionId(1), 1)]);
    });
}

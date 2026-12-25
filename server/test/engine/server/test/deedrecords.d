/// What every kind of Records keeps of deeds. All numbers are worked out by hand.
module engine.server.test.deedrecords;

import engine.game.deeds;
import engine.game.itemdefs : ItemId;
import engine.game.looks : LookId;
import engine.game.talks : MissionDone, MissionId;
import engine.protocol.items : Box, Spot;
import engine.server.characters;
import engine.server.test.records : Asker, Shelf;
import std.algorithm : canFind, map;
import std.array : array;

package enum last = FormKey(MissionId(2), 3);

/// Title 1 for winning, in gold for the vow, piece 7 for winning and piece 5 for the fastest.
package immutable FormRewardDef[] rewards = [
    FormRewardDef(1, last.mission, last.form, RewardWhen.won, Gives.title, 1), FormRewardDef(2, last.mission, last.form, RewardWhen.vow, Gives.golden, 1),
    FormRewardDef(3, last.mission, last.form, RewardWhen.won, Gives.item, 7), FormRewardDef(4, last.mission, last.form, RewardWhen.fastest, Gives.item, 5)];

/// One of a kind for somebody, as it is given for a deed.
package ItemChange piece(uint kind)
{
    return ItemChange(Reason.deed, kind, [ItemLine(Item.init, Item(0, ItemId(kind), 1, Spot(Box.waiting)))], kind == 5 ? [LookId(55)] : null);
}

/// The kinds, in the order in which they were given.
package const(uint)[] kindsOf(const Goods goods)
{
    return goods.items.map!(one => one.type.value).array;
}

/// A fight for four phases, in 100 s if it is not said otherwise.
package DeedRequest fought(RunArea area, const FightPart[] parts, uint ms = 100_000, bool isWon = true, FormKey key = last)
{
    DeedRequest deed = {kind: DeedRequest.Kind.fight, fight: Fight(area, FormFight(key, isWon, ms, cast(ubyte) parts.length), parts, rewards), gifts: [piece(5), piece(7)], takes: [Taking(ItemId(5), LookId(55))]};
    return deed;
}

package Request asking(ulong account, DeedRequest deed)
{
    Request request = {kind: Request.Kind.deeds, account: account, deed: deed};
    return request;
}

void checkDeeds(Shelf delegate() made)
{
    // Two win who had never won it: 4 marks for the phases and 2 for helping each. They are the first, and one of them has the title in gold. Told again nothing is added
    {
        auto shelf = made();
        auto asker = Asker(shelf);
        const run = asker.run;
        const erna = asker.account(700, "Erna"), bo = asker.account(9, "Bo");
        const both = fought(RunArea(run, 5), [FightPart(erna, 4, [80]), FightPart(bo, 4)]);
        const first = asker.answer(asking(0, both));
        assert(!first.fault.length && first.deed.fought == [Fought(FormGain(true, true, false, 6, 2), false, true, true, [7], [80], 0, 1), Fought(FormGain(true, false, false, 6, 2), false, true, true, [7], null, 0, 1)]);
        const hers = DeedBook([FormStanding(last, true, true, 0, 1, 6)], [TitleKnown(1, last, 1, [VowKnown(80, 1)])], [7]), his = DeedBook([FormStanding(last, true, false, 0, 1, 6)], [TitleKnown(1, last, 1)], [7]);
        assert(first.deed.books == [BookOf(erna, hers), BookOf(bo, his)] && first.deed.records == [FormRecord(last, ["Bo", "Erna"])]);
        assert(asker.answer(asking(0, both)).deed == first.deed);
        asker = Asker(shelf);
        assert(asker.run > run && asker.answer(asking(0, both)).deed == first.deed);
        assert(asker.look(erna).deeds == hers && asker.look(bo).deeds == his && asker.look(bo).done == [MissionDone(last.mission, 1)]);

        // The same area of another start is another fight: 6 + 4, and nobody helps anybody
        const again = asker.answer(asking(0, fought(RunArea(run + 1, 5), [FightPart(erna, 4), FightPart(bo, 4, [81])]))).deed;
        assert(again.fought == [Fought(FormGain(false, false, false, 4), false, false, false, null, null, 0, 2), Fought(FormGain(false, true, false, 4), false, false, false, null, [81], 0, 2)]);
        assert(asker.look(bo).deeds == DeedBook([FormStanding(last, true, true, 0, 1, 10)], [TitleKnown(1, last, 1, [VowKnown(81, 1)])], [7]) && asker.look(erna).deeds.titles == hers.titles);

        // Alone with both vows. One of them is new, and it is golden already
        const alone = asker.answer(asking(0, fought(RunArea(run + 1, 6), [FightPart(erna, 4, [80, 81])]))).deed;
        assert(!alone.fought[0].gain.isGolden && alone.fought[0].vows == [81] && alone.books[0].book.titles == [TitleKnown(1, last, 1, [VowKnown(80, 1), VowKnown(81, 0)])]);
        assert(asker.answer(asking(0, fought(RunArea(run + 1, 6), [FightPart(erna, 4, [80, 81])]))).deed == alone);
        assert(asker.answer(asking(0, DeedRequest(DeedRequest.Kind.census))).deed.census == Census(2, [FormCount(last, 2, 2)], [ThingCount(1, 2)], [ThingCount(1, 2)], [ThingCount(5, 1), ThingCount(7, 2)]));
    }

    // Lost after two phases: two marks, and the mission is not done. Whoever goes home first is counted by themselves, and not again with the others
    {
        auto asker = Asker(made());
        const run = asker.run, erna = asker.account(1, "Erna"), bo = asker.account(2, "Bo");
        assert(asker.answer(asking(0, fought(RunArea(run, 1), [FightPart(erna, 2, [80])], 0, false))).deed.fought == [Fought(FormGain(false, false, false, 2))]);
        assert(asker.look(erna).deeds == DeedBook([FormStanding(last, false, false, 0, 0, 2)]) && !asker.look(erna).done.length);
        const rest = asker.answer(asking(0, fought(RunArea(run, 1), [FightPart(bo, 4), FightPart(erna, 4)]))).deed;
        assert(rest.fought[0].gain.isNew && rest.fought[0].isFirst && rest.fought[1] == Fought(FormGain(false, false, false, 2)));
        assert(rest.records == [FormRecord(last, ["Bo"])] && asker.look(erna).deeds.forms[0].marks == 2);
    }

    // The one piece of the fastest goes from hand to hand: 300 s, 250 s, the same 250 s, which is not faster, and 240 s of whoever has it already
    {
        auto asker = Asker(made());
        const run = asker.run, erna = asker.account(1, "Erna"), bo = asker.account(2, "Bo");
        DeedAnswer alone(uint area, ulong account, uint ms) { return asker.answer(asking(0, fought(RunArea(run, area), [FightPart(account, 4)], ms))).deed; }
        auto answer = alone(1, erna, 300_000);
        assert(answer.fought == [Fought(FormGain(true, false, true, 4), true, true, true, [5, 7], null, 0, 1)] && answer.records == [FormRecord(last, ["Erna"], erna, "Erna", 300_000)]);
        answer = alone(2, bo, 250_000);
        assert(answer.fought[0].isBest && !answer.fought[0].isFirst && answer.fought[0].items == [5, 7] && answer.books[1].account == erna && answer.books[1].book.items == [7]);
        assert(answer.fought[0].loser == erna && alone(2, bo, 250_000).tupleof[0 .. 2] == answer.tupleof[0 .. 2]);      // told again it says so again, also about whoever lost it
        assert(asker.look(erna).deeds.items == [7] && asker.look(bo).deeds.items == [5, 7]);
        answer = alone(3, erna, 250_000);
        assert(answer.fought[0].gain.isBetter && !answer.fought[0].isBest && answer.records == [FormRecord(last, ["Erna"], bo, "Bo", 250_000)]);
        answer = alone(4, bo, 240_000);
        assert(answer.fought[0].isBest && answer.fought[0].items == null && answer.books.length == 1 && answer.records[0].holderMs == 240_000 && asker.look(bo).deeds.items == [5, 7]);
        assert(asker.look(erna).deeds.forms == [FormStanding(last, true, false, 250_000, 0, 8)]);
        // both have won it, one of them has the piece
        assert(asker.answer(asking(0, DeedRequest(DeedRequest.Kind.census))).deed.census == Census(2, [FormCount(last, 2, 0)], [ThingCount(1, 2)], null, [ThingCount(5, 1), ThingCount(7, 2)]));
    }

    // The pieces themselves. Three win one fight, and each has one of their own; told again in another request nobody has two
    {
        auto asker = Asker(made());
        const run = asker.run;
        const ulong[] all = [asker.account(1, "Erna"), asker.account(2, "Bo"), asker.account(3, "Ulla")];
        const three = fought(RunArea(run, 1), all.map!(one => FightPart(one, 4)).array);
        ulong[] numbers;
        foreach (time; 0 .. 2)
        {
            const answer = asker.answer(asking(0, three));
            assert(answer.goods.map!(one => one.account).array == all);
            foreach (one; all)
                assert(kindsOf(asker.look(one).goods) == [7]);
            foreach (ref one; answer.goods)
                if (!numbers.canFind(one.goods.items[0].id))
                    numbers ~= one.goods.items[0].id;
            assert(numbers.length == 3);
        }

        // Alone Erna is the fastest: the second kind. Bo is faster, and it is his and not hers. Asked again after a lost answer both hear the same
        assert(kindsOf(asker.answer(asking(0, fought(RunArea(run, 2), [FightPart(all[0], 4)], 300_000))).goods[0].goods) == [7, 5]);
        foreach (time; 0 .. 2)
        {
            const answer = asker.answer(asking(0, fought(RunArea(run, 3), [FightPart(all[1], 4)], 250_000)));
            asker.last--;
            assert(answer.goods.length == 2);
            foreach (ref one; answer.goods)
            {
                const isHis = one.account == all[1];        // and its look goes with it
                assert(kindsOf(one.goods) == (isHis ? [7, 5] : [7]) && one.goods.looks == (isHis ? [LookId(55)] : null));
            }
        }
        asker.last++;

        // Somebody new gets both at once, and so does Erna when she wins it back
        const nobody = asker.account(4, "Olaf");
        assert(kindsOf(asker.answer(asking(0, fought(RunArea(run, 4), [FightPart(nobody, 4)], 200_000))).goods[0].goods) == [7, 5]);
        assert(kindsOf(asker.look(all[1]).goods) == [7]);
        asker.answer(asking(0, fought(RunArea(run, 5), [FightPart(all[0], 4)], 100_000)));
        assert(kindsOf(asker.look(all[0]).goods) == [7, 5] && kindsOf(asker.look(nobody).goods) == [7]);

        // A piece that nobody has described is refused, and nothing of the deed is there
        auto wrong = fought(RunArea(run, 6), [FightPart(all[2], 4)], 50_000);
        wrong.gifts = [piece(7)];
        const book = asker.look(all[2]).deeds;
        assert(asker.answer(asking(0, wrong)).fault.length && asker.look(all[2]).deeds == book);
    }

    // Marks: 4 for a win alone. A piece for 5 is too much, one for 3 leaves 1. Asked twice it is paid once, and what one has nobody sells again
    {
        auto asker = Asker(made());
        const run = asker.run, erna = asker.account(1, "Erna");
        asker.answer(asking(0, fought(RunArea(run, 1), [FightPart(erna, 4)])));
        Answer buys(ushort price, uint item)
        {
            DeedRequest deed = {kind: DeedRequest.Kind.buy, ware: MarkWareDef(1, typeof(MarkWareDef.person)(2), last.mission, last.form, price, item), gifts: [piece(item)]};
            return asker.answer(asking(erna, deed));
        }
        uint marks() { return asker.look(erna).deeds.forms[0].marks; }
        assert(buys(5, 20).deed.bought == Bought.tooFewMarks && marks == 4);
        assert(buys(3, 20).deed.bought == Bought.done);
        asker.last--;
        assert(buys(3, 20).deed.bought == Bought.done && marks == 1 && asker.look(erna).deeds.items == [5, 7, 20] && kindsOf(asker.look(erna).goods) == [7, 5, 20]);
        assert(buys(1, 20).deed.bought == Bought.alreadyTheirs && buys(1, 7).deed.bought == Bought.alreadyTheirs && marks == 1);
    }

    // What one shows is kept. Nobody without a character has deeds, and then nothing is written for those with them either
    {
        auto shelf = made();
        auto asker = Asker(shelf);
        const run = asker.run, erna = asker.account(1, "Erna");
        DeedRequest wear = {kind: DeedRequest.Kind.wear, worn: WornDeeds(1, 80, 2, 3)};
        assert(!asker.answer(asking(erna, wear)).fault.length);
        wear.worn = WornDeeds(0, 0, 2, 0);
        assert(asker.answer(asking(erna, wear)).deed.books == [BookOf(erna, DeedBook(null, null, null, WornDeeds(0, 0, 2, 0)))]);
        assert(asker.answer(asking(77, wear)).fault.length && asker.answer(asking(0, fought(RunArea(run, 1), [FightPart(erna, 4), FightPart(77, 4)]))).fault.length);
        assert(Asker(shelf).look(erna).deeds == DeedBook(null, null, null, WornDeeds(0, 0, 2, 0)));
    }

    // Two win while the form gives only the piece of the fastest. Then it gives a title and piece 7 too: whoever wins again has them, as of the first win, and is not refused for a vow
    {
        auto asker = Asker(made());
        const run = asker.run, erna = asker.account(1, "Erna"), bo = asker.account(2, "Bo");
        auto poor = fought(RunArea(run, 1), [FightPart(erna, 4), FightPart(bo, 4)]);
        poor.fight.rewards = rewards[3 .. 4];
        assert(asker.answer(asking(0, poor)).deed.books[0].book.titles == null);
        const again = asker.answer(asking(0, fought(RunArea(run, 2), [FightPart(erna, 4, [80])])));
        assert(!again.fault.length, again.fault);
        assert(again.deed.books == [BookOf(erna, DeedBook([FormStanding(last, true, true, 100_000, 1, 10)], [TitleKnown(1, last, 1, [VowKnown(80, 0)])], [5, 7]))]);
        assert(!again.deed.fought[0].gain.isNew && kindsOf(asker.look(erna).goods) == [7, 5] && asker.look(bo).deeds.items == null);

        // Or as soon as they come: what the rows owe them, once. Then there is a second title, also in gold, and a piece for the fastest, who is Erna
        Answer owes(ulong whom, const FormRewardDef[] rows)
        {
            DeedRequest deed = {kind: DeedRequest.Kind.owed, owed: rows, gifts: [piece(5), piece(7), piece(20)]};
            return asker.answer(asking(whom, deed));
        }
        foreach (time; 0 .. 3)
        {
            assert(owes(bo, rewards).goods.length == (time < 2));
            if (!time)
            {
                asker.last--;                   // the same request again, after a lost answer
                continue;
            }
            assert(asker.look(bo).deeds == DeedBook([FormStanding(last, true, false, 0, 1, 6)], [TitleKnown(1, last, 1)], [7]) && kindsOf(asker.look(bo).goods) == [7]);
        }
        const more = [FormRewardDef(5, last.mission, last.form, RewardWhen.won, Gives.title, 2), FormRewardDef(6, last.mission, last.form, RewardWhen.vow, Gives.golden, 2),
            FormRewardDef(7, last.mission, last.form, RewardWhen.fastest, Gives.item, 20)];
        foreach (whom; [erna, bo])
            assert(!owes(whom, more).fault.length);
        assert(asker.look(erna).deeds.titles == [TitleKnown(1, last, 1, [VowKnown(80, 0)]), TitleKnown(2, last, 1, [VowKnown(80, 0)])] && asker.look(erna).deeds.items == [5, 7, 20]);
        assert(asker.look(bo).deeds.titles == [TitleKnown(1, last, 1), TitleKnown(2, last, 1)] && asker.look(bo).deeds.items == [7]);
    }
}

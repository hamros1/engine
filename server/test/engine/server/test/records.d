/// What every kind of Records has to do. The same tests for all of them.
module engine.server.test.records;

import engine.game.defs : ClassId, TalentId;
import engine.game.talks : MissionDone, MissionId;
import engine.protocol.social : SocialResult, Wish;
import engine.server.characters;
import engine.server.characters.memory : Memory;
import engine.server.test.deedrecords : checkDeeds;
import engine.server.test.ends : endOf, ratedEnd;
import engine.server.test.support : mage, ratingRow, rogue;
import std.conv : text;

/// What is kept, empty at first.
interface Shelf
{
    /// As when the server starts. What was opened before is not used any more.
    Records open();

    /// The time of a step goes by.
    void pass();
}

/// One start of a server that only asks.
package struct Asker
{
    Shelf shelf;
    Records records;
    ulong last;

    this(Shelf shelf)
    {
        this.shelf = shelf;
        records = shelf.open;
    }

    ulong ask(Request request)
    {
        request.number = ++last;
        records.ask(request);
        return last;
    }

    /// All answers until this one has come. They come in the order of the requests, and not one of them in the step of its question.
    Answer[] until(ulong number)
    {
        Answer[] all;
        foreach (_; 0 .. 10_000)
        {
            Answer answer;
            while (records.next(answer))
            {
                assert(!all.length || answer.request.number == all[$ - 1].request.number + 1);
                all ~= answer;
            }
            if (all.length && all[$ - 1].request.number >= number)
                return all;
            shelf.pass();
        }
        assert(0, "no answer");
    }

    Answer answer(Request request)
    {
        const number = ask(request);
        auto all = until(number);
        assert(all[$ - 1].request.number == number);
        return all[$ - 1];
    }

    uint run()
    {
        return answer(Request(Request.Kind.run)).run;
    }

    /// The number of the account, which has this character from now on.
    ulong account(ulong number, string name)
    {
        assert(answer(named(number, name)).made == Made.done);
        return number;
    }

    Character look(ulong account)
    {
        return answer(looking(account)).character;
    }

    Character character(ulong account, ClassId class_)
    {
        Request request = {kind: Request.Kind.play, account: account, class_: class_};
        assert(!answer(request).fault.length);
        return look(account);
    }

    Answer ended(AreaEnd end)
    {
        Request request = {kind: Request.Kind.matchEnded, end: end, rules: ratingRow};
        return answer(request);
    }
}

package Request named(ulong account, string name)
{
    Request request = {kind: Request.Kind.create, account: account, name: name, class_: mage};
    return request;
}

private Request looking(ulong account)
{
    Request request = {kind: Request.Kind.look, account: account};
    return request;
}

/// Each test gets a shelf of its own.
void checkRecords(Shelf delegate() made)
{
    // no two starts have the same run, and later ones have higher ones
    {
        auto shelf = made();
        uint last;
        foreach (_; 0 .. 3)
        {
            const run = Asker(shelf).run;
            assert(run > last);
            last = run;
        }
    }

    // One character for an account and one account for a name, however it is written, also after the next start. A number of an account is what auth says
    {
        auto shelf = made();
        auto asker = Asker(shelf);
        assert(asker.look(700) == Character.init);
        const erna = asker.account(700, "Erna"), bo = asker.account(9, "Bo");
        const first = asker.look(erna), other = asker.look(bo);
        assert(first == Character("Erna", mage, 0, first.number, 0) && first.number && other.number && other.number != first.number);
        assert(asker.character(erna, rogue) == Character("Erna", rogue, 0, first.number, 0));
        auto next = Asker(shelf);
        assert(next.look(erna) == Character("Erna", rogue, 0, first.number, 0) && next.look(bo) == other);
        assert(next.answer(named(8, "ERNA")).made == Made.nameTaken && next.look(8) == Character.init);
        assert(next.answer(named(erna, "Else")).made == Made.hasOne && next.look(erna).name == "Erna");
        assert(next.answer(named(erna, "Erna")).made == Made.done);                 // asked twice
        assert(next.account(8, "Else") == 8 && next.look(8).name == "Else");        // the name was not kept from anybody
    }

    // Friends have to want it both, and it is there after the next start, from both sides. Ignoring ends it, and is nobody else's
    {
        auto shelf = made();
        auto asker = Asker(shelf);
        const erna = asker.account(700, "Erna"), bo = asker.account(9, "Bo"), ulla = asker.account(11, "Ulla");
        Answer wish(ulong account, Wish what, string name)
        {
            Request request = {kind: Request.Kind.relate, account: account, wish: what, name: name};
            const answer = asker.answer(request);
            assert(!answer.fault.length);
            return answer;
        }
        const(Known)[] known(ulong account)
        {
            Request request = {kind: Request.Kind.look, account: account};
            return asker.answer(request).known;
        }
        assert(wish(erna, Wish.ask, "Nobody").social == SocialResult.notFound && wish(erna, Wish.ask, "ERNA").social == SocialResult.yourself);
        const asked = wish(erna, Wish.ask, "bo");
        assert(asked.social == SocialResult.asked && asked.known == [Known(bo, "Bo", Tie(Bond.asks, Bond.none))]);
        assert(known(bo) == [Known(erna, "Erna", Tie(Bond.none, Bond.asks))] && known(erna) == asked.known && !known(ulla).length);
        assert(wish(bo, Wish.ask, "Erna").social == SocialResult.friend && wish(erna, Wish.ask, "Bo").social == SocialResult.alreadyFriend);
        assert(wish(ulla, Wish.ignore, "Erna").social == SocialResult.ignored);
        asker = Asker(shelf);
        assert(known(erna) == [Known(bo, "Bo", Tie(Bond.friend, Bond.friend)), Known(ulla, "Ulla", Tie(Bond.none, Bond.ignores))]);
        assert(wish(erna, Wish.ask, "Ulla").social == SocialResult.ignoresYou);
        assert(wish(erna, Wish.ignore, "Bo").known == [Known(bo, "Bo", Tie(Bond.ignores, Bond.none))] && known(bo) == [Known(erna, "Erna", Tie(Bond.none, Bond.ignores))]);
        assert(wish(erna, Wish.unignore, "Bo").social == SocialResult.unignored && !known(bo).length);
        // 50 at the most, and those who are asked count
        foreach (i; 0 .. 51)
        {
            const name = "Name" ~ cast(char)('a' + i / 26) ~ cast(char)('a' + i % 26);
            asker.account(1000 + i, name);
            assert(wish(bo, Wish.ask, name).social == (i < 50 ? SocialResult.asked : SocialResult.full));
        }
        assert(known(bo).length == 50 && wish(1000, Wish.ask, "Bo").social == SocialResult.friend && wish(bo, Wish.part, "Nameab").social == SocialResult.parted);
        assert(wish(bo, Wish.ask, "Ulla").social == SocialResult.asked);
        Request report = {kind: Request.Kind.report, account: erna, other: bo, lines: "say: hej\n"};
        assert(!asker.answer(report).fault.length);
        report.account = 77;                    // who has no character
        assert(asker.answer(report).fault.length);
        Request stranger = {kind: Request.Kind.relate, account: 77, wish: Wish.ask, name: "Bo"};
        assert(asker.answer(stranger).fault.length);
    }

    // What was chosen in calm last counts, all of it and nothing else, also after the next start, and of nobody else. Another class keeps it. Whoever has no character cannot choose
    {
        auto shelf = made();
        auto asker = Asker(shelf);
        const erna = asker.account(1, "Erna"), bo = asker.account(2, "Bo");
        Request keeps(ulong account, uint[] talents...)
        {
            Request request = {kind: Request.Kind.keep, account: account};
            foreach (id; talents)
                request.kept ~= TalentId(id);
            return request;
        }
        assert(!asker.look(erna).kept.length);
        {   // a whole choice for each spec and ground comes and goes with them, as it was
            import engine.game.spirits : Worn;
            import engine.game.spiritdefs : Ground;
            auto both = keeps(erna, 13);
            both.worn = [Worn(mage, Ground.matches, [TalentId(14), TalentId(121)]), Worn(mage, Ground.missions, [TalentId(14)]), Worn(rogue, Ground.matches, [TalentId(121)])];
            assert(!asker.answer(both).fault.length && !asker.answer(both).fault.length && asker.look(erna).worn == both.worn);
            asker = Asker(shelf);
            assert(asker.look(erna).worn == both.worn);
            assert(!asker.look(bo).worn.length);
            both.worn = both.worn[1 .. 2];
            assert(!asker.answer(both).fault.length && asker.look(erna).worn == both.worn && asker.look(erna).kept == [TalentId(13)]);
            assert(!asker.answer(keeps(erna, 13)).fault.length && !asker.look(erna).worn.length);
        }
        assert(!asker.answer(keeps(erna, 13)).fault.length && asker.look(erna).kept == [TalentId(13)]);
        assert(!asker.answer(keeps(erna, 13, 77)).fault.length && !asker.answer(keeps(erna, 13, 77)).fault.length && asker.look(erna).kept == [TalentId(13), TalentId(77)]);
        assert(!asker.answer(keeps(erna, 16, 77)).fault.length && asker.character(erna, mage).kept == [TalentId(16), TalentId(77)]);
        auto next = Asker(shelf);
        assert(next.look(erna).kept == [TalentId(16), TalentId(77)] && !next.look(bo).kept.length);
        assert(next.answer(keeps(77, 13)).fault.length && next.look(erna).kept == [TalentId(16), TalentId(77)]);
    }

    // What was said to somebody once is theirs for ever, once, also after the next start, and nobody else's
    {
        import engine.game.talks : TalkId;
        auto shelf = made();
        auto asker = Asker(shelf);
        const erna = asker.account(1, "Erna"), bo = asker.account(2, "Bo");
        Request hears(ulong account, uint talk) { Request request = {kind: Request.Kind.heard, account: account, talk: TalkId(talk)}; return request; }
        assert(!asker.look(erna).heard.length);
        foreach (talk; [30, 7, 30])
            assert(!asker.answer(hears(erna, talk)).fault.length);
        assert(asker.look(erna).heard == [TalkId(7), TalkId(30)]);
        asker = Asker(shelf);
        assert(asker.look(erna).heard == [TalkId(7), TalkId(30)] && !asker.look(bo).heard.length && asker.answer(hears(77, 7)).fault.length);
    }

    // A match counts once for each account that took part, whoever tells it and how often. The same area of another run is another match
    {
        auto shelf = made();
        auto asker = Asker(shelf);
        const run = asker.run;
        const a = asker.account(1, "Anna"), b = asker.account(2, "Bert"), c = asker.account(3, "Carla");
        auto answer = asker.ended(endOf(run, 5, [a, b]));
        assert(answer.result == Result.done && answer.played == [1, 1]);
        answer = asker.ended(endOf(run, 5, [a, b]));
        assert(answer.result == Result.already && answer.played == [1, 1]);
        auto next = Asker(shelf);
        const later = next.run;
        answer = next.ended(endOf(run, 5, [b, a]));
        assert(answer.result == Result.already && answer.played == [1, 1]);
        answer = next.ended(endOf(later, 5, [a, b]));
        assert(answer.result == Result.done && answer.played == [2, 2]);
        answer = next.ended(endOf(run, 5, [c, a]));
        assert(answer.result == Result.done && answer.played == [1, 2]);
        assert(next.look(a).played == 2 && next.look(b).played == 2 && next.look(c).played == 1);
    }

    // Ratings: 1500 beats 1500, both new, and they have 1662.2 and 1337.8 with a deviation of 290.2. Told again, also after the next start, it is the same news and
    // nothing changes. A draw and a match for practice change nothing. Another size is another rating
    {
        import std.math : isClose, round;

        auto shelf = made();
        auto asker = Asker(shelf);
        const run = asker.run;
        const a = asker.account(1, "Anna"), b = asker.account(2, "Bert"), c = asker.account(3, "Carla"), d = asker.account(4, "Dora");
        const(Rating)[] of(ulong account) { return asker.answer(looking(account)).ratings; }
        assert(!of(a).length);
        const first = asker.ended(ratedEnd(run, 1, [b, a], 1));
        assert(first.ratings.length == 2 && first.ratings[1].size == 1 && first.ratings[1].before == 1500 && first.ratings[1].played == 1 && first.ratings[1].won == 1 && first.ratings[0].won == 0);
        assert(round(first.ratings[1].now.rating * 10) == 16622 && round(first.ratings[0].now.rating * 10) == 13378 && round(first.ratings[0].now.deviation * 10) == 2902);
        const won = Rating(1, first.ratings[1].now, first.ratings[1].now.rating, 1, 1);
        assert(of(a) == [won]);
        const same = asker.ended(ratedEnd(run, 1, [b, a], 1));
        assert(same.result == Result.already && same.ratings == first.ratings && of(a) == [won]);
        asker = Asker(shelf);
        assert(asker.ended(ratedEnd(run, 1, [b, a], 1)).ratings == first.ratings && of(a) == [won]);

        const draw = asker.ended(ratedEnd(run, 2, [a, b], 255));
        assert(draw.result == Result.done && draw.played == [2, 2] && !draw.ratings.length && of(a) == [won]);
        assert(!asker.ended(endOf(run, 3, [a, b])).ratings.length && of(a) == [won]);
        // the second time it is what each has now, not 1500: whoever was expected to win gets less for it
        const second = asker.ended(ratedEnd(run, 4, [a, b], 0));
        assert(second.ratings[0].before == won.now.rating && second.ratings[0].played == 2 && second.ratings[0].won == 2);
        assert(second.ratings[0].now.rating - second.ratings[0].before < 100 && second.ratings[1].now.rating < first.ratings[0].now.rating);
        // two against two, in no order of the accounts
        const pairs = asker.ended(ratedEnd(run, 5, [d, a, b, c], 0));
        foreach (i, ref one; pairs.ratings)
            assert(one.size == 2 && one.before == 1500 && isClose(one.now.rating, i % 2 ? 1337.8 : 1662.2, 1e-4));
        assert(of(a).length == 2 && of(a)[0].now == second.ratings[0].now && of(a)[1].size == 2 && of(d).length == 1);
    }

    // A mission has one row for each win. Told again it is the same news, and another area is not the first time. It is there after the next start
    {
        auto shelf = made();
        auto asker = Asker(shelf);
        const run = asker.run;
        const a = asker.account(1, "Anna"), b = asker.account(2, "Bert");
        Answer won(ulong[] accounts, uint area, uint mission)
        {
            Request request = {kind: Request.Kind.missionWon, end: endOf(run, area, accounts), mission: MissionId(mission)};
            return asker.answer(request);
        }
        assert(won([a], 5, 1).isNew == [true] && won([a], 5, 1).isNew == [true] && won([a, b], 6, 1).isNew == [false, true]);
        assert(won([b], 7, 2).isNew == [true] && won([b, 77], 8, 3).fault.length);
        asker = Asker(shelf);
        assert(asker.look(a).done == [MissionDone(MissionId(1), 2)] && asker.look(b).done == [MissionDone(MissionId(1), 1), MissionDone(MissionId(2), 1)], text(asker.look(a), asker.look(b)));
        const third = won([a], 9, 1);
        assert(third.isNew == [false] && third.times == [3] && won([a], 9, 1).times == [3] && won([a], 5, 1).isNew == [true]);
    }

    // Many at once are answered in their order, and each sees what those before it changed
    {
        auto asker = Asker(made());
        const run = asker.run, erna = asker.account(1, "Erna");
        const before = asker.last;
        foreach (uint i; 1 .. 101)
        {
            Request end = {kind: Request.Kind.matchEnded, end: endOf(run, i, [erna])};
            asker.ask(end);
            asker.ask(looking(erna));
        }
        const all = asker.until(asker.last);
        assert(all.length == 200 && all[0].request.number == before + 1);
        foreach (i; 0 .. 100)
            assert(all[2 * i].played == [i + 1] && all[2 * i + 1].character.played == i + 1);
    }

    // An account without a character is refused, and nothing of that request is written. The next one goes on
    {
        auto asker = Asker(made());
        const run = asker.run, erna = asker.account(1, "Erna");
        Request play = {kind: Request.Kind.play, account: erna + 1000, class_: mage};
        assert(asker.answer(play).fault.length);
        assert(asker.ended(endOf(run, 1, [erna, erna + 1000])).fault.length);
        const answer = asker.ended(endOf(run, 1, [erna]));
        assert(!answer.fault.length && answer.result == Result.done && answer.played == [1]);
    }

    // What is asked while answers are taken is not answered in that step
    {
        auto shelf = made();
        auto asker = Asker(shelf);
        asker.ask(named(1, "Erna"));
        Answer answer;
        while (!asker.records.next(answer))
            shelf.pass();
        const number = asker.ask(named(2, "Bo"));
        foreach (_; 0 .. 20)
            shelf.pass();
        assert(!asker.records.next(answer));
        assert(asker.until(number).length == 1);
    }

    checkDeeds(made);
}

unittest
{
    static final class InMemory : Shelf
    {
        private Memory memory;

        this() { memory = new Memory; }
        Records open() { return memory; }
        void pass() {}
    }
    checkRecords(() => new InMemory);
}

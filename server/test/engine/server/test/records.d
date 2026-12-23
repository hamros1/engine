/// What every kind of Records has to do. The same tests for all of them.
module engine.server.test.records;

import engine.game.defs : ClassId;
import engine.server.characters;
import engine.server.characters.memory : Memory;
import engine.server.test.ends : endOf;
import engine.server.test.support : mage, rogue;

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

    ulong account(string name)
    {
        return answer(named(name)).account;
    }

    Character character(ulong account, ClassId class_)
    {
        Request request = {kind: Request.Kind.character, account: account, class_: class_};
        const result = answer(request);
        assert(result.account == account);
        return result.character;
    }

    Answer ended(AreaEnd end)
    {
        Request request = {kind: Request.Kind.matchEnded, end: end};
        return answer(request);
    }
}

private Request named(string name)
{
    Request request = {kind: Request.Kind.account, name: name};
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

    // One account and one character for a name, however it is written, also after the next start. What is kept is the first way, and the class of the last login
    {
        auto shelf = made();
        auto asker = Asker(shelf);
        const erna = asker.account("Erna"), bo = asker.account("Bo");
        assert(erna && bo && erna != bo && asker.account("Erna") == erna && asker.account("ERNA") == erna);
        const first = asker.character(erna, mage), other = asker.character(bo, mage);
        assert(first == Character("Erna", mage, 0, first.number, 0) && first.number && other.number && other.number != first.number);
        auto next = Asker(shelf);
        assert(next.account("erna") == erna && next.account("Bo") == bo);
        assert(next.character(erna, rogue) == Character("Erna", rogue, 0, first.number, 0));
        assert(next.character(bo, mage) == other);
    }

    // A match counts once for each account that took part, whoever tells it and how often. The same area of another run is another match
    {
        auto shelf = made();
        auto asker = Asker(shelf);
        const run = asker.run;
        const a = asker.account("Anna"), b = asker.account("Bert"), c = asker.account("Carla");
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
        assert(next.character(a, mage).played == 2 && next.character(b, mage).played == 2 && next.character(c, mage).played == 1);
    }

    // Many at once are answered in their order, and each sees what those before it changed
    {
        auto asker = Asker(made());
        const run = asker.run, erna = asker.account("Erna");
        const before = asker.last;
        foreach (uint i; 1 .. 101)
        {
            Request end = {kind: Request.Kind.matchEnded, end: endOf(run, i, [erna])};
            asker.ask(end);
            Request look = {kind: Request.Kind.character, account: erna, class_: mage};
            asker.ask(look);
        }
        const all = asker.until(asker.last);
        assert(all.length == 200 && all[0].request.number == before + 1);
        foreach (i; 0 .. 100)
            assert(all[2 * i].played == [i + 1] && all[2 * i + 1].character.played == i + 1);
    }

    // An account that does not exist is refused, and nothing of that request is written. The next one goes on
    {
        auto asker = Asker(made());
        const run = asker.run, erna = asker.account("Erna");
        Request look = {kind: Request.Kind.character, account: erna + 1000, class_: mage};
        assert(asker.answer(look).fault.length);
        assert(asker.ended(endOf(run, 1, [erna, erna + 1000])).fault.length);
        const answer = asker.ended(endOf(run, 1, [erna]));
        assert(!answer.fault.length && answer.result == Result.done && answer.played == [1]);
    }

    // What is asked while answers are taken is not answered in that step
    {
        auto shelf = made();
        auto asker = Asker(shelf);
        asker.ask(named("Erna"));
        Answer answer;
        while (!asker.records.next(answer))
            shelf.pass();
        const number = asker.ask(named("Bo"));
        foreach (_; 0 .. 20)
            shelf.pass();
        assert(!asker.records.next(answer));
        assert(asker.until(number).length == 1);
    }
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

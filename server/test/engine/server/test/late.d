/// Answers that take their time. Every test that logs in must pass all the same, and nobody may come twice.
module engine.server.test.late;

import engine.game.defs : ClassId;
import engine.protocol;
import engine.server.characters;
import engine.server.characters.memory : Memory;
import engine.server.test.bad : Watched;
import engine.server.gate : Admission, FromGate, Gate, GateRules;
import engine.server.test.ends : endOf;
import engine.server.test.house;
import engine.server.test.support : mage, rogue;

/// What goes wrong between the records and whoever asks. Lost: each answer once, and with it all that are still to come. The line is new then, and
/// everything open is asked again in its order. Twice: each answer comes a second time, so many steps later, when newer ones may have come.
enum Fault { none, lost, twice }

/// Hands on each answer so many steps after the request, and never sooner than the records behind it.
final class Late : Watched
{
    private static struct Held
    {
        Request request;
        Answer answer;
        bool here, wasLost;
        ulong due;
    }

    private Records behind;
    private const uint steps;
    private const Fault fault;
    private ulong now;
    private bool looked;
    private Held[] held;            /// requests without an answer, in their order
    private Held[] again;           /// answers that have come once
    bool gone;                      /// nobody answers, until it is taken back

    this(Records behind, uint steps, Fault fault = Fault.none)
    in (steps)
    {
        this.behind = behind;
        this.steps = steps;
        this.fault = fault;
    }

    override size_t waiting() const
    {
        return held.length;
    }

    void ask(const Request request)
    {
        asked ~= request;
        held ~= Held(request);
        behind.ask(request);
    }

    bool next(out Answer answer)
    {
        if (gone)
            return false;
        if (!looked)
        {
            looked = true;
            Answer one;
            while (behind.next(one))
                foreach (ref item; held)
                    if (item.request.number == one.request.number && !item.here)
                    {
                        item.here = true;
                        item.answer = one;
                        item.due = now + steps - 1;         // what lies behind has taken one step already
                    }
        }
        if (again.length && again[0].due <= now)
        {
            answer = again[0].answer;
            again = again[1 .. $];
            return true;
        }
        if (held.length && held[0].here && held[0].due <= now && fault == Fault.lost && !held[0].wasLost)
            foreach (ref item; held)
            {
                item.here = false;
                item.wasLost = true;
                behind.ask(item.request);
            }
        if (!held.length || !held[0].here || held[0].due > now)
        {
            now++;
            looked = false;
            return false;
        }
        answer = held[0].answer;
        if (fault == Fault.twice)
        {
            again ~= held[0];
            again[$ - 1].due = now + steps;
        }
        held = held[1 .. $];
        return true;
    }
}

unittest // All tests that log in, with answers after 30 steps and after 300. The usual run has them after 1. Then with answers that are lost or come
         // twice, and with all of that by chance
{
    static struct Line
    {
        uint steps;
        Fault fault;
    }
    scope (exit)
    {
        lateness = 1;
        fault = Fault.none;
        badSeed = 0;
    }
    void all()
    {
        static foreach (tests; [__traits(allMembers, Tests)])
            static foreach (test; __traits(getUnitTests, __traits(getMember, Tests, tests)))
                test();
    }
    foreach (line; [Line(30), Line(300), Line(1, Fault.lost), Line(300, Fault.lost), Line(1, Fault.twice), Line(30, Fault.twice)])
    {
        lateness = line.steps;
        fault = line.fault;
        all();
    }
    foreach (ulong seed; 1 .. 4)
    {
        badSeed = seed;
        all();
    }
}

private struct Tests
{
    static import engine.server.test.ends, engine.server.test.gates, engine.server.test.people, engine.server.test.starts, engine.server.test.yards;
    alias ends = engine.server.test.ends;
    alias gates = engine.server.test.gates;
    alias people = engine.server.test.people;
    alias starts = engine.server.test.starts;
    alias yards = engine.server.test.yards;
}

/// So many steps until a request made in this one is answered.
private uint stepsUntil(Characters characters, ulong account)
{
    foreach (uint i; 1 .. 1000)
        if (characters.step(0) == [account])
            return i;
    assert(0);
}

unittest // An answer comes exactly so many steps later: from memory in the next one
{
    foreach (steps; [1, 30, 300])
    {
        auto memory = new Memory;
        memory.add(7, "Erna");
        auto characters = new Characters(new Late(memory, steps), 80);
        foreach (_; 1 .. steps)
            characters.step(0);
        assert(characters.run == 0);
        characters.step(0);
        assert(characters.run == 1);
        characters.plays(7, mage);
        characters.load(7);
        assert(stepsUntil(characters, 7) == steps);
        assert(characters.of(7) == Character("Erna", mage, 80, 1));
    }
}

unittest // A new name gets the next number, the same name the same one, also at the next start. The class is the one that is played now
{
    auto memory = new Memory;
    auto characters = new Characters(memory, 80);
    assert(characters.accountOf("Erna") == 0 && characters.accountOf("Bo") == 0 && characters.accountOf("Erna") == 0);
    characters.step(0);
    assert(characters.run == 1 && characters.accountOf("Erna") == 1 && characters.accountOf("Bo") == 2);

    auto next = new Characters(memory, 80);
    assert(next.accountOf("Bo") == 0);
    next.step(0);
    assert(next.run == 2 && next.accountOf("Bo") == 2);
    // area 1 of the first start and area 1 of the second are not the same one
    assert(RunArea(characters.run, 1) != RunArea(next.run, 1));
    next.plays(2, rogue);
    next.load(2);
    next.plays(2, mage);
    next.load(2);
    assert(next.step(0) == [2UL] && next.of(2).class_ == mage);          // once, for the newer of the two
    next.load(2);
    next.forget(2);
    assert(next.step(0) == []);
}

unittest // Four matches among three players, one of them told twice, and one with the number of an earlier one in another run. 7 has played three of them, 8 and 9
         // two each. It comes to the same whatever happens to the answers, and nobody hears of a match before its answer.
{
    foreach (steps; [1, 30])
        foreach (fault; [Fault.none, Fault.lost, Fault.twice])
        {
            auto memory = new Memory;
            foreach (account; 7 .. 10)
                memory.add(account, "Erna");
            auto late = new Late(memory, steps, fault);
            auto characters = new Characters(late, 80);
            foreach (account; 7 .. 10)
                characters.load(account);
            ulong[] here;
            void settle()
            {
                foreach (_; 0 .. 4 * steps + 4)
                    here ~= characters.step(0);
                assert(!late.waiting);
            }
            settle();
            assert(here == [7UL, 8, 9]);                    // each came once
            const run = characters.run;
            assert(run == (fault == Fault.lost ? 2 : 1));   // asked twice, so a number is left out. It stays the first that was heard

            characters.ended(endOf(run, 1, [7, 8]));
            foreach (_; 1 .. steps)
                characters.step(0);
            assert(characters.played(7) == 0);
            characters.ended(endOf(run, 2, [9, 7]));
            characters.step(0);
            if (steps > 1)                                  // the first is answered now, unless the line broke, and the second is not
                assert(characters.played(7) == (fault == Fault.lost ? 0 : 1) && characters.played(9) == 0);
            characters.ended(endOf(run, 1, [7, 8]));
            characters.ended(endOf(run + 1, 1, [7, 9]));
            characters.ended(endOf(run, 3, [8]));
            settle();
            assert(characters.run == run);
            assert(characters.played(7) == 3 && characters.played(8) == 2 && characters.played(9) == 2);

            // the next start of the server finds the same
            auto next = new Characters(new Late(memory, steps, fault), 80);
            foreach (account; 7 .. 10)
                next.load(account);
            foreach (_; 0 .. 4 * steps + 4)
                next.step(0);
            assert(next.run > run && next.of(7).played == 3 && next.of(8).played == 2 && next.of(9).played == 2);
        }
}

unittest // Two logins of one account while it loads: one unit, and the first is told. In real time, with 30 and 300 steps
{
    foreach (steps; [30, 300])
    {
        scope (exit)
            lateness = 1;
        lateness = steps;
        auto house = House.open(GateRules.init, true);
        void pass(uint count, Guest*[] guests...)
        {
            foreach (_; 0 .. count)
            {
                house.now += 1 / 60.0;
                house.step();
                foreach (guest; guests)
                    guest.read();
            }
        }
        auto other = house.login(2);
        pass(steps + 2, &other);
        assert(other.units.length == 1);
        auto one = house.login(1);
        pass(steps / 2, &one, &other);
        assert(one.ops == [ushort(Opcode.welcome)] && other.units.length == 1);
        house.chosen[1] = rogue;
        auto again = house.login(1);
        // The answer to the first login comes in between, and nobody is there for it.
        pass(steps, &one, &again, &other);
        assert(one.final_!Goodbye.reason == GoodbyeReason.replaced);
        assert(again.ops == [ushort(Opcode.welcome)] && other.units.length == 1);
        pass(2, &again, &other);
        assert(again.got(Opcode.enterArea) == 1 && !one.got(Opcode.enterArea));
        assert(again.units.length == 2 && other.units.length == 2 && other.got(Opcode.removeUnit) == 0);
        assert(again.units[again.area.you].definition == rogue.value);
    }
}

unittest // Who leaves while loading never appears. Who comes back after 58 s finds the same unit, though the answer comes after 63
{
    lateness = 300;
    scope (exit)
        lateness = 1;
    auto house = House.open(GateRules.init, true);
    auto one = house.login(1), other = house.login(2);
    house.run(0.5, &one, &other);
    const you = one.area.you;
    one.send(Goodbye(GoodbyeReason.leaving));
    void pass(uint seconds, Guest*[] guests...)
    {
        foreach (i; 0 .. seconds * 60)
        {
            if (i % 60 == 0)
                other.send(Ping(i));
            house.now += 1 / 60.0;
            house.step();
            other.read();
            foreach (guest; guests)
                guest.read();
        }
    }
    auto third = house.login(3);
    pass(1);
    third.send(Goodbye(GoodbyeReason.leaving));
    pass(57);
    auto again = house.login(1);
    pass(6, &again);
    assert(again.area.you == you && again.units.length == 2);
    assert(other.units.length == 2 && other.got(Opcode.spawnUnit) == 2);
}

unittest // A ticket whose account is still being looked up: no Welcome until then, the ticket is asked for in every step, and 5 s after the connection it is no storage
{
    foreach (long steps; [30, 299, 400])
    {
        uint asked;
        auto gate = new Gate(GateRules.init, (const(ubyte)[] ticket) {
            Admission later = {later: true};
            return ++asked <= steps ? later : Admission(true, 9);
        });
        import engine.net : memoryPair;
        auto pair = memoryPair;
        gate.connected(pair.server);
        auto guest = Guest(pair.client);
        guest.send(Hello(protocolHash, 1, [1]));
        guest.send(Ping(5, 77));                                        // need not wait for the Welcome
        size_t arrived;
        foreach (i; 1 .. steps + 2)
        {
            foreach (event; gate.poll(i / 60.0, _ => 0))
                arrived += event.kind == FromGate.Kind.arrived;
            gate.flush();
            if (i <= steps)
                assert(!arrived);
        }
        assert(arrived == (steps < 300));
        if (arrived)
        {
            guest.read();
            assert(guest.ops == [ushort(Opcode.welcome), ushort(Opcode.pong)] && asked == steps + 1);
        }
        else
            assert(guest.final_!Goodbye.reason == GoodbyeReason.noStorage);
    }
}

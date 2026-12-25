/// A database that is slow, gone, or on a line that breaks, with the real row for saving.
module engine.server.test.saving;

import engine.core.log : Log, LogLine, Severity;
import engine.core.random : Random;
import engine.game.deeds : FormFight, FormKey;
import engine.game.defs : TalentId;
import engine.game.talks : MissionId;
import engine.protocol;
import engine.server.characters;
import engine.server.characters : Characters;       // and not the message
import engine.server.characters.memory : Memory;
import engine.server.gate : GateRules;
import engine.server.test.bad : Bad;
import engine.server.test.ends : endOf;
import engine.server.test.house;
import engine.server.test.late : Late;
import engine.server.test.support : mage, rogue, savingRow;
import std.algorithm : canFind, count, equal, filter, map;
import std.array : array;
import std.conv : text;

unittest // Slow from 2 s on and away from 10, by the age of the oldest open request. The log says each once, and that it is over
{
    LogLine[] lines;
    auto memory = new Memory;
    memory.add(1, "Erna");
    memory.add(2, "Bo");
    auto records = new Late(memory, 1);
    auto characters = new Characters(records, 80, savingRow, Log((const LogLine line) { lines ~= line; }, "server"));
    characters.load(1);
    characters.load(2);
    characters.step(5);                         // the clock need not begin at 0
    assert(characters.run == 1);
    records.gone = true;
    characters.play(1, mage);
    characters.step(6);
    characters.play(2, rogue);
    foreach (at; [6.9, 7.1, 14.9, 15.1, 20])
    {
        characters.step(at);
        assert(characters.storage == (at < 7 ? Storage.well : at < 15 ? Storage.slow : Storage.away), text(at));
    }
    assert(lines.map!(line => line.severity).array == [Severity.warning, Severity.error]);
    assert(characters.open.map!lossOf.array == ["account 1 now plays class 1", "account 2 now plays class 2"]);
    records.gone = false;
    characters.step(20.1);
    assert(characters.storage == Storage.well && lines.length == 3 && lines[2].severity == Severity.info && characters.open.empty);
}

unittest // However often somebody chooses in calm, one choice is on its way at a time and the last one is kept, also when they are gone before the answer
{
    auto memory = new Memory;
    memory.add(1, "Erna");
    auto records = new Late(memory, 1);
    auto characters = new Characters(records, 80, savingRow);
    size_t keeps() { return characters.open.filter!(one => one.kind == Request.Kind.keep).count; }
    characters.load(1);
    characters.step(0);
    characters.step(0.1);
    records.gone = true;
    foreach (vow; 13 .. 17)
        characters.keep(1, [TalentId(vow)]);
    assert(keeps == 1 && characters.of(1).kept == [TalentId(16)]);
    records.gone = false;
    characters.step(0.2);
    assert(keeps == 1);                        // the last one, and none of those between
    characters.step(0.3);
    assert(keeps == 0);
    characters.keep(1, [TalentId(13)]);
    characters.keep(1, [TalentId(14)]);
    characters.forget(1);
    characters.load(1);
    foreach (i; 6 .. 12)
        characters.step(i / 10.0);
    assert(characters.of(1).kept == [TalentId(14)] && keeps == 0);
}

unittest // What one shows of one's deeds likewise: fifty choices while nobody answers are one request, and then the last
{
    auto memory = new Memory;
    memory.add(1, "Erna");
    auto records = new Late(memory, 1);
    auto characters = new Characters(records, 80, savingRow);
    size_t chosen() { return characters.open.filter!(one => one.kind == Request.Kind.deeds).count; }
    void show(uint shadow)
    {
        DeedRequest wear = {kind: DeedRequest.Kind.wear, worn: WornDeeds(0, 0, shadow, 0)};
        characters.deed(1, wear);
    }
    characters.load(1);
    characters.step(0);
    characters.step(0.1);
    records.gone = true;
    foreach (uint shadow; 1 .. 51)
        show(shadow);
    assert(chosen == 1 && characters.of(1).deeds.worn.shadow == 50);
    records.gone = false;
    characters.step(0.2);
    assert(chosen == 1 && characters.of(1).deeds.worn.shadow == 50);
    characters.step(0.3);
    assert(!chosen);
    show(7);
    show(8);
    characters.forget(1);
    characters.load(1);
    foreach (i; 6 .. 12)
        characters.step(i / 10.0);
    assert(characters.of(1).deeds.worn.shadow == 8 && !chosen);
}

unittest // The line in the log is enough to do it by hand: how many went, who, for how many phases, and with which vows
{
    const fight = Fight(RunArea(3, 12), FormFight(FormKey(MissionId(2), 3), true, 250_000, 3), [FightPart(7, 4, [125, 126]), FightPart(9, 4)]);
    DeedRequest deed = {kind: DeedRequest.Kind.fight, fight: fight};
    Request request = {kind: Request.Kind.deeds, deed: deed};
    assert(lossOf(request) == "run 3, area 12: won form 3 of mission 2 in 250000 ms, 3 went there: account 7, 4 phases, vows 125 126; account 9, 4 phases, no vow", lossOf(request));
}

unittest // More than 1000 open requests are an alarm, once until there are fewer again. None is dropped
{
    LogLine[] lines;
    auto records = new Late(new Memory, 1);
    auto characters = new Characters(records, 80, savingRow, Log((const LogLine line) { lines ~= line; }, "server"));
    characters.step(0);
    foreach (round; 1 .. 3)
    {
        records.gone = true;
        foreach (i; 0 .. 1000)
            characters.load(round * 2000 + i);
        characters.step(round);
        assert(lines.length == round - 1);
        characters.load(1);
        characters.step(round);
        characters.step(round);
        assert(lines.length == round && lines[$ - 1].severity == Severity.error && lines[$ - 1].message.canFind("1001"));
        records.gone = false;
        assert(characters.step(round).length == 1001 && characters.open.empty);
    }
}

unittest // The database goes away while two are in the village. They play on, a third is told after 10 s and whoever comes later at once, one of the two comes back at once, and matches wait
{
    auto house = House.open(GateRules.init, true);
    auto records = cast(Late) house.records;
    auto one = house.login(1), other = house.login(2);
    void pass(double seconds, Guest*[] more...)
    {
        foreach (_; 0 .. cast(int)(seconds * 2 + 0.5))
        {
            foreach (guest; [&one, &other] ~ more)
                guest.send(Ping(1, 0));                 // or the gate thinks that nobody is there
            house.run(0.5, [&one, &other] ~ more);
        }
    }
    pass(1);
    const home = one.area.matchId, unit = other.area.you;
    records.gone = true;
    // eight wishes wait for one answer, and the ninth is not taken
    foreach (_; 0 .. 9)
    {
        other.send(Relate(Wish.ask, "Erna"));
        pass(0.5);
    }
    assert(other.notices.map!(told => told.result).equal([SocialResult.cannotSave]));
    records.gone = false;
    pass(0.5);
    records.gone = true;
    auto third = house.login(3);
    pass(9.5, &third);
    assert(third.got(Opcode.welcome) && !third.got(Opcode.goodbye));
    pass(1, &third);
    assert(third.final_!Goodbye.reason == GoodbyeReason.noStorage && !third.got(Opcode.enterArea));

    // no wish and no report is taken that could not be kept, and the lines are not forgotten
    other.send(Speak(SpeakKind.say, null, "hej"));
    pass(0.5);
    one.notices = null;
    one.send(Relate(Wish.ask, "Bo"));
    one.send(Report("Bo"));
    pass(0.5);
    assert(one.notices.map!(told => told.result).equal([SocialResult.cannotSave, SocialResult.cannotSave]) && one.heard.length == 1);

    // in memory, so nobody has to be asked
    const heard = one.got(Opcode.snapshot);
    other.link.close();
    house.run(0.5, &one);
    other = house.login(2);
    house.run(0.1, &one, &other);
    assert(other.got(Opcode.enterArea) == 1 && other.area.matchId == home && other.area.you == unit);
    assert(one.got(Opcode.snapshot) > heard && one.got(Opcode.removeUnit) == 0);

    // as another class they come too, and that is saved when it can be
    house.chosen[2] = mage;
    other = house.login(2);
    pass(0.5);
    assert(other.area.matchId == home && other.units[other.area.you].definition == mage.value);
    assert(house.characters.open.map!lossOf.canFind("account 2 now plays class 1"));

    one.send(SeekMatch(true, 1, 1));
    other.send(SeekMatch(true, 1, 1));
    pass(5);
    assert(house.matches.count == 0 && one.area.matchId == home);
    records.gone = false;
    pass(0.5);
    assert(house.matches.count == 1 && one.area.matchId != home && one.area.matchId == other.area.matchId);
}

unittest // The database goes away while two are asked whether they are ready. Both say yes, nothing begins, and both go on looking. When it is back they are asked again
{
    auto house = House.open(GateRules.init, true);
    auto records = cast(Late) house.records;
    auto one = house.login(1), other = house.login(2);
    void pass(double seconds)
    {
        foreach (_; 0 .. cast(int)(seconds * 2 + 0.5))
        {
            foreach (guest; [&one, &other])
                guest.send(Ping(1, 0));
            house.run(0.5, &one, &other);
        }
    }
    pass(1);
    const home = one.area.matchId;
    one.hesitates = other.hesitates = true;
    one.send(SeekMatch(true, 1, 1));
    other.send(SeekMatch(true, 1, 1));
    pass(0.5);
    assert(one.questions.length == 1 && other.questions.length == 1);
    records.gone = true;
    one.send(Relate(Wish.ask, "Bo"));
    pass(15);
    foreach (guest; [&one, &other])
        guest.send(AnswerQuestion(guest.questions[0].number, true));
    pass(1);
    assert(house.matches.count == 0 && one.seeks.on && other.seeks.on && !one.questions.length && !other.questions.length);
    records.gone = false;
    pass(1);
    assert(one.questions.length == 1 && other.questions.length == 1);
    foreach (guest; [&one, &other])
        guest.send(AnswerQuestion(guest.questions[0].number, true));
    pass(0.5);
    assert(house.matches.count == 1 && one.area.matchId != home && one.area.matchId == other.area.matchId);
}

/// Who played in which area of which run.
private struct Part
{
    RunArea area;
    ulong account;
}

unittest // Three starts of the server on a line that breaks, for each of 150 seeds, and at the end of each it is killed at any moment. Nobody hears of a match that
         // is not saved, none counts twice, and only what had no answer yet can be missing.
{
    static immutable names = ["Anna", "Bert", "Carla", "Dora"];
    size_t[4] did;
    size_t missing;
    foreach (ulong seed; 1 .. 151)
    {
        auto memory = new Memory;
        auto random = Random(seed, 1);
        foreach (account, name; names)
            memory.add(account + 1, name);
        bool[Part] told, answered;
        uint lastRun;
        foreach (start; 0 .. 3)
        {
            auto bad = new Bad(memory, seed * 3 + start);
            auto characters = new Characters(bad, 80, savingRow);
            double now = 0;
            ulong[] here;
            AreaEnd[] ends;
            void step()
            {
                now += 1 / 60.0;
                foreach (account; characters.step(now))
                {
                    assert(!here.canFind(account));     // each logs in once
                    here ~= account;
                }
            }
            foreach (_; 0 .. 300 + random.below(6000))
            {
                step();
                if (random.below(60) == 0)
                {
                    const account = 1 + random.below(cast(uint) names.length);
                    if (!bad.asked.canFind!(one => one.kind == Request.Kind.look && one.account == account))
                        characters.load(account);
                }
                if (here.length && random.below(60) == 0)
                {
                    if (ends.length && random.below(5) == 0)
                        characters.ended(ends[random.below(cast(uint) ends.length)]);
                    else
                    {
                        ends ~= endOf(characters.run, cast(uint) ends.length + 1, here[0 .. 1 + random.below(cast(uint) here.length)].dup);
                        characters.ended(ends[$ - 1]);
                    }
                }
            }
            assert(!characters.run || characters.run > lastRun);
            lastRun = characters.run ? characters.run : lastRun;
            if (start == 2)                             // the last one may finish
                while (bad.waiting)
                    step();

            foreach (request; bad.asked.filter!(one => one.kind == Request.Kind.matchEnded))
                foreach (part; request.end.parts)
                {
                    told[Part(request.end.area, part.account)] = true;
                    if (!characters.open.canFind!(one => one.number == request.number))
                        answered[Part(request.end.area, part.account)] = true;
                }
            did[] += bad.did[];

            // killed. What memory has now is what a database would have
            Answer left;
            while (memory.next(left)) {}
            foreach (account; 1 .. names.length + 1)
            {
                Request look = {kind: Request.Kind.look, account: account};
                memory.ask(look);
            }
            while (memory.next(left))
            {
                const account = left.request.account, saved = left.character.played;
                const most = told.byKey.count!(one => one.account == account), least = answered.byKey.count!(one => one.account == account);
                assert(least <= saved && saved <= most, text("seed ", seed, ": ", least, " ", saved, " ", most));
                if (here.canFind(account))
                    assert(characters.of(account).played <= saved && (start < 2 || characters.of(account).played == saved));
                missing += most - saved;
            }
        }
    }
    assert(missing > 0);
    foreach (times; did)
        assert(times > 50, text(did));
}

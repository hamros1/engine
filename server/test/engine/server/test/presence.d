/// What people say to each other and whom they know, through the whole server.
module engine.server.test.presence;

import engine.protocol;
import engine.server.gate : GateRules;
import engine.server.test.house;
import std.algorithm : map;
import std.array : array;
import std.conv : text;

private enum names = ["Anna", "Bodil", "Carl", "Dora"];

/// In the village, five yards apart.
private House village()
{
    return House.open(GateRules.init, true, null, false, null, names);
}

private Speak say(string words) { return Speak(SpeakKind.say, null, words); }
private Speak whisper(string to, string words) { return Speak(SpeakKind.whisper, to, words); }

private string[] words(const Guest guest)
{
    return guest.heard.map!(one => text(one.kind, " ", one.name, ": ", one.words)).array;
}

private const(SocialResult)[] results(const Guest guest)
{
    return guest.notices.map!(one => one.result).array;
}

unittest // Nearby all hear what is said, with the speaker, and only one whom a whisper is for. Large and small letters are the same name.
{
    auto house = village;
    auto anna = house.login(1), bodil = house.login(2), carl = house.login(3);
    house.run(0.5, &anna, &bodil, &carl);
    anna.send(say("  hej   alla "));
    house.run(0.1, &anna, &bodil, &carl);
    foreach (one; [anna, bodil, carl])
        assert(one.words == ["say Anna: hej alla"], text(one.words));
    assert(bodil.heard[0].unit == anna.area.you && anna.heard[0].unit == anna.area.you);
    anna.send(whisper("bODIL", "psst"));
    anna.send(say("   "));
    house.run(0.1, &anna, &bodil, &carl);
    assert(anna.words[1 .. $] == ["told Bodil: psst"] && bodil.words[1 .. $] == ["whisper Anna: psst"] && carl.words.length == 1);
    anna.send(whisper("Dora", "är du där?"));
    anna.send(whisper("Nobody Atall With A Name That Is Long", "hej"));
    house.run(0.1, &anna, &bodil, &carl);
    assert(anna.notices == [SocialNotice(SocialResult.notPlaying, "Dora"), SocialNotice(SocialResult.notPlaying, "Nobody atall with a name")], text(anna.notices));
}

unittest // A friend accepts first. Then both see where the other is, and hear when they go and come. A whisper reaches the match from the village.
{
    auto house = village;
    auto anna = house.login(1), bodil = house.login(2), carl = house.login(3);
    void run(double seconds = 0.2) { house.run(seconds, &anna, &bodil, &carl); }
    run(0.5);
    anna.send(Relate(Wish.ask, "bodil"));
    run();
    assert(anna.others["Bodil"] == Relation("Bodil", RelationKind.asked) && anna.results == [SocialResult.asked]);
    assert(bodil.others["Anna"] == Relation("Anna", RelationKind.asks) && bodil.notices == [SocialNotice(SocialResult.asks, "Anna")]);
    bodil.send(Relate(Wish.ask, "Anna"));
    run();
    const map = anna.area.map;
    assert(map && anna.others["Bodil"] == Relation("Bodil", RelationKind.friend, true, 2, map) && bodil.others["Anna"] == Relation("Anna", RelationKind.friend, true, 1, map));
    assert(anna.results[1 .. $] == [SocialResult.friend] && bodil.results[1 .. $] == [SocialResult.friend] && !carl.notices.length);

    // Bodil and Carl go to a match
    bodil.send(SeekMatch(true, 1, 1));
    carl.send(SeekMatch(true, 1, 1));
    run(1);
    assert(bodil.area.map != map && anna.others["Bodil"].map == bodil.area.map && anna.others["Bodil"].isOnline);
    anna.send(whisper("Bodil", "lycka till"));
    anna.send(Speak(SpeakKind.yell, null, "hallå"));
    run();
    assert(bodil.words == ["whisper Anna: lycka till"] && !carl.heard.length && anna.words == ["told Bodil: lycka till", "yell Anna: hallå"]);
    bodil.send(say("tack"));                    // the enemy hears it too
    run();
    assert(carl.words == ["say Bodil: tack"] && anna.heard.length == 2);

    bodil.link.close();
    run();
    assert(anna.others["Bodil"] == Relation("Bodil", RelationKind.friend) && anna.notices[$ - 1] == SocialNotice(SocialResult.offline, "Bodil"));
    bodil = house.login(2);
    run(1);
    assert(bodil.others["Anna"].kind == RelationKind.friend && bodil.others["Anna"].isOnline);
    assert(anna.others["Bodil"].isOnline && anna.notices[$ - 1] == SocialNotice(SocialResult.online, "Bodil"));
    anna.send(Relate(Wish.part, "Bodil"));
    run();
    assert(!anna.others.length && !bodil.others.length && anna.notices[$ - 1].result == SocialResult.parted && !bodil.notices.length);
}

unittest // Whoever is ignored is not heard, not read and cannot ask. They learn it when they whisper, and nobody else does. It lasts over the next login.
{
    auto house = village;
    auto anna = house.login(1), bodil = house.login(2), carl = house.login(3);
    void run(double seconds = 0.2) { house.run(seconds, &anna, &bodil, &carl); }
    run(0.5);
    anna.send(Relate(Wish.ask, "Bodil"));
    run();
    anna.send(Relate(Wish.ignore, "Bodil"));
    run();
    assert(anna.others["Bodil"].kind == RelationKind.ignored && !bodil.others.length && bodil.results == [SocialResult.asks]);
    foreach (_; 0 .. 2)
    {
        anna.heard = bodil.heard = carl.heard = null;
        bodil.notices = null;
        bodil.send(say("hör du mig?"));
        bodil.send(Speak(SpeakKind.yell, null, "ANNA"));
        bodil.send(whisper("Anna", "hallå"));
        bodil.send(Relate(Wish.ask, "Anna"));
        run();
        assert(!anna.heard.length && carl.heard.length == 2 && bodil.heard.length == 2);
        assert(bodil.notices == [SocialNotice(SocialResult.ignoresYou, "Anna"), SocialNotice(SocialResult.ignoresYou, "Anna")], text(bodil.notices));
        assert(!bodil.others.length);
        anna.link.close();
        run();
        anna = house.login(1);
        run(0.5);
        assert(anna.others["Bodil"].kind == RelationKind.ignored);
    }
    anna.send(Relate(Wish.unignore, "Bodil"));
    run();
    bodil.send(say("nu då?"));
    run();
    assert(anna.words == ["say Bodil: nu då?"] && !anna.others.length);
}

unittest // Ten lines at once are heard and the eleventh is not, nor a whisper, for ten seconds. Coming back does not end it.
{
    auto house = village;
    auto anna = house.login(1), bodil = house.login(2);
    house.run(0.5, &anna, &bodil);
    foreach (i; 0 .. 12)
        anna.send(say(text("rad ", i)));
    anna.send(whisper("Bodil", "hej"));
    house.run(0.5, &anna, &bodil);
    assert(bodil.heard.length == 10 && anna.results == [SocialResult.silenced, SocialResult.silenced, SocialResult.silenced]);
    anna.link.close();
    house.run(0.5, &anna, &bodil);
    anna = house.login(1);
    bodil.send(Ping(1, 1));                     // or the gate believes that they are gone
    house.run(8, &anna, &bodil);
    anna.send(say("nu?"));
    house.run(0.1, &anna, &bodil);
    assert(bodil.heard.length == 10 && anna.results == [SocialResult.silenced]);
    house.run(1, &anna, &bodil);
    anna.send(say("nu!"));
    house.run(0.1, &anna, &bodil);
    assert(bodil.heard.length == 11);
}

unittest // A report has the last twenty lines that this server sent, and only of that one. A second one finds nothing new.
{
    auto house = village;
    auto anna = house.login(1), bodil = house.login(2), carl = house.login(3);
    void run(double seconds = 0.2) { house.run(seconds, &anna, &bodil, &carl); }
    run(0.5);
    anna.send(Report("Bodil"));
    run();
    assert(anna.results == [SocialResult.nothingHeard]);
    foreach (i; 0 .. 25)
    {
        bodil.send(say(text("rad ", i)));
        anna.send(Ping(i, i));
        carl.send(Ping(i, i));
        run(1.1);
    }
    carl.send(say("jag är snäll"));
    bodil.send(whisper("Anna", "du är dum"));
    run();
    anna.send(Report("bodil"));
    run();
    assert(anna.results[1 .. $] == [SocialResult.reported] && house.memory.reports.length == 1);
    const report = house.memory.reports[0];
    string expected;
    foreach (i; 6 .. 25)
        expected ~= text("say: rad ", i, "\n");
    assert(report.account == 1 && report.other == 2 && report.lines == expected ~ "whisper: du är dum\n", report.lines);
    anna.send(Report("Bodil"));
    run();
    assert(anna.results[$ - 1] == SocialResult.nothingHeard && house.memory.reports.length == 1);
}

unittest // What is nonsense is only told, and the database is not asked for a name that nobody can have
{
    auto house = village;
    auto anna = house.login(1), bodil = house.login(2);
    house.run(0.5, &anna, &bodil);
    foreach (one; [Relate(Wish.ask, "Anna"), Relate(Wish.ask, "Ingen"), Relate(Wish.part, "Bodil"), Relate(Wish.unignore, "Bodil"), Relate(Wish.ask, "a\0\nb")])
        anna.send(one);
    house.run(0.5, &anna, &bodil);
    assert(anna.notices == [SocialNotice(SocialResult.notFound, "A b"), SocialNotice(SocialResult.yourself, "Anna"), SocialNotice(SocialResult.notFound, "Ingen"),
        SocialNotice(SocialResult.notKnown, "Bodil"), SocialNotice(SocialResult.notKnown, "Bodil")], text(anna.notices));
    assert(!anna.others.length && !bodil.notices.length);
}

unittest // Whoever is ignored gets no message about it, and none when it ends. Asked and taken back over and over they read of it once in ten minutes
{
    auto house = village;
    auto anna = house.login(1), bodil = house.login(2);
    void run(double seconds = 0.4) { house.run(seconds, &anna, &bodil); }
    run(0.5);
    foreach (wish; [Wish.ignore, Wish.unignore])
    {
        anna.send(Relate(wish, "Bodil"));
        run();
    }
    assert(!bodil.got(Opcode.relationChanged) && !bodil.got(Opcode.socialNotice) && anna.got(Opcode.relationChanged) == 2);
    foreach (_; 0 .. 5)
    {
        anna.send(Relate(Wish.ask, "Bodil"));
        run();
        assert(bodil.others["Anna"].kind == RelationKind.asks);
        anna.send(Relate(Wish.part, "Bodil"));
        run();
        assert(!bodil.others.length);
    }
    assert(bodil.results == [SocialResult.asks]);
}

unittest // Eight wishes in one moment are answered in their order. Both ask at once: they are friends
{
    auto house = village;
    auto anna = house.login(1), bodil = house.login(2);
    house.run(0.5, &anna, &bodil);
    foreach (i; 0 .. 8)
        anna.send(Relate(i % 2 ? Wish.unignore : Wish.ignore, "Bodil"));
    house.run(0.5, &anna, &bodil);
    assert(anna.results.length == 8 && !anna.others.length, text(anna.results));
    foreach (i, result; anna.results)
        assert(result == (i % 2 ? SocialResult.unignored : SocialResult.ignored));
    house.run(2, &anna, &bodil);
    anna.send(Relate(Wish.ask, "Bodil"));
    bodil.send(Relate(Wish.ask, "Anna"));
    house.run(0.5, &anna, &bodil);
    assert(anna.others["Bodil"].kind == RelationKind.friend && bodil.others["Anna"].kind == RelationKind.friend);
}

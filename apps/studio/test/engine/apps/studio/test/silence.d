/// Lost replies and stalls on a real link.
module engine.apps.studio.test.silence;

import engine.apps.studio.test.online : Pair;
import engine.assets.content : Content;
import engine.core.input : Key;
import engine.core.math : length;
import engine.game.defs : ClassId, Tables;
import engine.game.rules : Rules;
import engine.protocol : GoodbyeReason;
import engine.server.areamaker : AreaMaker;
import engine.server.characters : Answer, Characters, Records, Request, SavingTables, Storage;
import engine.server.characters.memory : Memory;
import engine.server.entrants : Entrants;
import engine.server.parties : PartyTables;
import engine.server.gate : Admission, Gate, GateRules;
import engine.server.whereabouts : Whereabouts;

unittest // The server says nothing: the player learns it after 3 s, and after 10 s it is over. A pause of one's own does not count.
{
    auto pair = new Pair(false);
    auto fight = pair.windows[1];
    string last;
    fight.tell = (line) { last = line; };
    void alone(uint steps)
    {
        foreach (_; 0 .. steps)
            fight.advance(1.0 / 60, [1600, 900]);
    }
    fight.advance(20, [1600, 900]);
    alone(150);
    assert(last != "the server does not answer");
    alone(40);
    assert(last == "the server does not answer" && !pair.connections[1].stopped.length);
    alone(400);
    assert(!pair.connections[1].stopped.length);
    alone(20);
    assert(pair.connections[1].stopped == "the server does not answer");
}

unittest // The server stands still for five seconds: both stay, and walk on with what they press then.
{
    auto pair = new Pair(false);
    pair.key(1, Key.w);
    pair.run(10);
    foreach (_; 0 .. 300)
        foreach (fight; pair.windows)
            fight.advance(1.0 / 60, [1600, 900]);
    pair.steps += 300;
    pair.run(60);
    foreach (connection; pair.connections)
        assert(!connection.stopped.length && !connection.client.isQuiet);
    pair.key(1, Key.w, false);
    pair.run(30);
    const there = pair.connections[0].view.world.units[1].body_.position;
    const here = pair.connections[1].view.world.units[1].body_.position;
    pair.run(30);
    const later = pair.connections[0].view.world.units[1].body_.position;
    assert(length(there - later) < 0.01 && length(here - later) < 0.1);
}

/// Knows the number of the start, and then nobody answers.
private final class Gone : Records
{
    private Memory memory;
    private bool isGone;

    this() { memory = new Memory; }

    void ask(const Request request) { memory.ask(request); }

    bool next(out Answer answer)
    {
        if (isGone || !memory.next(answer))
            return false;
        return isGone = true;
    }
}

unittest // The database goes away and the first one logs in: they are told after 10 s, though their client hears the server all the time. Whoever comes when it is known hears it at once
{
    enum text = "the server cannot save right now, try again later";
    auto pair = new Pair(false);
    const content = Content.named("../..", "");
    auto characters = new Characters(new Gone, 80, content.load!SavingTables.saving[0]);
    auto matches = pair.matches = new Whereabouts(new AreaMaker(new Rules(content.load!Tables), 1, null, 1), characters, Entrants.init, content.load!PartyTables.partyRules[0]);
    pair.gate = new Gate(GateRules.init, (const(ubyte)[] ticket) => Admission(true, 1));
    pair.gate.poll(pair.seconds, _ => 0);           // it has the same clock
    /// Steps from the login until the client stops, and what it says.
    uint login()
    {
        const from = pair.steps;
        pair.reconnect(1);
        while (!pair.connections[1].stopped.length)
            pair.run(1);
        assert(pair.connections[1].stopped == text && pair.connections[1].client.welcome.session && !pair.connections[1].client.isListed, pair.connections[1].stopped);
        return pair.steps - from;
    }
    const first = login();
    assert(first > 10 * 60 - 2 && first < 11 * 60);
    assert(characters.storage == Storage.away && login() == 40);        // reconnect does not look sooner
}

unittest // The server cannot save, and says so in words
{
    auto pair = new Pair(false);
    pair.run(10);
    pair.gate.dismiss(pair.connections[1].client.welcome.session, GoodbyeReason.noStorage);
    pair.run(5);
    assert(pair.connections[1].stopped == "the server cannot save right now, try again later" && !pair.connections[0].stopped.length);
}

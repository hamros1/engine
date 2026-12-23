/// Lost replies and stalls on a real link.
module engine.apps.studio.test.silence;

import engine.apps.studio.test.online : Pair;
import engine.core.input : Key;
import engine.core.math : length;
import engine.protocol : GoodbyeReason;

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

unittest // The server cannot save, and says so in words
{
    auto pair = new Pair(false);
    pair.run(10);
    pair.gate.dismiss(pair.connections[1].client.welcome.session, GoodbyeReason.noStorage);
    pair.run(5);
    assert(pair.connections[1].stopped == "the server cannot save right now, try again later" && !pair.connections[0].stopped.length);
}

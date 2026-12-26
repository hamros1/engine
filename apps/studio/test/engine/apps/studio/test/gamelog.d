/// What the game writes for us to find a fault by, in an online fight in which people also write to each other.
module engine.apps.studio.test.gamelog;

import engine.apps.studio.test.chatting : Talkers;
import engine.apps.studio.test.yard : Yard;
import engine.core.input : Key;
import std.algorithm : any, canFind, startsWith;
import std.conv : text;
import std.string : toLower;

unittest // both hit each other and both write: nobody's name is told, no word of the chat and no path or address
{
    auto t = new Talkers(false, Yard.none);
    string[] told;
    foreach (window; t.pair.windows)
        window.tell = (line) { told ~= line; };
    t.writes(0, "meet me at the bridge");
    t.writes(1, "/w First of course");
    assert(t.reads(1, "First says: meet me at the bridge"), text(t.chat(1).all));
    foreach (round; 0 .. 12)
        foreach (key; [Key.tab, Key.digit1, Key.digit2, Key.digit3])
        {
            foreach (who; 0 .. 2)
                t.tap(who, key);
            t.run(30);
        }
    const others = told.any!(line => line.startsWith("unit ") && line.canFind(": ")), own = told.any!(line => line.startsWith("you "));
    assert(others && own, text(told));
    foreach (line; told)
        foreach (secret; ["first", "second", "bridge", "course", "127.0.0.1", "/", "\\", "@"])
            assert(!line.toLower.canFind(secret), line);
}

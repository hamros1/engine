/// Who only follows the blue flame gets there, also from beside the street and out of the stream: its bed is 2 yards deep, x from -16 to -8, with a ramp to the
/// west at y = 22 and one to the east at y = -22, and the bridge is at y = 0. The gate is at -52, 0.
module engine.apps.studio.test.walkedways;

import engine.apps.studio.test.guided : Road;
import engine.client.view.zones : groundAt;
import engine.core.input : Key;
import engine.core.math : length, Vec3;
import engine.protocol.party : PartyAct, PartyWish;
import std.conv : text;
import std.math : atan2;

unittest
{
    auto one = new Road;
    auto t = one.t;
    Vec3 at() { return one.at(0); }
    auto ref screen() { return t.pair.windows[0].screen; }
    void put(float x, float y)
    {
        auto world = one.server;
        const own = t.pair.connections[0].client.world.own;
        foreach (ref body_; world.units)
            if (length(body_.body_.position - own.shown) < 0.1f)
            {
                body_.body_.position = Vec3(x, y, groundAt(t.pair.windows[0].play.world.map, Vec3(x, y, 1)) + 0.05f);
                break;
            }
        t.run(60);
        assert(length(at - Vec3(x, y, at.z)) < 0.2f, text(at));
    }
    /// As a hand does it, which turns to the flame only twice a second. How often it went elsewhere meanwhile.
    uint follow(float x, float y, int seconds)
    {
        put(x, y);
        uint moves;
        Vec3 mark = screen.goals.mark.at;
        assert(screen.goals.mark.there);
        t.pair.key(0, Key.w);
        foreach (step; 0 .. seconds * 60)
        {
            const now = screen.goals.mark.at;
            if (length(now - mark) > 0.5f)
                moves++;
            mark = now;
            if (step % 30 == 0)
                t.pair.windows[0].play.actions.controls.restart(atan2(mark.y - at.y, mark.x - at.x));
            t.run(1);
            if (at.x < -49)
                break;
        }
        t.pair.key(0, Key.w, false);
        t.run(20);
        assert(at.x < -48.5f, text("from ", x, ", ", y, " to ", at, ", the flame at ", screen.goals.mark, " after ", moves));
        t.tap(0, Key.escape);
        t.pair.windows[0].display.closeWindows();
        return moves;
    }

    one.walk(0, Key.w, () => at.x > -33.5f);
    one.speak("Akari");
    t.run(180);
    t.presses(0, "Is there something I can do?");
    t.run(180);
    t.presses(0, "I will go");
    t.run(20);
    t.tap(0, Key.escape);

    // What is announced makes way at once for a question, as for a fight
    string said() { return t.pair.windows[0].display.windows.announcer.shown; }
    one.until(() => said.length > 0, "announced", 900);
    t.run(20);
    assert(said == "Go through the gate");
    t.pair.connections[1].send(PartyWish(PartyAct.invite, "First"));
    one.until(() => screen.question.words.length > 0, "asked", 60);
    t.run(2 + 21);                                          // 0.35 s on its way to the corner
    assert(screen.question.words.length && !said.length, said);
    t.run(600);

    // At 7 yards a second 68 yards along the street are 10 s, and out of the bed it is 14 + 12 + 45 or so. Before, the first four ended in the bed
    foreach (from; [[14f, 9f], [14f, -9f], [5f, 6f], [0f, -8f], [28f, 12f]])
    {
        const moves = follow(from[0], from[1], 20);
        assert(moves <= 8, text(from, moves));
    }
    foreach (from; [[-12f, 8f], [-12f, -8f], [-15f, -4f], [-9f, 30f]])
        follow(from[0], from[1], 40);
}

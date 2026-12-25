/// Experience in a battle that one may leave, on its real rows: 1,000 for whoever wins and 800 for whoever loses, but no more than 110 for a minute. PLANS.md, sections 39 and 70.
module engine.server.test.battlelevels;

import engine.core.time : toMs;
import engine.game.rounds : matchBegan;
import engine.protocol;
import engine.server.test.levelrules : levelRows;
import engine.server.test.seats : Field;
import std.algorithm : all;
import std.conv : text;

unittest // Whoever leaves and does not come back gets nothing, though a computer plays on as their unit. Whoever comes back in time gets what the others get
{
    foreach (comesBack; [false, true])
    {
        auto t = Field(2, 1, levelRows);
        t.begin;
        auto world = t.world(1);
        const match = t.guests[0].area.matchId;
        t.leave(0);
        t.run(5);
        if (comesBack)
        {
            t.guests[0].send(TakeSeat(match));
            t.run(0.1);
            assert(t.guests[0].area.matchId == match);
        }
        t.run(comesBack ? 7 : 6.9);
        t.end(world);
        t.run(0.5);
        const most = cast(uint)(toMs(world.now - matchBegan(world)) * 110 / 60_000);
        assert(t.guests[1].gained.length == 1, text(t.guests[1].gained));
        assert(t.guests[0].gained.length == comesBack, text(comesBack, " ", most, " ", t.guests[0].gained, t.guests[1].gained));
        assert(most > 10 && most < 60, text(most, t.guests[1].gained));
    }
}

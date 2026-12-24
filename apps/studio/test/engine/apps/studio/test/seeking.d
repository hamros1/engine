/// Two windows play one match for a rating: they choose it, say that they are ready, and read what it did to their rating.
module engine.apps.studio.test.seeking;

import engine.apps.studio.test.clicks : unit;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.yard : click, sayReady, seek, Yard;
import engine.game.damage : apply, Hit;
import engine.game.defs : School, Schools;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.uimodel.views : RatingView;
import std.conv : text;

unittest
{
    foreach (slow; [false, true])
    {
        auto pair = new Pair(slow, yard: Yard.empty);
        pair.run(40);
        auto screen(size_t who) { return pair.windows[who].screen; }
        bool isOpen() { return pair.windows[0].display.windows.seeking.isOpen; }
        void button() { click(pair, 0, 800, 40 * unit); pair.run(2); }
        button();
        assert(isOpen);
        button();
        assert(!isOpen);                        // the same button closes it, and nothing was asked for
        pair.run(30);
        assert(!screen(0).seek.on && !screen(0).seek.ratings.length);

        seek(pair, 0, 0, true);
        pair.run(30);
        assert(screen(0).seek.on && !isOpen);
        button();                               // the same button ends the search
        pair.run(30);
        assert(!screen(0).seek.on && !isOpen);
        seek(pair, 0, 0, true);
        seek(pair, 1, 0, true);
        pair.run(60);
        sayReady(pair);
        pair.run(90);
        assert(pair.matches.count == 1, text(slow));

        auto world = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
        const first = world.units[0].id, second = world.units[1].id;
        Hit hit = {source: second, target: first, amount: 1_000_000, schools: Schools(School.nature)};
        apply(world, hit);
        pair.run(250);
        size_t won, lost;
        foreach (window; pair.windows)
        {
            assert(window.display.recap.isOpen);
            won += window.display.recap.rating == "1 against 1: 1500 to 1662";
            lost += window.display.recap.rating == "1 against 1: 1500 to 1338";
        }
        assert(won == 1 && lost == 1, text(pair.windows[0].display.recap.rating, pair.windows[1].display.recap.rating));
        pair.run(12 * 60);                      // back in the village
        assert(pair.matches.count == 0 && screen(0).seek.there);
        const own = screen(0).seek.ratings, other = screen(1).seek.ratings;
        assert(own.length == 1 && other.length == 1 && own[0].size == 1 && own[0].rating + other[0].rating == 3000 && own[0].rating != 1500);
    }
}

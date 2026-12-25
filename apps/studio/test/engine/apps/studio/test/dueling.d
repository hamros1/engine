/// Duels through real windows: two who fight, and somebody behind the fence who sees it all. Over a good line the first
/// arrives at the gate, -42, 0, the second by the bridge, -20, 1.5, and the third by the pond, -5, 6. Over a slow one the third is first, then the first is by
/// the pond and the second at the stairs, 19, 1.5. The ring is 40 yards from 0, 44 on, and its two begin at 8, 64 and 32, 64.
module engine.apps.studio.test.dueling;

import engine.apps.studio.test.chatting : Talkers;
import engine.apps.studio.test.yard : Yard;
import engine.core.input : Key;
import engine.core.math : length, Vec3;
import engine.game.defs : ClassId;
import engine.protocol;
import std.algorithm : min;
import std.conv : text;

private Vec3 at(Talkers t, size_t who) { return t.pair.connections[who].client.world.own.shown; }

private void walk(Talkers t, size_t who, Key key, scope bool delegate() there)
{
    t.pair.key(who, key);
    foreach (_; 0 .. 60 * 20)
    {
        if (there())
            break;
        t.run(1);
    }
    t.pair.key(who, key, false);
    t.run(40);
    assert(there(), text(t.at(who)));
}

unittest // The first and the third fight, and the second looks on from the path: bars, blows and the end. Nothing goes dark on the way in and back
{
    foreach (slow; [false, true])
    {
        auto t = new Talkers(slow, Yard.lived, [ClassId(8), ClassId(3)]);
        foreach (connection; t.pair.connections)
            connection.loads = true;                        // as in the program: somebody would have to load a new map
        auto one = t.pair.connections[0], watcher = t.pair.connections[1], other = t.pair.standing[0];
        const village = one.client.world.area.matchId;
        t.writes(0, "/duel other");
        assert(t.reads(0, "Other is too far away."), text(t.pair.windows[0].display.windows.chat.all));
        if (slow)                                           // back, to the left, and west over the bridge
        {
            t.walk(0, Key.s, () => t.at(0).x > -2.5f);
            t.walk(0, Key.q, () => t.at(0).y < 0.5f);
            t.walk(0, Key.w, () => t.at(0).x < -34);
        }
        else
            t.walk(0, Key.w, () => t.at(0).x > -10);
        t.walk(1, Key.w, () => t.at(1).x > 23.5f);
        t.walk(1, Key.q, () => t.at(1).y > 38);
        assert(!t.pair.windows[1].screen.duel.there);

        t.writes(0, "/duel other");
        assert(t.reads(0, "You have requested a duel with Other."), text(t.pair.windows[0].display.windows.chat.all));
        Question asked;
        float left;
        assert(other.client.together.asks(asked, left) && asked.kind == QuestionKind.duel && asked.from == "First");
        const stood = t.at(0);
        other.send(AnswerQuestion(asked.number, true));
        string[] said;
        bool dark;
        void watch(uint steps)
        {
            foreach (_; 0 .. steps)
            {
                t.run(1);
                dark |= one.arriving || !one.ready && !one.goesOn;
                const now = t.pair.windows[0].display.banner.shown;
                if (now.length && (!said.length || said[$ - 1] != now))
                    said ~= now;
            }
        }
        watch(90);
        assert(!dark && one.client.world.area.matchId != village && one.client.world.area.map == 3 && one.client.world.hasMatch);
        assert(length(t.at(0) - Vec3(8, 64, 0)) < 0.1f && one.view.world.units.length == 2 && !t.pair.windows[0].screen.duel.there);
        auto bars() { return t.pair.windows[1].screen.duel; }
        assert(bars.there && bars.sides[0].name == "First" && bars.sides[1].name == "Other" && bars.sides[0].health == 1, text(bars, t.at(1)));
        assert(!watcher.client.world.hasMatch && watcher.playing);
        // What an earlier fight gave waits for whoever fights here and for whoever looks on
        foreach (line; [one, watcher])
            line.client.levels.gained ~= ExperienceGained(3, true, 400, Lessened.none, null, LevelRow(1, 0, 2000), LevelRow(1, 400, 2000));
        watch(2);
        foreach (window; t.pair.windows)
            assert(window.screen.advance.title.length && window.screen.advance.waits);
        while (!one.playing)
            watch(1);
        assert(said.length >= 3 && said[$ - 1] == "FIGHT!" && said[$ - 2] == "1", text(said));

        // A Seal lies there for whoever looks on too, under a number that the village never gives
        enum seal = 135;                                    // curse_sigil
        other.send(CastSpell(1, seal, one.client.world.area.you, cast(uint) other.client.world.latest.number));
        watch(60);
        assert(watcher.client.world.zones.length == 1 && watcher.client.world.zones.keys[0] > watchedZones, text(watcher.client.world.zones));

        // Nobody who looks on can choose one of them as an enemy, or reach them
        t.pair.key(1, Key.tab);
        t.pair.key(1, Key.tab, false);
        t.run(2);
        assert(!t.pair.windows[1].screen.target.there);
        t.pair.key(0, Key.w);                               // 24 yards, and it stops at the other's body or runs past
        float least = 1;
        foreach (now; 0 .. 60 * 240)
        {
            if (one.client.world.match.phase == MatchPhase.over)
                break;
            const mine = t.at(0).x, theirs = one.view.world.units[1].body_.position.x;
            if (mine > theirs - 3)
                t.pair.key(0, Key.w, false);
            if (now % 30 == 0)
                foreach (key; [Key.tab, now % 60 ? Key.digit1 : Key.digit2])
                {
                    t.pair.key(0, key);
                    t.pair.key(0, key, false);
                }
            watch(1);
            // What the watcher sees is a moment old, but it is the same
            if (bars.there)
            {
                const left_ = one.client.world.units[one.view.number(one.view.world.units[1].id)].vitals.health;
                const seen = watcher.client.world.units[1002].vitals.health;
                assert(seen >= left_ || slow, text(seen, " ", left_));
                least = min(least, bars.sides[1].health);
                const place = watcher.client.world.units[1001].pose.position;
                assert(length(place - t.at(0)) < (slow ? 8 : 4), text(place, t.at(0)));
            }
        }
        assert(one.client.world.match.phase == MatchPhase.over && least < 1, text(least));
        watch(60);
        assert(bars.sides[1].health == 0 && said[$ - 1] == "VICTORY", text(said, bars));
        assert(t.reads(0, "First has won the duel.") && t.reads(1, "First has won the duel."));
        watch(60 * 7);
        assert(!dark && one.client.world.area.matchId == village && length(t.at(0) - stood) < 0.2f, text(t.at(0), stood));
        assert(!watcher.client.world.zones.length);
        foreach (window; t.pair.windows)
            assert(!window.screen.advance.waits);
        assert(!bars.there && one.view.world.units.length == watcher.view.world.units.length);
        foreach (id; watcher.client.world.units.byKey)
            assert(!isWatched(id));
    }
}

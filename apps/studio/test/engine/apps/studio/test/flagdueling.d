/// Duels around a flag through real windows, in the street of the village: two who fight and somebody who looks on. Where they arrive and walk is in dueling.d.
module engine.apps.studio.test.flagdueling;

import engine.apps.studio.test.chatting : Talkers;
import engine.apps.studio.test.yard : Yard;
import engine.core.input : Key;
import engine.core.math : length, Vec3;
import engine.game.defs : ClassId;
import engine.protocol;
import std.algorithm : canFind, find;
import std.conv : text;
import std.math : atan2;

private Vec3 at(Talkers t, size_t who) { return t.pair.connections[who].client.world.own.shown; }

private bool walk(Talkers t, size_t who, Key key, scope bool delegate() there, uint seconds = 20)
{
    t.pair.key(who, key);
    foreach (_; 0 .. 60 * seconds)
    {
        if (there())
            break;
        t.run(1);
    }
    t.pair.key(who, key, false);
    t.run(20);
    return there();
}

private void yes(Talkers t)
{
    auto other = t.pair.standing[0];
    Question asked;
    float left;
    assert(other.client.together.asks(asked, left) && asked.kind == QuestionKind.duel && asked.from == "First");
    other.send(AnswerQuestion(asked.number, true));
}

private void accept(Talkers t)
{
    t.yes;
    foreach (_; 0 .. 60 * 8)
        if (!t.pair.connections[0].client.world.hasMatch || !t.pair.connections[0].playing)
            t.run(1);
    assert(t.pair.connections[0].playing && t.pair.connections[0].client.world.area.mode == 5);
}

private Talkers street(bool slow)
{
    auto t = new Talkers(slow, Yard.flags, [ClassId(8), ClassId(3)]);
    foreach (connection; t.pair.connections)
        connection.loads = true;
    if (slow)
    {
        assert(t.walk(0, Key.s, () => t.at(0).x > -2.5f) && t.walk(0, Key.q, () => t.at(0).y < 0.5f) && t.walk(0, Key.w, () => t.at(0).x < -34));
    }
    else
        assert(t.walk(0, Key.w, () => t.at(0).x > -10));
    return t;
}

unittest // They stay where they stand and see who looks on, but cannot choose them. The end is at 1 health, and both stay there. Over a line of 100 ms too
{
    foreach (slow; [false, true])
    {
        auto t = street(slow);
        auto one = t.pair.connections[0], watcher = t.pair.connections[1], other = t.pair.standing[0];
        const village = one.client.world.area.matchId;
        t.writes(0, "/duel other");
        assert(t.reads(0, "You have requested a duel with Other."), text(t.pair.windows[0].display.windows.chat.all));
        assert(watcher.client.world.flags.length == 1 && one.client.world.flags.length == 1);
        const stood = t.at(0);
        t.accept;
        assert(one.client.world.area.map == 3 && length(t.at(0) - stood) < 0.3f, text(t.at(0), stood));
        assert(one.client.world.flags.values[0].yours && !watcher.client.world.flags.values[0].yours);
        // everybody but the two is pale and out of reach: Second, Fourth and the people of the village
        uint around;
        bool[string] names;
        foreach (ref unit; one.view.world.units)
        {
            around += unit.apart;
            names[one.client.world.units[one.view.number(unit.id)].name] = unit.apart;
        }
        assert(around == one.view.world.units.length - 2 && names["Second"] && names["Fourth"] && !names["Other"], text(names));
        assert(!t.pair.windows[0].screen.boss.there && t.pair.windows[0].screen.plates.length <= 1 && !t.pair.windows[0].screen.enemies.length && !t.pair.windows[0].screen.names.length);
        assert(t.pair.windows[1].screen.duel.there || length(t.at(1) - stood) > 60);
        foreach (ref unit; one.view.world.units)
            if (!unit.apart && unit.id != one.view.own)
                t.pair.windows[0].play.actions.controls.facing = atan2(unit.body_.position.y - t.at(0).y, unit.body_.position.x - t.at(0).x);
        t.pair.key(0, Key.w);
        foreach (now; 0 .. 60 * 240)
        {
            if (one.client.world.match.phase == MatchPhase.over)
                break;
            foreach (ref unit; one.view.world.units)
                if (!unit.apart && unit.id != one.view.own && length(unit.body_.position - t.at(0)) < 4)
                    t.pair.key(0, Key.w, false);
            if (now % 30 == 0)
                foreach (key; [Key.tab, now % 60 ? Key.digit1 : Key.digit2])
                {
                    t.pair.key(0, key);
                    t.pair.key(0, key, false);
                }
            t.run(1);
            const target = one.view.number(t.pair.windows[0].play.targeting.target);
            assert(!isWatched(target));
        }
        assert(one.client.world.match.phase == MatchPhase.over);
        const ended = t.at(0);
        t.run(60);
        assert(t.reads(0, "First has defeated Other in a duel.") && t.reads(1, "First has defeated Other in a duel."), text(t.pair.windows[1].display.windows.chat.all));
        bool kneels;
        foreach (ref unit; watcher.view.world.units)
            kneels |= unit.yielded && !unit.alive && unit.health == 1;
        assert(kneels);
        t.run(60 * 4);
        assert(one.client.world.area.matchId == village && length(t.at(0) - ended) < 0.5f, text(t.at(0), ended));
        assert(!one.client.world.flags.length && !watcher.client.world.flags.length);
        foreach (id; watcher.client.world.units.byKey)
            assert(!isWatched(id));
    }
}

unittest // Second runs past, 7 yards a second, and whoever fights sees it as evenly while it counts down, while they fight and when it is over. And is nobody's enemy
{
    auto t = street(false);
    auto one = t.pair.connections[0], other = t.pair.standing[0];
    t.writes(0, "/duel other");
    t.yes;
    t.pair.key(1, Key.w);
    t.run(60);
    float second() { return one.view.world.unit(one.view.local(one.client.world.units.byKeyValue.find!(row => row.value.name == "Second").front.key)).body_.position.x; }
    float before = second;
    bool[MatchPhase.max + 1] phases;
    foreach (step; 0 .. 60 * 5)
    {
        if (step == 60 * 3)
            one.send(Forfeit());
        t.run(1);
        const now = second;
        phases[one.client.world.match.phase] = true;
        assert(now - before > 0.08f && now - before < 0.16f, text(step, " ", one.client.world.match.phase, " ", before, " ", now));
        before = now;
    }
    assert(phases[MatchPhase.waiting] && phases[MatchPhase.running] && phases[MatchPhase.over]);
    foreach (who; [one, other])
        foreach (id, ref unit; who.client.world.units)
            if (isWatched(id))
                assert(unit.side == who.client.world.units[who.client.world.area.you].side, unit.name);
}

unittest // Whoever leaves reads how long they have, and has fled. And /forfeit
{
    auto t = street(false);
    auto one = t.pair.connections[0];
    t.writes(0, "/duel other");
    t.accept;
    assert(!t.pair.windows[0].screen.back.there);
    t.walk(0, Key.w, () => t.at(0).x > 23.5f);
    assert(t.walk(0, Key.q, () => t.pair.windows[0].screen.back.there), text(t.at(0)));
    assert(t.pair.windows[0].screen.back.left < 10, text(t.at(0)));
    t.run(60 * 11);
    assert(t.reads(1, "First has fled from Other in a duel."), text(t.pair.windows[1].display.windows.chat.all, t.at(0)));
    t.run(60 * 4);
    assert(one.client.world.area.mode == 0 && t.at(0).y > 25, text(t.at(0)));

    auto again = street(false);
    again.writes(0, "/duel other");
    again.accept;
    again.writes(0, "/forfeit");
    assert(again.reads(1, "Other has defeated First in a duel."), text(again.pair.windows[1].display.windows.chat.all));
}

unittest // Return, 40% of 420,000, comes before the end: the first fatal blow uses it up, and the second one ends it at 1
{
    import engine.apps.studio.test.rows : even;
    import engine.assets.content : Content;
    import engine.game.damage : apply, Hit;
    import engine.game.defs : ModeId, School, Schools, SpellId, Tables, Yielded;
    import engine.game.launch : trigger;
    import engine.game.mapdata : buildCollision, MapTables;
    import engine.game.rules : Rules;
    import engine.game.unit : Body, UnitId;
    import engine.game.world : World;

    const content = Content.named("../..", "free");
    auto world = new World(new Rules(even(content.load!Tables)), buildCollision(content.at.load!MapTables), ModeId(5), 1);
    const one = world.spawn(ClassId(8), 80, 0, Body(Vec3(-3, -3, 0), 0)), two = world.spawn(ClassId(9), 80, 1, Body(Vec3(0, -3, 0), 3));
    trigger(world, world.unit(two), SpellId(162), two);
    Hit blow = {source: one, target: two, schools: Schools(School.holy), amount: 2_000_000};
    apply(world, blow);
    assert(world.unit(two).alive && world.unit(two).health == 168_000 && !world.unit(two).yielded, text(world.unit(two).health));
    apply(world, blow);
    assert(!world.unit(two).alive && world.unit(two).health == 1 && world.unit(two).yielded == Yielded.beaten);
}

unittest // They go through the red door just as the duel begins, and the server lets them go nowhere: the way home is not offered, and after the duel the door is where it was
{
    auto t = street(false);
    auto one = t.pair.connections[0];
    auto menu = t.pair.windows[0].display.menu;
    t.writes(0, "/duel other");
    t.yes;
    one.send(VisitWorld());
    foreach (_; 0 .. 60 * 8)
    {
        t.run(1);
        assert(!one.worlds.isThere && !menu.mayGoHome);
    }
    one.send(VisitWorld());
    t.run(30);
    assert(!one.worlds.isThere && t.pair.windows[0].display.errorShown == "You may not do this here", t.pair.windows[0].display.errorShown);
    assert(one.client.world.area.mode == 5 && !menu.mayEnterWorld);
    t.writes(0, "/forfeit");
    foreach (_; 0 .. 60 * 20)
        if (one.client.world.hasMatch || !one.playing)
            t.run(1);
    t.run(5);
    assert(!one.worlds.isThere && !menu.mayGoHome && menu.mayEnterWorld);
}

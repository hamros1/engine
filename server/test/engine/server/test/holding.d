/// What players are told where a place is held and the fallen come back. The first round is fought from step 481.
module engine.server.test.holding;

import engine.core.math : Vec3;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.rules : Rules;
import engine.game.unit : Body, UnitId;
import engine.game.world : World;
import engine.protocol;
import engine.server.area : Area, Seat;
import engine.server.test.support;
import std.algorithm : count;
import std.conv : text;

private enum hold = ModeId(4);
private enum third = UnitId(3);

private struct Match
{
    Area area;
    Client[3] clients;

    static Match open()
    {
        auto kind = areaRows.kinds[0];
        kind.startMs = 0;
        const seats = [Seat("Erna", mage, 80, 0, Body(Vec3(-50, 0, 0), 0)), Seat("Bo", rogue, 80, 1, Body(Vec3(50, 0, 0), 3)), Seat("Eva", mage, 80, 1, Body(Vec3(50, 2, 0), 3))];
        Match made = {area: new Area(kind, new Rules(withoutLuck), flatGround, hold, 7, 8, seats, 1)};
        foreach (i; 0 .. 3)
            made.area.enter(UnitId(i + 1));
        return made;
    }

    void pass(uint steps)
    {
        foreach (_; 0 .. steps)
        {
            area.advance();
            foreach (i, ref client; clients)
                client.read(area, UnitId(cast(uint) i + 1));
        }
    }

    World world() { return cast(World) area.state; }

    void kill(UnitId who)
    {
        Hit hit = {source: who, target: who, schools: Schools(School.fire), amount: 1e8};
        apply(world, hit);
    }
}

unittest // Whose the point is, from 255 to theirs after 600 steps. The bar is told at most every twelfth step
{
    auto game = Match.open;
    game.pass(480);
    assert(game.clients[1].point.holder == 255 && game.clients[1].point.taker == 255 && !game.clients[1].point.bar);
    game.world.unit(first).body_.position = Vec3.init;
    foreach (ref client; game.clients)
        client.forget();
    game.pass(300);
    assert(game.clients[1].point.taker == 0 && game.clients[1].point.bar >= 122 && game.clients[1].point.bar <= 127, text(game.clients[1].point));      // 255 / 2, no older than 12 steps
    const told = game.clients[1].log.count("PointState");
    assert(told >= 24 && told <= 26, text(told));
    game.pass(300);
    assert(game.clients[1].point.holder == 0 && game.clients[1].point.bar == 255);
    game.pass(60);
    assert(game.clients[1].point.percent == [1] && game.clients[0].point == game.clients[1].point);
}

unittest // Whoever falls hears how long it takes. They come back as somebody else: to themselves everything anew, and to the others a new unit under the old number
{
    auto game = Match.open;
    game.pass(500);
    game.world.unit(second).body_.position = Vec3(-30, 0, 0);
    game.kill(second);
    foreach (ref client; game.clients)
        client.forget();
    game.pass(1);
    assert(game.clients[1].returning == Returning(501, 10_000, rogue.value, true) && !game.clients[0].returning.ms);
    game.area.receive(second, ChooseClass(mage.value));
    game.pass(60);
    assert(game.clients[1].returning == Returning(502, 9_983, mage.value, true), text(game.clients[1].returning));      // 599 steps of 1/60 s, rounded down
    assert(game.clients[0].units[2].spawned.definition == rogue.value && !game.clients[0].units[2].vitals.health);
    game.pass(539);
    assert(!game.area.state.unit(second).alive);
    foreach (ref client; game.clients)
        client.forget();
    game.pass(1);
    foreach (i, ref client; game.clients)
    {
        assert(client.log.count("EnterArea") == (i == 1), text(i, client.log));
        assert(client.log.count("SpawnUnit") == (i == 1 ? 3 : 1) && client.log.count("RemoveUnit") == (i != 1), text(i, client.log));
        const seen = &client.units[2];
        assert(seen.spawned.definition == mage.value && seen.vitals.health == game.area.state.unit(second).health && seen.vitals.health > 0);
    }
    // the abilities of the new class have their cooldowns told
    game.area.receive(second, CastSpell(1, spell("ice_barrier"), 2, 0));
    game.pass(2);
    assert(game.clients[1].answers.length == 1 && game.clients[1].answers[0].result == CastResult.done && game.clients[1].answers[0].cooldownMs, text(game.clients[1].answers));
}

unittest // At one's own start it is at once, and in the middle of the map nothing happens
{
    auto game = Match.open;
    game.pass(500);
    game.area.receive(first, ChooseClass(rogue.value));
    game.pass(1);
    assert(game.clients[1].units[1].spawned.definition == rogue.value && game.clients[0].units[1].spawned.definition == rogue.value);
    game.world.unit(first).body_.position = Vec3.init;
    game.area.receive(first, ChooseClass(mage.value));
    game.pass(1);
    assert(game.area.state.unit(first).class_ == rogue);
}

unittest // The round is won while somebody lies dead. In the pause of 2 s they have no time to wait, but may choose, and hear as whom they come back
{
    auto game = Match.open;
    game.pass(500);
    game.world.holding.holder = 0;
    game.world.holding.held = [5_998];                          // of 6,000
    game.kill(second);
    game.pass(1);
    assert(game.clients[1].returning == Returning(501, 10_000, rogue.value, true));
    game.pass(1);
    assert(game.area.state.rounds.won == [1] && game.area.state.rounds.number == 2);
    game.pass(1);
    assert(game.clients[1].returning == Returning(502, 0, rogue.value, true), text(game.clients[1].returning));
    game.area.receive(second, ChooseClass(mage.value));
    game.pass(1);
    assert(game.clients[1].returning == Returning(504, 0, mage.value, true), text(game.clients[1].returning));
    assert(!game.clients[0].returning.mayChange);               // whoever lives waits for the break
    game.pass(118);
    assert(!game.area.state.unit(second).alive);
    game.pass(2);
    assert(game.area.state.unit(second).alive && game.area.state.unit(second).class_ == mage);
    assert(!game.clients[1].returning.class_ && game.clients[1].returning.mayChange && game.clients[0].returning.mayChange);
}

unittest // The line is lost in the middle of the match. Whoever comes back is the same unit, also when it is dead, and hears of the point, of their time and of their choice
{
    foreach (dies; [false, true])
    {
        auto game = Match.open;
        game.pass(500);
        game.world.unit(second).body_.position = Vec3(3, 0, 0);
        game.pass(60);
        if (dies)
            game.kill(second);
        game.pass(1);
        if (dies)
        {
            game.area.receive(second, ChooseClass(mage.value));
            game.pass(1);
        }
        game.area.leave(second);
        game.clients[1] = Client.init;
        game.pass(300);
        assert(!game.clients[1].log.length && game.area.state.unit(second).alive == !dies);
        game.area.enter(second);
        game.pass(1);
        const back = &game.clients[1];
        assert(back.area.you == 2 && back.units.length == 3 && back.units[2].spawned.definition == rogue.value && !back.units[2].vitals.health == dies, text(back.log));
        assert(back.point.taker == 1 && back.point.bar);
        if (!dies)
        {
            assert(!back.returning.ms && !back.returning.class_ && !back.returning.mayChange);
            continue;
        }
        // 600 steps in all, and 301 of them have gone since the first: 298 are left
        assert(back.returning == Returning(863, 4_966, mage.value, true), text(back.returning));
        game.pass(298);
        assert(game.area.state.unit(second).alive && game.clients[1].units[2].spawned.definition == mage.value && game.clients[1].units[2].spawned.health);
    }
}

/// Whoever falls in the very step in which Narai falls has won: the rules decide it, the server saves it and pays for it, and the windows say so. Both fall by real blows.
module engine.apps.studio.test.lastblow;

import core.sync.semaphore : Semaphore;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.talking : everyBody;
import engine.apps.studio.test.taught : born, Evening, village;
import engine.assets.content : Content;
import engine.client.hud : Spot;
import engine.game.defs : SpellId, Stat;
import engine.game.launch : trigger;
import engine.game.lessons : lessonOf;
import engine.game.unit : UnitId;
import engine.protocol : PartyAct, PartyWish;
import engine.protocol.party : Question, QuestionKind;
import engine.store : Database;
import engine.store.testing : TestDatabase;
import std.algorithm : countUntil, map;
import std.array : array;
import std.conv : text;

unittest // One of two is dead for three seconds when a poison takes the other, and another poison Narai, in one step. It is a win for both, with all that belongs to one
{
    auto made = TestDatabase.made("../..");
    if (!made)
        return;
    scope (exit)
        made.drop();
    auto rest = new Semaphore;
    born(made.address, rest);
    const content = Content.named("../..", "free");
    auto t = new Evening(made.address, content, everyBody(content, content.load!LookTables), rest);
    scope (exit)
        t.close();
    t.line(0).send(PartyWish(PartyAct.invite, "Second"));
    t.run(60);
    t.click(1, Spot.Kind.question, 0);
    t.go(1);

    auto world = t.world;
    UnitId[] players, enemies;
    foreach (ref unit; world.units)
        (unit.side ? enemies : players) ~= unit.id;
    assert(players.length == 2 && enemies.length == 1);
    const enemy = enemies[0], dies = players[0], last = players[1];
    SpellId spell(string name) { return world.rules.tables.spells[content.namesIn("spells").countUntil(name)].id; }
    // Each of them wounds every 3 s, which is 180 steps, and all begin in this one
    trigger(world, world.unit(enemy), spell("living_weapon_infest"), dies);
    trigger(world, world.unit(enemy), spell("machine_virus"), last);
    trigger(world, world.unit(last), spell("living_weapon_infest"), enemy);
    uint[UnitId] fell;
    foreach (uint n; 1 .. 60 * 10)
    {
        if (n % 60 == 1)
            trigger(world, world.unit(enemy), lessonOf(world, world.unit(enemy)).broken, enemy);       // he is open, and does nothing
        foreach (ref unit; world.units)
            if (unit.alive)
                unit.health = n < 170 || n < 350 && unit.id != dies ? cast(int) unit.stat(Stat.maxHealth) : 1;
        t.run(1);
        foreach (ref unit; world.units)
            if (!unit.alive && unit.id !in fell)
                fell[unit.id] = n;
        if (world.ended)
            break;
    }
    assert(fell.length == 3 && fell[last] == fell[enemy] && fell[enemy] - fell[dies] == 180, text(fell));

    // Over the picture at the end a question can be answered: a click on No, 64 beside the middle of the paper and 31 above its lower edge
    auto window = t.pair.windows[0];
    t.until({ return window.play.finish.runs; }, "the finish");
    t.line(0).client.together.ask(Question(900_001, QuestionKind.party, "Bo", 60));
    t.run(30);
    assert(window.play.finish.runs && window.screen.question.words == "Bo invites you to a group.", window.screen.question.words);
    const box = window.display.asks, one = (box.w - box.y) / 88;
    t.press(0, [(box.x + box.z) / 2 + 64 * one, box.w - 31 * one]);
    assert(!window.screen.question.words.length && !t.line(0).client.together.waiting);

    t.end(false, false);                                                // the finish, MISSION DONE, home, and what it gave
    foreach (who; 0 .. 2)
    {
        const own = t.line(who).client.deeds.own.all[0];
        assert(own.isWon && own.friends == 1 && own.marks == 2 + 2, text(own));        // two phases, and a friend who had never won it
        t.until({ return t.has(who, "Shrine Collar") == 1; }, "the piece");
        assert(t.line(who).client.world.area.map == village);
    }
    foreach (who; 0 .. 2)
        assert(t.world.unit(t.world.at(t.line(who).client.world.area.you)).alive);
    auto database = new Database(made.address);
    scope (exit)
        database.close();
    uint number(string sql) { return database.run(sql).get!uint(0, 0); }
    assert(number("select count(*) from form_fights where won and is_new") == 2 && number("select count(*) from form_fights") == 2);
    assert(number("select count(*) from missions_done") == 2 && number("select count(*) from first_winners") == 2);
}

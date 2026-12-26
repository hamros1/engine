/// The mission The oil cart with its real rows, from the first word to the lantern across from the lamp post, played by the computer's players. One of three falls on the way.
module engine.apps.studio.test.wholeroad;

import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.yard : placesOf;
import engine.assets.content : Content;
import engine.core.math : Vec3;
import engine.core.random : Random;
import engine.game.defs;
import engine.game.mapdata : buildCollision, standingAt;
import engine.game.events : CastFailure;
import engine.game.minds : mindOf;
import engine.game.mission;
import engine.game.objects : Objects;
import engine.game.partner : Partner;
import engine.game.rules : Rules;
import engine.game.step;
import engine.game.unit;
import engine.game.world : Verdict, World;
import engine.server.arearows : AreaTables;
import engine.server.people : PeopleTables;
import std.algorithm : any, countUntil, map;
import std.array : array;
import std.conv : text;
import std.range : iota;

unittest // Eight stages, a question, two robbers. The lantern stays shut until the last stage, and then takes 1 s. Whoever lies there when the first one falls stands up beside Hotaru, and the prize is a lantern
{
    const content = Content.named("../..", "free");
    const looks = content.load!LookTables;
    const rules = new Rules(content.load!Tables);
    auto rows = content.load!AreaTables;
    const area = rows.areas[content.namesIn("areas").countUntil("old_road")];
    const places = placesOf(content, rows, area.map);
    const plan = new const MissionPlan(content.load!MissionTables, area.mission, places);
    assert(!plan.problem, plan.problem);
    assert(plan.def.look && plan.stages.map!(row => row.rank).array == [Rank.C, Rank.C, Rank.C, Rank.C, Rank.B, Rank.B, Rank.B, Rank.B]);
    const names = content.namesIn("classes");
    auto world = new World(rules, buildCollision(places), area.mode, 3);
    UnitId[] players;
    Partner[UnitId] minds;
    foreach (i, name; ["living_weapon_melee", "machine_caster", "living_weapon_healer"])
    {
        const class_ = looks.classes[names.countUntil(name)].id;
        players ~= world.spawn(class_, 80, 0, standingAt(places, "start"));
        minds[players[$ - 1]] = Partner(true, mindOf(looks, class_, rules, Random(i + 1)));
    }
    auto mission = new Mission(*plan, players);
    foreach (player; players)
        mission.hasConnection(player, true);
    auto objects = Objects(content.load!PeopleTables.thingsOn(area.map, places));
    const lantern = plan.goals[$ - 1].object;
    uint sinceLast;
    UnitId[] foes;
    uint[] stages;
    bool hasFallen, stoodUp;
    foreach (now; 0 .. 60 * 300)
    {
        if (world.ended)
            break;
        foreach (row; mission.due.dup)
        {
            const person = mission.plan.person(row.person);
            const who = world.spawn(person.class_, person.level, row.side, mission.placeOf(row), mission.givenTo(row));
            if (row.task == Task.fight)
            {
                foes ~= who;
                minds[who] = Partner(true, mindOf(looks, person.class_, rules, Random(row.id)), row.aim, mission.ward);
            }
            mission.came(row, who);
        }
        const fights = foes.any!(foe => world.unit(foe).alive);
        if (fights && !hasFallen)
        {
            world.unit(players[1]).health = 0;
            world.unit(players[1]).alive = false;
            hasFallen = true;
        }
        stoodUp |= mission.before(world) == [players[1]];
        Command[] commands;
        foreach (ref unit; world.units)
        {
            if (mission.escorts(unit.id))
                commands ~= Command(unit.id, typeof(Command.action)(mission.next(world, unit.id)));
            else if (unit.alive && (fights || foes.any!(foe => foe == unit.id)))
                commands ~= minds[unit.id].think(world, unit.id);
            else if (unit.alive && mission.stage.order < 8)     // the players walk beside the cart
            {
                unit.body_.position = world.unit(mission.ward).body_.position + Vec3(-3, unit.id.place * 2.0f - 4, 0.05f);
                unit.body_.velocity = Vec3.init;
            }
        }
        objects.close(id => mission.isClosed(id));
        if (mission.stage.order == 8)
        {
            if (!sinceLast++)
                world.unit(players[0]).body_.position = standingAt(places, "lantern").position + Vec3(-2, 0, 0.05f);
            if (sinceLast == 60)
                assert(objects.use(world, players[0], lantern) == CastFailure.none);
        }
        else
            assert(objects.use(world, players[0], lantern) == CastFailure.badTarget);
        objects.command(world, commands);
        step(world, commands);
        foreach (used; objects.after(world))
            mission.use(used);
        mission.after(world);
        if (now == 30)
            mission.hear(mission.ward);
        if (!stages.length || stages[$ - 1] != mission.stage.order)
            stages ~= mission.stage.order;
        uint left;
        if (mission.asks(world, left))
            foreach (player; players)
                mission.answer(player, true);
    }
    assert(world.ended && mission.outcome == Verdict.won, text(mission.outcome, " at ", stages));
    assert(stages == [1, 2, 3, 4, 5, 6, 7, 8] && foes.length == 2 && hasFallen && stoodUp);
    // After a second of standing the opening of 60 steps, or up to 64 as long as the curse of the fight still slows it by 6 in 100, and one step to count it
    assert(sinceLast >= 60 + 60 + 1 && sinceLast <= 60 + 64 + 1, text(sinceLast));
}

unittest // Two meet the robbers as weak as one does, 40 in 100 less health, and three stronger ones
{
    const content = Content.named("../..", "free");
    auto rows = content.load!AreaTables;
    const area = rows.areas[content.namesIn("areas").countUntil("old_road")];
    const plan = new const MissionPlan(content.load!MissionTables, area.mission, placesOf(content, rows, area.map));
    string[] given;
    foreach (many; 1 .. 4)
    {
        const spells = new Mission(*plan, iota(many).map!(i => UnitId(i + 1)).array).givenByNumber;
        assert(spells.length == 1);
        given ~= content.namesIn("spells")[content.load!Tables.spells.countUntil!(row => row.id == spells[0])];
    }
    assert(given == ["robbers_few", "robbers_few", "robbers_many"], text(given));
}

unittest // Her cart gets to the last lamp post in the step in which the last player falls: the mission is done. If Hotaru falls in it too it is lost
{
    const content = Content.named("../..", "free");
    const rules = new Rules(content.load!Tables);
    auto rows = content.load!AreaTables;
    const area = rows.areas[content.namesIn("areas").countUntil("old_road")];
    const places = placesOf(content, rows, area.map);
    foreach (cartToo; [false, true])
    {
        auto plan = new MissionPlan(content.load!MissionTables, area.mission, places);
        plan.stages = plan.stages[$ - 2 .. $ - 1];          // without the lantern after it, so that the way of the cart is the last
        plan.units = plan.units[0 .. 1];
        plan.units[0].stage = plan.stages[0].id;
        auto world = new World(rules, buildCollision(places), area.mode, 3);
        const alone = world.spawn(ClassId(3), 80, 0, standingAt(places, "start"));
        auto mission = new Mission(*plan, [alone]);
        const row = mission.due[0];
        const hotaru = world.spawn(mission.plan.person(row.person).class_, 80, row.side, mission.placeOf(row));
        mission.came(row, hotaru);
        void go()
        {
            mission.before(world);
            step(world, null);
            mission.after(world);
        }
        go();
        assert(mission.outcome == Verdict.open);
        world.unit(hotaru).body_.position = standingAt(places, "post").position;
        foreach (who; cartToo ? [alone, hotaru] : [alone])
        {
            world.unit(who).health = 0;
            world.unit(who).alive = false;
        }
        go();
        go();
        assert(world.ended && mission.outcome == (cartToo ? Verdict.lost : Verdict.won), text(cartToo, mission.outcome));
    }
}

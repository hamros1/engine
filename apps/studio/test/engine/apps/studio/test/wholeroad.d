/// The mission The oil cart with its real rows, from the first word to the lamp post, played by the computer's players. One of three falls on the way.
module engine.apps.studio.test.wholeroad;

import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.yard : placesOf;
import engine.assets.content : Content;
import engine.core.math : Vec3;
import engine.core.random : Random;
import engine.game.defs;
import engine.game.mapdata : buildCollision, standingAt;
import engine.game.minds : mindOf;
import engine.game.mission;
import engine.game.partner : Partner;
import engine.game.rules : Rules;
import engine.game.step;
import engine.game.unit;
import engine.game.world : Verdict, World;
import engine.server.arearows : AreaTables;
import std.algorithm : any, countUntil, map;
import std.array : array;
import std.conv : text;

unittest // Eight stages, a question, two robbers. Whoever lies there when the first one falls stands up beside Hotaru, and the prize is a lantern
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
            else if (unit.alive)                // the players walk beside the cart
            {
                unit.body_.position = world.unit(mission.ward).body_.position + Vec3(-3, unit.id.place * 2.0f - 4, 0.05f);
                unit.body_.velocity = Vec3.init;
            }
        }
        step(world, commands);
        mission.after(world);
        if (now == 30)
            mission.hear(mission.ward);
        if (!stages.length || stages[$ - 1] != mission.stage.order)
            stages ~= mission.stage.order;
        if (mission.stage.order == 8)           // what stands there and takes 1 s is tested in game and server
            mission.use(plan.goals[$ - 1].object);
        uint left;
        if (mission.asks(world, left))
            foreach (player; players)
                mission.answer(player, true);
    }
    assert(world.ended && mission.outcome == Verdict.won, text(mission.outcome, " at ", stages));
    assert(stages == [1, 2, 3, 4, 5, 6, 7, 8] && foes.length == 2 && hasFallen && stoodUp);
}

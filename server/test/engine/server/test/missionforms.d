/// A mission in one of its harder forms, as the server runs it, with the real rows. The numbers are those of docs/PLANS.md, section 56.
module engine.server.test.missionforms;

import engine.assets.content : Content;
import engine.game.auras : hasAura;
import engine.game.creaturedefs;
import engine.game.defs;
import engine.game.encounter;
import engine.game.events : AuraEnd;
import engine.game.helpers : EncounterHelperDef;
import engine.game.launch : trigger;
import engine.game.lessons : lessonOf;
import engine.game.mapdata : buildCollision, MapTables, standingAt;
import engine.game.minds : mindOf;
import engine.game.missionrows : MissionPlan, MissionTables;
import engine.game.practice : PracticeDef, PracticeMoveDef;
import engine.game.rules : Rules;
import engine.game.talks : MissionId;
import engine.game.unit : UnitId;
import engine.game.world : Verdict, World;
import engine.server.areamaker : AreaMaker;
import engine.server.arearows : AreaPlan, AreaTables;
import engine.server.auraplaces : AuraPlaces;
import engine.server.characters : Character;
import engine.server.computers : Opponent;
import std.algorithm : any, countUntil, find, map;
import std.array : array;
import std.conv : text;

/// How creatures fight, as the server loads it.
private struct MindRows
{
    PracticeDef[] practice;
    PracticeMoveDef[] practiceMoves;
    EncounterPhaseDef[] encounterPhases;
    EncounterMoveDef[] encounterMoves;
    EncounterRageDef[] encounterRages;
    EncounterHelperDef[] encounterHelpers;
    ClassDef[] classes;
    PowerDef[] powers;
    SpellDef[] spells;
    SpellTagDef[] tags;
    DiminishingGroupDef[] diminishingGroups;
}

private AreaPlan planOf(const Content content, MissionId mission)
{
    auto rows = content.load!AreaTables;
    auto area = rows.areas.find!(row => row.mission == mission)[0];
    const places = content.at(content.namesIn("maps")[rows.maps.countUntil!(row => row.id == area.map)]).load!MapTables;
    return AreaPlan(area, rows.kinds.find!(row => row.id == area.kind)[0], buildCollision(places), area.starts.map!(name => standingAt(places, name)).array,
        null, new const MissionPlan(content.load!MissionTables, mission, places));
}

private enum player = UnitId(1), boss = UnitId(2), helper = UnitId(3);

unittest // Ours, decided by the user: whoever falls in the same step as Narai has won, alone and as three. One step before him it is a loss
{
    const content = Content.named("..", "free");
    const rules = new Rules(content.load!Tables);
    const rows = content.load!MindRows;
    const plan = planOf(content, MissionId(2));
    const opponents = rules.tables.creatures.map!((ref const row) => Opponent(row.class_, random => mindOf(rows, row.class_, rules, random), true)).array;
    // Every 3 s, 180 steps. Of one kind only the last holds
    const poisons = ["living_weapon_infest", "machine_virus", "curse_mark"].map!(name => rules.tables.spells[content.namesIn("spells").countUntil(name)].id).array;
    foreach (count; [1, 3])
        foreach (late; [0, 1])
        {
            auto maker = new AreaMaker(rules, 1, [plan], 1, opponents);
            maker.run = 1;
            Character[] all;
            foreach (i; 0 .. count)
                all ~= Character(["Erna", "Frida", "Gerda"][i], ClassId(3), 80);
            UnitId[][] seats;
            auto area = maker.open(maker.first(plan.kind.entry), [all], seats, 1).area;
            foreach (i; 0 .. count)
                area.enter(UnitId(i + 1));
            area.advance();
            foreach (i; 0 .. count)
                area.ready(UnitId(i + 1), 1);
            auto world = cast(World) area.state;
            const enemy = UnitId(count + 1);
            foreach (_; 0 .. 60 * 30)
                if (world.units.length <= count)
                {
                    foreach (i; 0 .. count)
                        world.unit(UnitId(i + 1)).body_.position = plan.mission.places["middle"].position;
                    area.advance();
                }
            assert(world.exists(enemy));
            // Poison in all of them that in the same step, or a step later in him. Each has one point of health then, and he is open.
            foreach (i; 0 .. count)
                trigger(world, world.unit(enemy), poisons[i], UnitId(i + 1));
            if (late)
                area.advance();
            trigger(world, world.unit(player), poisons[0], enemy);
            uint died, enemyDied;
            foreach (n; 1 .. 60 * 10)
            {
                if (n % 60 == 1)
                    trigger(world, world.unit(enemy), lessonOf(world, world.unit(enemy)).broken, enemy);
                foreach (ref unit; world.units)
                    if (unit.alive)
                        unit.health = n < 170 ? cast(int) unit.stat(Stat.maxHealth) : 1;
                area.advance();
                if (!died && !world.units[0 .. count].any!((ref const unit) => unit.alive))
                    died = n;
                if (!enemyDied && !world.unit(enemy).alive)
                    enemyDied = n;
                if (world.ended)
                    break;
            }
            assert(died && (late ? !enemyDied || enemyDied > died : enemyDied == died), text(count, " ", late, " ", died, " ", enemyDied));
            assert(world.ended && world.verdicts == [late ? Verdict.lost : Verdict.won], text(count, " ", late, " ", world.verdicts));
            assert(area.winner == (late ? 255 : 0));
        }
}

unittest // The form is given when the area is made: 1,800,000 x 1.3 health in the third. His armour gets up at half of it, and is there for 2,700 steps, or until the cast is over that he is in then. He has a tenth of 2,340,000 back.
{
    const content = Content.named("..", "free");
    const rules = new Rules(content.load!Tables);
    const rows = content.load!MindRows;
    const plan = planOf(content, MissionId(2));
    Opponent played(ClassId class_)
    {
        return Opponent(class_, random => mindOf(rows, class_, rules, random), true);
    }
    const opponents = rules.tables.creatures.map!((ref const row) => played(row.class_)).array;
    foreach (form; [ubyte(1), ubyte(3)])
    {
        auto maker = new AreaMaker(rules, 1, [plan], 1, opponents);
        maker.run = 1;
        const erna = Character("Erna", ClassId(3), 80);
        UnitId[][] seats;
        auto area = maker.open(maker.first(plan.kind.entry), [[erna]], seats, form).area;
        area.enter(player);
        area.advance();
        area.ready(player, 1);
        auto world = cast(World) area.state;         // to stand still and to be hurt at will
        const middle = plan.mission.places["middle"];
        void go(uint steps)
        {
            foreach (_; 0 .. steps)
            {
                world.unit(player).body_.position = middle.position;
                world.unit(player).health = 480_000;
                area.advance();
            }
        }
        foreach (_; 0 .. 60 * 30)
            if (world.units.length < 2)
                go(1);
        assert(world.units.length == 2 && world.unit(boss).class_ == ClassId(13), text(world.units.length));
        assert(world.unit(boss).health == (form == 1 ? 1_800_000 : 2_340_000), text(world.unit(boss).health));

        // Of what he was born with a player is told only what says how he learns
        AuraPlaces places;
        const told = places.follow(rules, world.unit(boss).auras, world.now, (spell, who) => AuraEnd.removed);
        assert(told.any!(one => one.spell == 601) == (form == 3) && !told.any!(one => one.spell == 301));

        go(60);
        world.unit(boss).health = 1_000_000 / (form == 1 ? 2 : 1);
        go(400);
        assert(world.units.length == (form == 1 ? 2 : 3));
        if (form == 1)
            continue;
        assert(world.unit(helper).health == 200_000 && world.unit(helper).helps == boss && !hasAura(world, world.unit(boss), AuraKind.schoolImmunity));
        const before = world.unit(boss).health;
        go(2250);                                    // it has stood for 400 steps at most, so for less than 2,700
        assert(world.exists(helper) && world.unit(boss).health == before, text(world.unit(boss).health - before));
        foreach (_; 0 .. 900)
            if (world.exists(helper))
                go(1);
        assert(!world.exists(helper) && world.unit(boss).health == before + 234_000, text(world.unit(boss).health - before));
    }
}

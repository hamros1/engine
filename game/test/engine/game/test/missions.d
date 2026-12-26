/// A mission runs through its stages. The rows are the tests' own, on level ground: speak to the carrier at 0, 25 yards to the bend, one robber, the
/// question, and 30 more yards. A walk is 2.5 yards a second, so 25 yards less the 2 within which it counts are 9.2 s, 552 steps.
module engine.game.test.missions;

import engine.core.math : length, Vec3;
import engine.core.time : fromMs, Tick, Ticks;
import engine.game.defs : MatchEnd, SpellId, Stat;
import engine.game.events;
import engine.game.mission;
import engine.game.partner : Aim;
import engine.game.people : PersonDef, PersonId;
import engine.game.rules : Rules;
import engine.game.step;
import engine.game.talks;
import engine.game.test.support;
import engine.game.unit;
import engine.game.world : Verdict, World;
import std.algorithm : canFind;
import std.conv : text;
import std.math : PI;

private enum carrier = PersonId(1), robber = PersonId(2);
private enum errand = MissionId(1);

private MissionPlan rows() @safe
{
    MissionPlan plan;
    plan.def = MissionDef(errand, 3);
    plan.stages = [MissionStageDef(StageId(1), errand, 1), MissionStageDef(StageId(2), errand, 2, Rank.C, TalkId(1)), MissionStageDef(StageId(3), errand, 3),
        MissionStageDef(StageId(4), errand, 4, Rank.C, TalkId(2), 30_000), MissionStageDef(StageId(5), errand, 5, Rank.B)];
    plan.goals = [MissionGoalDef(GoalId(1), errand, StageId(1), GoalKind.talkTo, carrier), MissionGoalDef(GoalId(2), errand, StageId(2), GoalKind.reach, carrier, "bend", 2),
        MissionGoalDef(GoalId(3), errand, StageId(3), GoalKind.defeat), MissionGoalDef(GoalId(4), errand, StageId(5), GoalKind.reach, carrier, "post", 2),
        MissionGoalDef(GoalId(5), errand, StageId.init, GoalKind.protect, carrier)];
    plan.units = [MissionUnitDef(1, errand, StageId(1), carrier, 0, "cart", Task.escort), MissionUnitDef(2, errand, StageId(3), robber, 1, "thicket", Task.fight, Aim.ward)];
    PersonDef pulls = {id: carrier, name: "Carrier", class_: mage, level: 80}, robs = {id: robber, name: "Robber", class_: rogue, level: 80};
    plan.people = [pulls, robs];
    plan.talks = [TalkDef(TalkId(1), carrier), TalkDef(TalkId(2), carrier)];
    plan.places = ["cart": Body(Vec3(0, 0, 0), 0), "bend": Body(Vec3(25, 0, 0), 0), "thicket": Body(Vec3(25, 10, 0), 0), "post": Body(Vec3(55, 0, 0), 0)];
    return plan;
}

/// What an area does, without any players' commands. Players stand at -5 and move with whoever is asked for.
private struct Road
{
    World world;
    Mission mission;
    UnitId[] players;
    TalkId[] said;
    bool follows = true;                    /// the players walk beside the carrier
    UnitId[] falls;                         /// in the next step

@safe:

    this(MissionPlan plan, uint count = 1)
    {
        assert(!plan.problem, plan.problem);
        auto tables = withoutLuck();
        tables.matchModes[0].ends = MatchEnd.goals;
        world = new World(new Rules(tables), flatGround(), elimination, 1);
        foreach (_; 0 .. count)
            players ~= world.spawn(mage, 80, 0, Body(Vec3(-5, 0, 0), 0));
        mission = new Mission(plan, players);
    }

    void go(uint steps, const Command[] more...)
    {
        foreach (i; 0 .. steps)
        {
            foreach (row; mission.due.dup)
                mission.came(row, world.spawn(mission.plan.person(row.person).class_, 80, row.side, mission.placeOf(row), mission.givenTo(row)));
            mission.before(world);
            TalkId talk;
            UnitId speaker;
            if (mission.takeSaid(talk, speaker))
                said ~= talk;
            Command[] commands = i ? null : more.dup;
            foreach (ref unit; world.units)
                if (mission.escorts(unit.id))
                    commands ~= order(unit.id, mission.next(world, unit.id));
            step(world, commands);
            foreach (who; falls)
                fell(who);
            falls = null;
            if (follows)
                foreach (player; players)
                    if (world.exists(player) && world.unit(player).alive)
                        world.unit(player).body_.position = carrierBody.position + Vec3(0, -3, 0);
            mission.after(world);
        }
    }

    ref Body carrierBody() { return world.unit(mission.ward).body_; }
    uint order_() const { return mission.stage.order; }
    UnitId robber() { return world.units[$ - 1].id; }

    /// To the question.
    void toTheQuestion()
    {
        go(1);
        mission.hear(mission.ward);
        go(1 + 552);
        go(2);
        assert(order_ == 3 && world.units.length == players.length + 2, text(order_));
        fell(robber);
        go(1);
        assert(order_ == 4);
    }

    void fell(UnitId who)
    {
        world.unit(who).alive = false;
        world.unit(who).health = 0;
    }
}

@safe unittest // from beginning to end: nothing moves before somebody speaks, and the words come once with their stage
{
    auto road = Road(rows);
    road.go(100);
    assert(road.order_ == 1 && road.carrierBody.position.x == 0 && !road.said.length);
    assert(road.mission.hear(road.mission.ward) == TalkId.init);
    road.go(1);
    assert(road.order_ == 2 && road.mission.goals(road.world) == [GoalState(GoalId(2), 0, 1), GoalState(GoalId(5), 0, 1)]);
    road.go(551);
    assert(road.order_ == 2 && road.said == [TalkId(1)] && road.mission.hear(road.mission.ward) == TalkId(1), text(road.carrierBody.position.x));
    road.go(2);
    assert(road.order_ == 3 && road.carrierBody.position.x >= 23 && road.carrierBody.position.x < 23.1f, text(road.carrierBody.position.x));
    road.go(1);                             // the robber comes now, 10 yards beside her
    assert(road.world.units.length == 3 && road.world.unit(road.robber).side == 1);
    road.fell(road.robber);
    road.go(1);
    assert(road.order_ == 4);
    road.go(1);
    uint left;
    assert(road.said == [TalkId(1), TalkId(2)] && road.mission.asks(road.world, left) && left <= 30_000 && left > 29_900);
    road.mission.answer(road.players[0], true);
    road.go(1);
    assert(road.order_ == 5 && road.mission.stage.rank == Rank.B);
    road.go(12 * 60 + 60);                  // 55 - 23 - 2 = 30 yards are 12 s
    assert(road.world.ended && road.world.verdicts == [Verdict.won]);
}

@safe unittest // she stands while an enemy is within 15 yards, and while no player is within 30
{
    auto road = Road(rows);
    road.go(1);
    road.mission.hear(road.mission.ward);
    road.go(1);
    const enemy = road.world.spawn(rogue, 80, 1, Body(Vec3(0, 14.9f, 0), 0));
    road.go(60);
    assert(road.carrierBody.position.x == 0);
    road.world.unit(enemy).body_.position.y = 15.5f;
    road.go(60);
    assert(road.carrierBody.position.x > 2.4f, text(road.carrierBody.position.x));
    road.follows = false;
    road.world.unit(road.players[0]).body_.position = road.carrierBody.position + Vec3(0, -30.1f, 0);
    const before = road.carrierBody.position.x;
    road.go(60);
    assert(road.carrierBody.position.x == before);
    road.world.unit(road.players[0]).body_.position.y = -29.5f;
    road.go(60);
    assert(road.carrierBody.position.x > before + 2);
    // pushed far off the way she goes on from there
    road.world.leave(enemy);
    road.follows = true;
    road.carrierBody.position = Vec3(5, 9, 0);
    road.go(60 * 9);
    assert(road.order_ == 3 && length(road.carrierBody.position - Vec3(25, 0, 0)) <= 2.01f, text(road.carrierBody.position));
}

@safe unittest // the question: one no is home for all, silence too, and nobody waits for whoever is away
{
    foreach (answers; [[true, true], [true, false], [true]])
    {
        auto road = Road(rows, 2);
        road.toTheQuestion;
        foreach (i, on; answers)
            road.mission.answer(road.players[i], on);
        road.go(2);
        if (answers.length == 1)
        {
            assert(!road.world.ended);
            road.mission.answer(road.players[0], false);    // too late to say something else
            road.go(30 * 60 - 3);
            assert(!road.world.ended);
            road.go(4);
        }
        assert(answers == [true, true] ? road.order_ == 5 : road.world.ended && road.world.verdicts == [Verdict.home], text(answers));
    }
    auto road = Road(rows, 2);
    road.toTheQuestion;
    road.mission.hasConnection(road.players[1], false);
    road.mission.answer(road.players[0], true);
    road.go(1);
    assert(road.order_ == 5);
}

@safe unittest // lost: the carrier falls, also in the step in which the last robber does, or all players lie there. One of two is no loss
{
    auto road = Road(rows, 2);
    road.go(1);
    road.mission.hear(road.mission.ward);
    road.go(553);
    road.go(2);
    road.fell(road.players[0]);
    road.go(10);
    assert(!road.world.ended && !road.world.unit(road.players[0]).alive);       // the robber still stands
    road.fell(road.robber);
    road.go(1);
    const risen = &road.world.unit(road.players[0]);
    assert(risen.alive && risen.health == risen.stat(Stat.maxHealth) && length(risen.body_.position - road.carrierBody.position) < 3.1f);
    road.fell(road.mission.ward);
    road.go(2);
    assert(road.world.ended && road.world.verdicts == [Verdict.lost]);
    GoalId broken;
    assert(road.mission.lostBy(broken) == Loss.goal && broken == GoalId(5));

    auto both = Road(rows, 2);
    both.go(1);
    both.mission.hear(both.mission.ward);
    both.go(555);
    both.fell(both.robber);
    both.fell(both.mission.ward);
    both.go(2);
    assert(both.world.verdicts == [Verdict.lost]);

    auto all = Road(rows, 2);
    all.go(1);
    all.mission.hear(all.mission.ward);
    all.go(555);
    foreach (player; all.players)
        all.fell(player);
    all.go(2);
    assert(all.world.verdicts == [Verdict.lost] && all.mission.lostBy(broken) == Loss.fallen && !broken);

    // The robber falls in the step in which they all do, but the mission would go on from here: nobody is left for that
    auto midway = Road(rows, 2);
    midway.go(1);
    midway.mission.hear(midway.mission.ward);
    midway.go(555);
    midway.falls = midway.players ~ midway.robber;
    midway.go(2);
    assert(midway.world.verdicts == [Verdict.lost]);
}

@safe unittest // whoever only stands guard is no danger: she walks past him, and whoever fell stands up. As soon as he goes for somebody she stands
{
    auto road = Road(rows, 2);
    road.go(1);
    road.mission.hear(road.mission.ward);
    road.go(1);
    const guard = road.world.spawn(rogue, 80, 1, Body(Vec3(0, 5, 0), 0));
    road.mission.rest([guard]);
    road.fell(road.players[1]);
    road.go(1);
    assert(road.world.unit(road.players[1]).alive);
    road.go(23);
    assert(road.carrierBody.position.x > 0.9f, text(road.carrierBody.position.x));
    const at = road.carrierBody.position.x;
    road.mission.rest(null);
    road.go(24);
    assert(road.carrierBody.position.x == at);
}

@safe unittest // Words about an enemy wait until he goes for somebody, and whoever asks her before that hears what she said last
{
    auto plan = rows;
    plan.stages[2].says = TalkId(3);
    plan.talks ~= TalkDef(TalkId(3), carrier);
    auto road = Road(plan);
    road.go(1);
    road.mission.hear(road.mission.ward);
    const comes = UnitId(3);                // after the player and the carrier
    road.mission.rest([comes]);
    road.go(555 + 300);
    assert(road.order_ == 3 && road.robber == comes && road.said == [TalkId(1)] && road.mission.hear(road.mission.ward) == TalkId(1), text(road.said));
    road.mission.rest(null);
    road.go(1);
    assert(road.said == [TalkId(1), TalkId(3)] && road.mission.hear(road.mission.ward) == TalkId(3), text(road.said));
}

@safe unittest // what is met in the step in which the last player falls counts first, but only if it ends the mission, and never if the carrier falls too
{
    foreach (carrierToo; [false, true])
    {
        auto plan = rows;
        plan.stages = plan.stages[0 .. 3];
        plan.goals = plan.goals[0 .. 3] ~ plan.goals[4];
        plan.talks = plan.talks[0 .. 1];
        auto road = Road(plan, 2);
        road.go(1);
        road.mission.hear(road.mission.ward);
        road.go(555);
        road.falls = road.players ~ road.robber ~ (carrierToo ? [road.mission.ward] : null);
        road.go(2);
        assert(road.world.ended && road.world.verdicts == [carrierToo ? Verdict.lost : Verdict.won]);
    }
}

@safe unittest // with as many players as a row names, enemies are born with its passive, and nobody else is
{
    auto plan = rows;
    plan.sizes = [MissionSizeDef(1, errand, 2, SpellId(7))];
    const guard = plan.units[0], enemy = plan.units[1];
    auto two = new Mission(plan, [first, second]), one = new Mission(plan, [first]);
    assert(two.givenTo(enemy) == [SpellId(7)] && !two.givenTo(guard).length && !one.givenTo(enemy).length);
}

@safe unittest // in a harder form every enemy is born with its passive too, after the one for the number of players. Nobody asks for a form that is not there
{
    auto plan = rows;
    plan.sizes = [MissionSizeDef(1, errand, 2, SpellId(7))];
    plan.forms = [MissionFormDef(FormId(4), errand, 1, "One"), MissionFormDef(FormId(5), errand, 2, "Two", FormId(4), SpellId(8), 90_000)];
    assert(!plan.problem);
    const guard = plan.units[0], enemy = plan.units[1];
    auto first_ = new Mission(plan, [first, second]), harder = new Mission(plan, [first, second], 2), alone = new Mission(plan, [first], 2);
    assert(first_.givenTo(enemy) == [SpellId(7)] && first_.form.id == FormId(4));
    assert(harder.givenTo(enemy) == [SpellId(7), SpellId(8)] && alone.givenTo(enemy) == [SpellId(8)] && !harder.givenTo(guard).length);
    assert(harder.form.rageMs == 90_000);
    plan.forms[1].order = 3;
    assert(plan.problem);
}

@safe unittest // rows that cannot work are refused
{
    void refused(scope void delegate(ref MissionPlan) @safe change)
    {
        auto plan = rows;
        assert(!plan.problem);
        change(plan);
        assert(plan.problem);
    }
    refused((ref plan) { plan.goals = plan.goals[1 .. $]; });                       // a stage without goals
    refused((ref plan) { plan.stages[0].askMs = 1; });                              // with both
    refused((ref plan) { plan.stages[1].order = 1; });
    refused((ref plan) { plan.goals[2].count = 2; });                               // more than come
    refused((ref plan) { plan.goals[1].person = robber; });                         // he is not there yet
    refused((ref plan) { plan.goals[1].place = null; });
    refused((ref plan) { plan.goals[4].stage = StageId(1); });
    refused((ref plan) { plan.goals = plan.goals[0 .. 4]; });                       // nobody to go for
    refused((ref plan) { plan.talks = [TalkDef(TalkId(1), robber), TalkDef(TalkId(2), carrier)]; });
    refused((ref plan) { plan.units[1].task = Task.escort; });
}

@safe unittest // she recovers a third of her health every 5 s, 300 steps, and not while a robber lives
{
    auto road = Road(rows);
    road.go(1);
    road.mission.hear(road.mission.ward);
    road.go(555);
    auto health() { return road.world.unit(road.mission.ward).health; }
    const most = cast(int) road.world.unit(road.mission.ward).stat(Stat.maxHealth);
    road.world.unit(road.mission.ward).health = 100;
    road.go(400);
    assert(health == 100);
    road.fell(road.robber);
    road.go(299);
    assert(health == 100);
    road.go(2);
    assert(health == 100 + most / 3);
    road.go(900);
    assert(health == most);
}

unittest // When the time of the mode is up the mission is lost, and says so itself
{
    auto t = Road(rows());
    t.go(60);
    assert(t.mission.outcome == Verdict.open);
    t.world.now = Tick(0) + fromMs(t.world.rules.tables.matchModes[0].limitMs) - Ticks(1);
    t.go(2);
    assert(t.world.ended && t.mission.outcome == Verdict.lost);
    GoalId broken;
    assert(t.mission.lostBy(broken) == Loss.time);
}

@safe unittest // To come together somewhere: whoever has lost the line is not waited for, and with nobody left there is no meeting
{
    auto plan = rows;
    plan.goals[1].person = PersonId.init;
    auto road = Road(plan, 2);
    road.follows = false;
    road.go(1);
    road.mission.hear(road.mission.ward);
    road.go(1);
    assert(road.order_ == 2);
    road.world.unit(road.players[0]).body_.position = Vec3(25, 0, 0);
    road.go(5);
    assert(road.order_ == 2);
    foreach (player; road.players)
        road.mission.hasConnection(player, false);
    road.go(5);
    assert(road.order_ == 2);                               // nobody is there to see it
    road.mission.hasConnection(road.players[0], true);
    road.go(1);
    assert(road.order_ == 3);
}

@safe unittest // to use something: whoever does it does it for all. It is closed but in its stage, and what no mission asks for never is
{
    import engine.game.objectdefs : ObjectId;

    foreach (early; [false, true])
    {
        auto plan = rows;
        plan.goals[2] = MissionGoalDef(GoalId(3), errand, StageId(3), GoalKind.use);
        assert(plan.problem);
        plan.goals[2].object = ObjectId(7);
        auto road = Road(plan, 2);
        road.go(1);
        assert(road.mission.isClosed(ObjectId(7)) && !road.mission.isClosed(ObjectId(6)));
        if (early)
            road.mission.use(ObjectId(7));
        road.mission.hear(road.mission.ward);
        road.go(555);
        assert(road.order_ == 3 && !road.mission.isClosed(ObjectId(7)), text(road.order_));
        road.mission.use(ObjectId(6));
        road.go(1);
        assert(road.order_ == 3);
        road.mission.use(ObjectId(7));
        road.go(1);
        assert(road.order_ == 4 && road.mission.isClosed(ObjectId(7)));
    }
}

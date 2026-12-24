/// The mission of one area while it runs: brings whoever it asks for, moves whoever is escorted, and tells the players how it stands.
module engine.server.errand;

import engine.core.time : toMs;
import engine.game.defs : ClassId;
import engine.game.encounter : Encounter;
import engine.game.mind : Mind;
import engine.game.mission : Mission, Task;
import engine.game.step : Command;
import engine.game.talks : TalkId;
import engine.game.unit : UnitId;
import engine.game.world : Verdict, World;
import engine.protocol : GoalNews, MissionOutcome, MissionState, TalkPage;
import engine.server.area : Area;
import engine.server.formclock : FormClock;
import engine.server.honourrows : HonourRows, percentsOf;
import engine.server.translate : idOf;
import std.algorithm : canFind;

package struct Errand
{
    Mission mission;                        /// null: there is none
    private Mind delegate(ClassId) @safe minds;
    private UnitId[] risen;                 /// before this step
    private MissionState told;
    private const(HonourRows)* honours;
    FormClock clock;                        /// how the fight goes, for what it gives
    private TalkId said;                    /// the last words to the whole side, and who spoke them
    private UnitId speaker;

@safe:

    this(Mission mission, Mind delegate(ClassId) @safe minds, const(HonourRows)* honours)
    {
        this.honours = honours;
        clock = FormClock(honours);
        this.mission = mission;
        this.minds = minds;
    }

    bool isOn() const
    {
        return mission !is null;
    }

    void before(Area area, World world)
    {
        foreach (row; mission.due.dup)
        {
            const person = mission.plan.person(row.person);
            const who = area.bring(person, row.side, mission.placeOf(row), mission.givenTo(row), row.look ? [row.look.value] : null);
            if (row.task == Task.fight)
            {
                auto mind = minds(person.class_);
                if (auto creature = cast(Encounter) mind)
                    creature.showForm(mission.form);
                area.seat(who, mind, row.aim, mission.ward);
            }
            if (row.side != Mission.side)
                clock.came(who, percentsOf(*honours, person.class_, mission.form.order), world.now);
            mission.came(row, who);
        }
        risen = mission.before(world);
    }

    void command(const World world, ref Command[] commands)
    {
        foreach (ref unit; world.units)
            if (mission.escorts(unit.id))
                commands ~= Command(unit.id, typeof(Command.action)(mission.next(world, unit.id)));
    }

    /// Whether this one has just stood up again.
    bool isRisen(UnitId who) const
    {
        return risen.canFind(who);
    }

    void after(Area area, const World world)
    {
        clock.follow(world);
        mission.after(world);
        TalkId talk;
        UnitId who;
        if (mission.takeSaid(talk, who))
        {
            said = talk;
            speaker = who;
            area.sayToAll(who, talk);
        }
        area.tellAims();
        auto now = state(world);
        now.tick = told.tick;
        if (now == told)
            return;
        told = state(world);
        area.tellAll(told);
    }

    /// To one who has just come or come back, and may not have heard it.
    void sayAgain(Area area, UnitId who) const
    {
        if (said && mission.outcome == Verdict.open)
            area.sayTo(who, speaker, said);
    }

    MissionState state(const World world) const
    {
        MissionState now = {tick: cast(uint) world.now.number, mission: mission.plan.def.id.value, stage: mission.stage.id.value, form: mission.plan.forms.length ? mission.form.order : 0};
        final switch (mission.outcome)
        {
        case Verdict.none, Verdict.open: now.outcome = MissionOutcome.open; break;
        case Verdict.won: now.outcome = MissionOutcome.won; break;
        case Verdict.home: now.outcome = MissionOutcome.home; break;
        case Verdict.lost: now.outcome = MissionOutcome.lost; break;
        }
        foreach (goal; mission.goals(world))
            now.goals ~= GoalNews(goal.goal.value, goal.have, goal.need);
        return now;
    }
}

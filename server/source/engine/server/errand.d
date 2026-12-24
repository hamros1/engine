/// The mission of one area while it runs: brings whoever it asks for, moves whoever is escorted, and tells the players how it stands.
module engine.server.errand;

import engine.core.time : toMs;
import engine.game.defs : ClassId;
import engine.game.mind : Mind;
import engine.game.mission : GoalId, Mission, Task;
import engine.game.objectdefs : ObjectId;
import engine.game.step : Command;
import engine.game.talks : TalkId;
import engine.game.unit : UnitId;
import engine.game.world : Verdict, World;
import engine.protocol : GoalNews, MissionLoss, MissionOutcome, MissionState, TalkPage;
import engine.server.area : Area;
import engine.server.translate : idOf;
import std.algorithm : canFind;
import std.conv : to;

package struct Errand
{
    Mission mission;                        /// null: there is none
    private Mind delegate(ClassId) @safe minds;
    private UnitId[] risen;                 /// before this step
    private MissionState told;
    private TalkId said;                    /// the last words to the whole side, and who spoke them
    private UnitId speaker;

@safe:

    this(Mission mission, Mind delegate(ClassId) @safe minds)
    {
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
                area.seat(who, minds(person.class_), row.aim, mission.ward);
            mission.came(row, who);
        }
        mission.rest(area.resting);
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

    void after(Area area, const World world, const ObjectId[] used)
    {
        foreach (object; used)
            mission.use(object);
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
        MissionState now = {tick: cast(uint) world.now.number, mission: mission.plan.def.id.value, stage: mission.stage.id.value};
        final switch (mission.outcome)
        {
        case Verdict.none, Verdict.open: now.outcome = MissionOutcome.open; break;
        case Verdict.won: now.outcome = MissionOutcome.won; break;
        case Verdict.home: now.outcome = MissionOutcome.home; break;
        case Verdict.lost: now.outcome = MissionOutcome.lost; break;
        }
        GoalId broken;
        now.why = mission.lostBy(broken).to!string.to!MissionLoss;
        now.broken = broken.value;
        foreach (goal; mission.goals(world))
            now.goals ~= GoalNews(goal.goal.value, goal.have, goal.need);
        return now;
    }
}

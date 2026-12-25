/// What the screens say of missions, the sheet of paper with the places, and the shapes of what somebody wears. Rows; all ours.
module engine.client.errandrows;

import engine.client.view.carrying : LookShapeDef;
import engine.core.math : Vec2;
import engine.core.table : Key, MaxLength, Numbered, Optional, Ref, Table;
import engine.game.mission : GoalId, MissionGoalDef, MissionStageDef;
import engine.game.people : PersonDef;
import engine.game.talks : MissionDef, MissionId, TalkDef, TalkId, TalkWhen;
import engine.uimodel.views : PaperMark;
import std.conv : text;

@Table("mission_texts") struct MissionTextDef
{
    @Key @Numbered uint id;
    @Ref!MissionDef MissionId mission;
    @MaxLength(40) string title;
    @MaxLength(120) string prize;           /// what the player reads who has just won its look
}

@Table("goal_texts") struct GoalTextDef
{
    @Key @Numbered uint id;
    @Ref!MissionGoalDef GoalId goal;
    @MaxLength(60) string text;
}

@Table("paper_places") struct PaperPlaceDef
{
    @Key @Numbered uint id;
    @MaxLength(40) string title;
    Vec2 place;                             /// on the sheet, from its upper left corner, 0 to 1
    PaperMark mark;
    @MaxLength(40) string road;             /// the title of the place from which a road leads here, or none
    @Optional @Ref!MissionDef MissionId mission;    /// for which one goes there
}

struct ErrandRows
{
    const(MissionTextDef)[] missions;
    const(GoalTextDef)[] goals;
    const(PaperPlaceDef)[] places;
    const(LookShapeDef)[] shapes;
    const(MissionStageDef)[] stages;
    const(TalkDef)[] talks;
    const(PersonDef)[] people;

@safe:

    ref const(MissionTextDef) mission(uint id) const return
    {
        foreach (i, ref row; missions)
            if (row.mission.value == id)
                return missions[i];
        throw new Exception(text("there is no text for the mission ", id));
    }

    string goal(uint id) const
    {
        foreach (ref row; goals)
            if (row.goal.value == id)
                return row.text;
        throw new Exception(text("there is no text for the goal ", id));
    }

    string rankOf(uint stage) const
    {
        foreach (ref row; stages)
            if (row.id.value == stage)
                return text(row.rank);
        return null;
    }

    /// The name of whoever offers a mission.
    string askerOf(MissionId mission) const
    {
        foreach (ref talk; talks)
            if (talk.when == TalkWhen.offer && talk.mission == mission)
                foreach (ref row; people)
                    if (row.id == talk.person)
                        return row.name;
        return null;
    }

    /// Whether a mission says it, and nobody was asked.
    bool isTold(TalkId talk) const
    {
        foreach (ref row; talks)
            if (row.id == talk)
                return row.when == TalkWhen.told;
        return false;
    }
}

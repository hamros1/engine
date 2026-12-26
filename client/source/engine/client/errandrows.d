/// What the screens say of missions, the sheet of paper with the places, and the shapes of what somebody wears. Rows; all ours.
module engine.client.errandrows;

import engine.client.view.carrying : LookShapeDef;
import engine.core.math : Vec2, Vec3;
import engine.core.table : Key, MaxLength, Numbered, Optional, Ref, Table;
import engine.game.looks : LookDef, LookId;
import engine.game.mission : GoalId, MissionGoalDef, MissionStageDef;
import engine.game.objectdefs : ObjectDef, ObjectId;
import engine.game.people : PersonDef;
import engine.game.talks : MissionDef, MissionId, OptionDoes, TalkDef, TalkOptionDef, TalkOptionId;
import engine.uimodel.views : PaperMark;
import std.algorithm : any, canFind, filter, map;
import std.array : array;
import std.conv : text;

@Table("mission_texts") struct MissionTextDef
{
    @Key @Numbered uint id;
    @Ref!MissionDef MissionId mission;
    @MaxLength(40) string title;
    @MaxLength(120) string prize;           /// what the player reads who has just won its look
    @MaxLength(40) string begins;           /// where one goes for it, over what the player has said yes to
    @MaxLength(80) string beaten;           /// what the player reads once, back from it, when it was lost
}

@Table("goal_texts") struct GoalTextDef
{
    @Key @Numbered uint id;
    @Ref!MissionGoalDef GoalId goal;
    @MaxLength(60) string text;
    @MaxLength(60) string lost;             /// for one that must hold: what the player reads when it did not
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

/// A paper that hangs on an object for as long as the player has not taken its mission, or what shows them the way there once they have.
@Table("object_papers") struct ObjectPaperDef
{
    @Key @Numbered uint id;
    @Ref!ObjectDef ObjectId object;
    @Ref!MissionDef MissionId mission;
    @MaxLength(24) string thing;            /// how it looks, of `thing_pieces`, from the middle of the object
    bool leads;                             /// it shows the way: only for whoever has taken the mission, and many of it float along `way_points`
}

/// The way that the shapes with `leads` float along, one after the other: from the first of these points of an object to the last.
@Table("way_points") struct WayPointDef
{
    @Key @Numbered uint id;
    @Ref!ObjectDef ObjectId object;
    Vec3 position;                          /// in yards, on the map of the object
}

/// What the player says to somebody.
@Table("option_texts") struct OptionTextDef
{
    @Key @Numbered uint id;
    @Ref!TalkOptionDef TalkOptionId option;
    @MaxLength(60) string text;
}

/// What somebody does for a living, under the name of whoever has this body.
@Table("look_trades") struct LookTradeDef
{
    @Key @Numbered uint id;
    @Ref!LookDef LookId look;
    @MaxLength(24) string title;
}

struct ErrandRows
{
    const(MissionTextDef)[] missions;
    const(GoalTextDef)[] goals;
    const(PaperPlaceDef)[] places;
    const(LookShapeDef)[] shapes;
    const(MissionStageDef)[] stages;
    const(OptionTextDef)[] options;
    const(MissionGoalDef)[] kinds;
    const(ObjectDef)[] objects;
    const(ObjectPaperDef)[] papers;
    const(TalkDef)[] talks;
    const(TalkOptionDef)[] answers;
    const(PersonDef)[] people;
    const(WayPointDef)[] points;
    const(LookTradeDef)[] trades;

@safe:

    /// Or null.
    string tradeOf(const uint[] looks) const
    {
        foreach (ref row; trades)
            if (looks.canFind(row.look.value))
                return row.title;
        return null;
    }

    /// Where whoever is shown the way to this object goes along.
    const(Vec3)[] wayTo(uint object) const
    {
        return points.filter!((ref const row) => row.object.value == object).map!((ref const row) => row.position).array;
    }

    /// Its row, or null.
    const(MissionGoalDef)* kindOf(uint goal) const return
    {
        foreach (i, ref row; kinds)
            if (row.id.value == goal)
                return &kinds[i];
        return null;
    }

    /// Whether it must hold for the whole mission.
    bool holds(uint goal) const
    {
        return kinds.any!((ref const row) => row.id.value == goal && !row.stage);
    }

    /// What has to be used for this goal, or 0.
    uint objectOf(uint goal) const
    {
        foreach (ref row; kinds)
            if (row.id.value == goal)
                return row.object.value;
        return 0;
    }

    /// What the player reads when this one was lost.
    string lost(uint goal) const
    {
        foreach (ref row; goals)
            if (row.goal.value == goal)
                return row.lost;
        return null;
    }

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

    /// What this answer does.
    OptionDoes doing(uint option) const
    {
        foreach (ref row; answers)
            if (row.id.value == option)
                return row.does;
        return OptionDoes.close;
    }

    /// The name of whoever offers a mission.
    string askerOf(MissionId mission) const
    {
        foreach (ref answer; answers)
            if (answer.does == OptionDoes.take && answer.mission == mission)
                foreach (ref talk; talks)
                    if (answer.talks.canFind(talk.id))
                        foreach (ref row; people)
                            if (row.id == talk.person)
                                return row.name;
        return null;
    }

    ref const(ObjectDef) object(uint id) const return
    {
        foreach (i, ref row; objects)
            if (row.id.value == id)
                return objects[i];
        throw new Exception(text("there is no object ", id));
    }

    /// The words of an answer.
    string option(uint id) const
    {
        foreach (ref row; options)
            if (row.option.value == id)
                return row.text;
        throw new Exception(text("there is no text for the answer ", id));
    }
}

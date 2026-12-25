/// What a mission is made of: the rows of its stages, goals and people, and all of one mission together on its map.
module engine.game.missionrows;

import engine.core.ids : Id;
import engine.core.table : Key, MaxLength, Numbered, Optional, Ref, Table;
import engine.game.defs : ClassDef, DiminishingGroupDef, SpellDef, SpellId, SpellTagDef;
import engine.game.looks : LookDef, LookId;
public import engine.game.missionforms;
import engine.game.mapdata : MapDef, MapTables, standingAt;
import engine.game.objectdefs : ObjectDef, ObjectId;
import engine.game.partner : Aim;
import engine.game.people : PersonDef, PersonId;
import engine.game.talks : ConditionDef, MissionDef, MissionId, TalkDef, TalkId;
import engine.game.talentdefs : TalentDef, TalentRowDef;
import engine.game.unit : Body;
import std.algorithm : any, count, filter, sort;
import std.array : array;
import std.conv : text;

alias StageId = Id!"mission stage";
alias GoalId = Id!"mission goal";

/// How hard a mission is said to be. It can turn out to be more.
enum Rank : ubyte { D, C, B, A, S }

/// Over when every goal of it is met, or with a question, when everybody wants to go on.
align(8) @Table("mission_stages") struct MissionStageDef
{
    @Key StageId id;
    @Ref!MissionDef MissionId mission;
    ubyte order;
    Rank rank;
    @Optional @Ref!TalkDef TalkId says;     /// to the whole side at any distance, when it begins
    uint askMs;                             /// go on or go home? So long there is to answer
}

/// TalkTo: somebody has spoken to the person. Reach: the person is within so many yards of a marker, or without one all who live. Defeat: so many of
/// the enemies who came in this stage are dead. Protect is never met: the mission is lost when that person falls. Use: somebody of the side has used
/// the object. Before its stage and after it nobody can.
enum GoalKind : ubyte { talkTo, reach, defeat, protect, use }

@Table("mission_goals") struct MissionGoalDef
{
    @Key GoalId id;
    @Ref!MissionDef MissionId mission;
    @Optional @Ref!MissionStageDef StageId stage;   /// none: it holds for the whole mission
    GoalKind kind;
    @Optional @Ref!PersonDef PersonId person;
    @MaxLength(32) string place;            /// a marker of the map
    float within = 0;                       /// yards
    ubyte count = 1;
    @Optional @Ref!ObjectDef ObjectId object;
}

/// Fight: as a computer opponent does. Escort: walks to the place of the open goal that names them, while nobody is near who would harm them.
enum Task : ubyte { fight, escort }

@Table("mission_units") struct MissionUnitDef
{
    @Key @Numbered uint id;
    @Ref!MissionDef MissionId mission;
    @Ref!MissionStageDef StageId stage;     /// when they come
    @Ref!PersonDef PersonId person;
    ubyte side;
    @MaxLength(32) string place;
    Task task;
    Aim aim;                                /// ward and others: the person of the goal that protects
    @Optional @Ref!LookDef LookId look;     /// what they bring
}

/// With so many players every enemy is born with this passive. Without a row they are as their class is.
@Table("mission_sizes") struct MissionSizeDef
{
    @Key @Numbered uint id;
    @Ref!MissionDef MissionId mission;
    ubyte players;
    @Ref!SpellDef SpellId spell;
}

struct MissionTables
{
    MissionDef[] missions;
    MissionStageDef[] stages;
    MissionGoalDef[] goals;
    MissionUnitDef[] units;
    MissionSizeDef[] sizes;
    MissionFormDef[] forms;
    PersonDef[] people;
    TalkDef[] talks;
    // only because the others name their rows
    ObjectDef[] objects;
    ConditionDef[] conditions;
    LookDef[] looks;
    TalentRowDef[] talentRows;
    TalentDef[] talents;
    MapDef[] maps;
    ClassDef[] classes;
    SpellDef[] spells;
    SpellTagDef[] tags;
    DiminishingGroupDef[] diminishingGroups;
}

/// Everything about one mission, on its map.
struct MissionPlan
{
    MissionDef def;
    MissionStageDef[] stages;               /// the first one first
    MissionGoalDef[] goals;
    MissionUnitDef[] units;
    MissionSizeDef[] sizes;
    MissionFormDef[] forms;                 /// the first one first. None: there is only one
    const(PersonDef)[] people;
    const(TalkDef)[] talks;
    Body[string] places;

    this(const MissionTables rows, MissionId id, const MapTables map) @safe
    {
        foreach (ref row; rows.missions)
            if (row.id == id)
                def = MissionDef(row.id, row.mostPlayers, row.look, row.after.dup);
        stages = rows.stages.filter!(row => row.mission == id).array.dup;
        stages.sort!((a, b) => a.order < b.order);
        goals = rows.goals.filter!(row => row.mission == id).array.dup;
        units = rows.units.filter!(row => row.mission == id).array.dup;
        sizes = rows.sizes.filter!(row => row.mission == id).array.dup;
        forms = formsOf(rows.forms, id);
        people = rows.people;
        talks = rows.talks;
        foreach (ref row; goals)
            if (row.place.length)
                places[row.place] = standingAt(map, row.place);
        foreach (ref row; units)
            places[row.place] = standingAt(map, row.place);
    }

    const(PersonDef) person(PersonId id) const @safe
    {
        foreach (ref row; people)
            if (row.id == id)
                return row;
        assert(0);
    }

    package PersonId speakerOf(TalkId id) const @safe
    {
        foreach (ref row; talks)
            if (row.id == id)
                return row.person;
        return PersonId.init;
    }

    /// Of the one whom it is about.
    string wardName() const @safe
    {
        foreach (ref goal; goals)
            if (goal.kind == GoalKind.protect)
                return person(goal.person).name;
        return null;
    }

    /// Null, or what is wrong with the rows.
    string problem() const @safe
    {
        const what = text("mission ", def.id.value, ": ");
        if (!stages.length || !def.mostPlayers)
            return what ~ "it needs stages and players";
        if (const wrong = problemOf(forms))
            return what ~ wrong;
        bool comesBy(PersonId person, const ref MissionStageDef stage)
        {
            return units.any!((ref const row) => row.person == person && stages.any!((ref const one) => one.id == row.stage && one.order <= stage.order));
        }
        foreach (i, ref stage; stages)
        {
            if (i && stages[i - 1].order == stage.order)
                return text(what, "two stages have the order ", stage.order);
            const own = goals.count!((ref const goal) => goal.stage == stage.id);
            if (!own == !stage.askMs)
                return text(what, "the stage ", stage.order, " needs goals or a question, and not both");
            if (stage.says && !comesBy(speakerOf(stage.says), stage))
                return text(what, "nobody is there who could speak in the stage ", stage.order);
        }
        foreach (ref goal; goals)
        {
            const guards = goal.kind == GoalKind.protect;
            if (guards == cast(bool) goal.stage)
                return text(what, "goal ", goal.id.value, ": to protect somebody is for the whole mission, and the rest for one stage");
            if (goal.kind == GoalKind.reach ? !goal.place.length || goal.within <= 0 : goal.kind != GoalKind.defeat && goal.kind != GoalKind.use && !goal.person)
                return text(what, "goal ", goal.id.value, " does not say whom or where");
            if ((goal.kind == GoalKind.use) != cast(bool) goal.object || goal.object && goal.count != 1)
                return text(what, "goal ", goal.id.value, " names one object exactly when that is to be used");
            const at = guards ? stages[0] : stages.filter!((ref const row) => row.id == goal.stage).front;
            if (goal.person && !comesBy(goal.person, at))
                return text(what, "goal ", goal.id.value, " names somebody who is not there");
            if (goal.kind == GoalKind.defeat && units.count!((ref const row) => row.stage == goal.stage && row.side) < goal.count)
                return text(what, "goal ", goal.id.value, " wants more enemies than there are");
        }
        const guarded = goals.any!((ref const goal) => goal.kind == GoalKind.protect);
        foreach (ref row; units)
            if ((row.aim == Aim.ward || row.aim == Aim.others) && !guarded || row.task == Task.escort && row.side)
                return text(what, "person ", row.person.value, " has nobody to go for, or walks with the wrong side");
        return null;
    }
}

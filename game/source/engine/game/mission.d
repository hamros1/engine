/// One mission of one side, as a small machine: stages one after the other, each over when its goals are met. It knows no player's name, no network and
/// no store. Whoever runs the area brings the units that it asks for, and calls before and after around each step.
module engine.game.mission;

import engine.core.ids : Id;
import engine.core.math : length, Vec3;
import engine.core.table : Key, MaxLength, Numbered, Optional, Ref, Table;
import engine.core.time : fromMs, Tick, toMs;
import engine.game.defs : ClassDef, DiminishingGroupDef, SpellDef, SpellId, SpellTagDef;
import engine.game.looks : LookDef, LookId;
import engine.game.mapdata : MapDef, MapTables, standingAt;
import engine.game.match : pursue, settle;
import engine.game.movement : Move;
import engine.game.partner : Aim;
import engine.game.people : PersonDef, PersonId;
import engine.game.space : distance;
import engine.game.talks : MissionDef, MissionId, TalkDef, TalkId;
import engine.game.unit : Body, Unit, UnitId;
import engine.game.world : Verdict, World;
import std.algorithm : all, any, canFind, count, filter, sort;
import std.array : array;
import std.conv : text;
import std.math : atan2;

alias StageId = Id!"mission stage";
alias GoalId = Id!"mission goal";

/// How hard a mission is said to be. It can turn out to be more.
enum Rank : ubyte { D, C, B, A, S }

/// Over when every goal of it is met, or with a question, when everybody wants to go on.
@Table("mission_stages") struct MissionStageDef
{
    @Key StageId id;
    @Ref!MissionDef MissionId mission;
    ubyte order;
    Rank rank;
    @Optional @Ref!TalkDef TalkId says;     /// to the whole side at any distance, when it begins
    uint askMs;                             /// go on or go home? So long there is to answer
}

/// TalkTo: somebody has spoken to the person. Reach: the person is within so many yards of a marker, or without one all who live. Defeat: so many of
/// the enemies who came in this stage are dead. Protect is never met: the mission is lost when that person falls.
enum GoalKind : ubyte { talkTo, reach, defeat, protect }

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
    Aim aim;                                /// ward: for the person of the goal that protects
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
    PersonDef[] people;
    TalkDef[] talks;
    // only because the others name their rows
    LookDef[] looks;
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
    const(PersonDef)[] people;
    TalkDef[] talks;
    Body[string] places;

    this(const MissionTables rows, MissionId id, const MapTables map) @safe
    {
        foreach (ref row; rows.missions)
            if (row.id == id)
                def = row;
        stages = rows.stages.filter!(row => row.mission == id).array.dup;
        stages.sort!((a, b) => a.order < b.order);
        goals = rows.goals.filter!(row => row.mission == id).array.dup;
        units = rows.units.filter!(row => row.mission == id).array.dup;
        sizes = rows.sizes.filter!(row => row.mission == id).array.dup;
        people = rows.people;
        talks = rows.talks.dup;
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

    private PersonId speakerOf(TalkId id) const @safe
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
            if (goal.kind == GoalKind.reach ? !goal.place.length || goal.within <= 0 : goal.kind != GoalKind.defeat && !goal.person)
                return text(what, "goal ", goal.id.value, " does not say whom or where");
            const at = guards ? stages[0] : stages.filter!((ref const row) => row.id == goal.stage).front;
            if (goal.person && !comesBy(goal.person, at))
                return text(what, "goal ", goal.id.value, " names somebody who is not there");
            if (goal.kind == GoalKind.defeat && units.count!((ref const row) => row.stage == goal.stage && row.side) < goal.count)
                return text(what, "goal ", goal.id.value, " wants more enemies than there are");
        }
        const guarded = goals.any!((ref const goal) => goal.kind == GoalKind.protect);
        foreach (ref row; units)
            if (row.aim == Aim.ward && !guarded || row.task == Task.escort && row.side)
                return text(what, "person ", row.person.value, " has nobody to go for, or walks with the wrong side");
        return null;
    }
}

/// How far one goal is.
struct GoalState
{
    GoalId goal;
    ubyte have, need;
}

/// The players are on side 0, as the only side with goals.
final class Mission
{
    enum ubyte side = 0;

    const MissionPlan plan;

    private struct Came
    {
        UnitId unit;
        MissionUnitDef row;
    }

    private enum Choice : ubyte { none, on, home }

    private UnitId[] players;
    private Choice[] choices;
    private Came[] there;
    private MissionUnitDef[] coming;        /// for this stage, and not there yet
    private size_t at;
    private Tick asked;                     /// since when
    private bool[] met;                     /// of the goals of the plan
    private bool isSaid;                    /// the words of this stage
    private Verdict verdict = Verdict.open;
    private bool began;

    private bool[] isAway;                  /// of the players

    enum float dangerWithin = 15, companyWithin = 30;       // yards around whoever is escorted. Ours

@safe:

    this(const MissionPlan plan, const UnitId[] players)
    in (players.length)
    {
        this.plan = plan;
        this.players = players.dup;
        choices.length = isAway.length = players.length;
        met.length = plan.goals.length;
        coming = arrivals;
    }

    ref const(MissionStageDef) stage() const
    {
        return plan.stages[at];
    }

    // ---- between two steps

    /// Whoever has to come now. Each is brought once, and then named with came.
    const(MissionUnitDef)[] due() const
    {
        return coming;
    }

    Body placeOf(const MissionUnitDef row) const
    {
        return plan.places[row.place];
    }

    /// What this one is born with.
    SpellId[] givenTo(const MissionUnitDef row) const
    {
        if (row.side != side)
            foreach (ref size; plan.sizes)
                if (size.players == players.length)
                    return [size.spell];
        return null;
    }

    void came(const MissionUnitDef row, UnitId unit)
    {
        there ~= Came(unit, row);
        coming = coming.filter!(one => one.id != row.id).array;
    }

    /// Just before a step, when everybody has come. Whoever fell stands up again beside whom they protect, once nobody is left to fight. Gives those.
    UnitId[] before(World world)
    {
        UnitId[] risen;
        if (!began)
            pursue(world, side);
        began = true;
        if (verdict != Verdict.open)
            settle(world, side, verdict);
        if (verdict != Verdict.open || isDangerous(world))
            return risen;
        foreach (player; players)
            if (world.exists(player) && !world.unit(player).alive)
            {
                world.restore(player, Body(besideWhom(world, player), world.unit(player).body_.facing));
                risen ~= player;
            }
        return risen;
    }

    /// Just after it.
    void after(const World world)
    {
        if (verdict != Verdict.open)
            return;
        if (isLost(world))
        {
            verdict = Verdict.lost;
            return;
        }
        if (stage.askMs)
        {
            // Whoever is not here has no say, and silence is no
            if (choices.canFind(Choice.home) || world.now >= asked + fromMs(stage.askMs))
                verdict = Verdict.home;
            else if (hasAgreed(world))
                advance(world);
            return;
        }
        bool isOver = true;
        foreach (i, ref goal; plan.goals)
            if (goal.stage == stage.id)
            {
                met[i] |= stateOf(world, i).have >= goal.count;
                isOver &= met[i];
            }
        if (isOver)
            advance(world);
    }

    /// Somebody of the side has spoken to this unit. Gives what it says, which is what it last told everybody.
    TalkId hear(UnitId unit)
    {
        const person = personOf(unit);
        if (!person)
            return TalkId.init;
        foreach (i, ref goal; plan.goals)
            if (goal.stage == stage.id && goal.kind == GoalKind.talkTo && goal.person == person)
                met[i] = true;
        foreach_reverse (ref one; plan.stages[0 .. at + 1])
            if (plan.speakerOf(one.says) == person)
                return one.says;
        return TalkId.init;
    }

    /// To the question of this stage. Whoever has answered keeps to it.
    void answer(UnitId player, bool goesOn)
    {
        foreach (i, one; players)
            if (one == player && stage.askMs && choices[i] == Choice.none)
                choices[i] = goesOn ? Choice.on : Choice.home;
    }

    /// Whether they have a connection. Nobody waits for the answer of whoever has none.
    void hasConnection(UnitId player, bool has)
    {
        foreach (i, one; players)
            if (one == player)
                isAway[i] = !has;
    }

    // ---- what there is to tell

    /// The words that this stage begins with and who says them, once.
    bool takeSaid(out TalkId talk, out UnitId speaker)
    {
        if (isSaid || !stage.says)
            return false;
        const person = plan.speakerOf(stage.says);
        foreach (ref one; there)
            if (one.row.person == person)
                speaker = one.unit;
        if (!speaker)
            return false;                   // not there yet
        isSaid = true;
        talk = stage.says;
        return true;
    }

    Verdict outcome() const
    {
        return verdict;
    }

    /// Of this stage, in the order of the rows. Without goals: it asks.
    GoalState[] goals(const World world) const
    {
        GoalState[] all;
        foreach (i, ref goal; plan.goals)
            if (goal.stage == stage.id)
                all ~= stateOf(world, i);
        return all;
    }

    /// Whether everybody is asked now, and how long they still have.
    bool asks(const World world, out uint leftMs) const
    {
        if (!stage.askMs || verdict != Verdict.open)
            return false;
        const ends = asked + fromMs(stage.askMs);
        leftMs = world.now < ends ? cast(uint) toMs(ends - world.now) : 0;
        return true;
    }

    bool hasAnswered(UnitId player) const
    {
        foreach (i, one; players)
            if (one == player)
                return choices[i] != Choice.none;
        return true;
    }

    bool escorts(UnitId unit) const
    {
        return there.any!((ref const one) => one.unit == unit && one.row.task == Task.escort);
    }

    /// The one whom the mission is about, if there is one.
    UnitId ward() const
    {
        foreach (ref goal; plan.goals)
            if (goal.kind == GoalKind.protect)
                foreach (ref one; there)
                    if (one.row.person == goal.person)
                        return one.unit;
        return UnitId.init;
    }

    /// The next step of somebody who is escorted, straight to where they are to go. Whoever pushes them away only makes the way longer.
    Move next(const World world, UnitId unit) const
    {
        const here = world.unit(unit).body_;
        const stands = Move(Vec3.init, here.facing);
        if (verdict != Verdict.open)
            return stands;
        const person = personOf(unit);
        foreach (i, ref goal; plan.goals)
            if (goal.stage == stage.id && goal.kind == GoalKind.reach && goal.person == person && !met[i])
            {
                auto way = plan.places[goal.place].position - here.position;
                way.z = 0;
                const facing = cast(float) atan2(way.y, way.x);
                if (nearest(world, unit, false) <= dangerWithin || nearest(world, unit, true) > companyWithin)
                    return Move(Vec3.init, facing);
                return Move(way, facing, false, true);
            }
        return stands;
    }

    private PersonId personOf(UnitId unit) const
    {
        foreach (ref one; there)
            if (one.unit == unit)
                return one.row.person;
        return PersonId.init;
    }

    private MissionUnitDef[] arrivals() const
    {
        return plan.units.filter!(row => row.stage == stage.id).array.dup;
    }

    private void advance(const World world)
    {
        if (at + 1 == plan.stages.length)
        {
            verdict = Verdict.won;
            return;
        }
        at++;
        asked = world.now;
        isSaid = false;
        choices[] = Choice.none;
        coming ~= arrivals;
    }

    /// How far away the nearest one alive is, of the players or of the enemies.
    private float nearest(const World world, UnitId from, bool friends) const
    {
        float gap = float.infinity;
        foreach (ref unit; world.units)
        {
            if (unit.gone || !unit.alive || (friends ? !players.canFind(unit.id) : unit.side == side))
                continue;
            const far = distance(world.unit(from), unit);
            gap = far < gap ? far : gap;
        }
        return gap;
    }

    /// Whoever still has to come counts: nobody stands up into the next blow.
    private bool isDangerous(const World world) const
    {
        return coming.any!((ref const row) => row.side != side) || world.units.any!((ref const unit) => !unit.gone && unit.alive && unit.side != side);
    }

    private Vec3 besideWhom(const World world, UnitId fallen) const
    {
        const guarded = ward;
        return world.unit(guarded ? guarded : fallen).body_.position;
    }

    private bool isLost(const World world) const
    {
        foreach (ref goal; plan.goals)
            if (goal.kind == GoalKind.protect)
                foreach (ref one; there)
                    if (one.row.person == goal.person && !world.unit(one.unit).alive)
                        return true;
        return !players.any!(player => world.exists(player) && world.unit(player).alive);
    }

    private bool hasAgreed(const World world) const
    {
        bool somebody;
        foreach (i, player; players)
        {
            if (!world.exists(player) || isAway[i])
                continue;
            if (choices[i] != Choice.on)
                return false;
            somebody = true;
        }
        return somebody;
    }

    private GoalState stateOf(const World world, size_t i) const
    {
        const goal = &plan.goals[i];
        size_t have;
        if (met[i])
            have = goal.count;
        else
            final switch (goal.kind)
            {
            case GoalKind.reach:
                const to = plan.places[goal.place].position;
                bool isThere(const ref Unit unit) { return length(unit.body_.position - to) <= goal.within; }
                if (goal.person)
                    have = there.any!((ref const one) => one.row.person == goal.person && isThere(world.unit(one.unit)));
                else
                    have = players.all!(player => !world.exists(player) || !world.unit(player).alive || isThere(world.unit(player)));
                break;
            case GoalKind.defeat:
                have = there.count!((ref const one) => one.row.stage == stage.id && one.row.side != side && !world.unit(one.unit).alive);
                break;
            case GoalKind.talkTo, GoalKind.protect:
                break;
            }
        return GoalState(goal.id, cast(ubyte)(have < goal.count ? have : goal.count), goal.count);
    }
}

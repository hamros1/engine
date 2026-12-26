/// One mission of one side, as a small machine: stages one after the other, each over when its goals are met. It knows no player's name, no network and
/// no store. Whoever runs the area brings the units that it asks for, and calls before and after around each step.
module engine.game.mission;

public import engine.game.missionrows;

import engine.core.math : length, Vec3;
import engine.core.time : fromMs, Tick, toMs;
import engine.game.defs : SpellId, Stat;
import engine.game.match : pursue, settle;
import engine.game.movement : Move;
import engine.game.objectdefs : ObjectId;
import engine.game.partner : reachesWithin;
import engine.game.people : PersonId;
import engine.game.space : distance;
import engine.game.talks : TalkId;
import engine.game.unit : Body, Unit, UnitId;
import engine.game.world : Verdict, World;
import std.algorithm : all, any, canFind, count, filter, min;
import std.array : array;
import std.math : atan2;

/// How far one goal is.
struct GoalState
{
    GoalId goal;
    ubyte have, need;
}

/// Why it was lost: a goal that must hold for the whole mission, all players lie there, or the time.
enum Loss : ubyte { none, goal, fallen, time }

/// The players are on side 0, as the only side with goals.
final class Mission
{
    enum ubyte side = 0;

    const MissionPlan plan;
    const MissionFormDef form;              /// in which its enemies show themselves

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
    private Loss loss;
    private GoalId broken;
    private UnitId[] resting;               /// enemies who fight nobody, in the last step
    private bool began;
    private Tick calm;                      /// since when nobody is left to fight, or the last time somebody recovered

    private bool[] isAway;                  /// of the players

    enum float dangerWithin = reachesWithin, companyWithin = 30;       // yards around whoever is escorted. Ours
    enum uint recoverMs = 5000, recoverPart = 3;                // a third of all health, as a creature that nobody fights (vmangos, Creature::RegenerateHealth)

@safe:

    this(const MissionPlan plan, const UnitId[] players, ubyte form = 1)
    in (players.length && hasForm(plan.forms, form))
    {
        this.plan = plan;
        this.form = formAt(plan.forms, form);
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
        if (row.side == side)
            return null;
        auto given = givenByNumber;
        if (form.spell)
            given ~= form.spell;
        return given;
    }

    /// And whoever comes to help one of them: what the number of players gives, but not what the form does.
    SpellId[] givenByNumber() const
    {
        SpellId[] given;
        foreach (ref size; plan.sizes)
            if (size.players == players.length)
                given ~= size.spell;
        return given;
    }

    void came(const MissionUnitDef row, UnitId unit)
    {
        there ~= Came(unit, row);
        coming = coming.filter!(one => one.id != row.id).array;
    }

    /// Just before a step, when everybody has come. Once nobody is left to fight, whoever fell stands up again beside whom they protect, and that one
    /// recovers. Gives those who stood up.
    UnitId[] before(World world)
    {
        UnitId[] risen;
        if (!began)
            pursue(world, side);
        began = true;
        if (verdict != Verdict.open)
            settle(world, side, verdict);
        if (verdict != Verdict.open || isDangerous(world))
        {
            calm = world.now;
            return risen;
        }
        if (ward && world.now >= calm + fromMs(recoverMs))
        {
            calm = world.now;
            auto guarded = &world.unit(ward);
            const most = cast(int) guarded.stat(Stat.maxHealth);
            if (guarded.alive)
                guarded.health = min(most, guarded.health + most / recoverPart);
        }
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
        if (world.ended)                    // the time is up
        {
            verdict = world.verdicts[side];
            loss = verdict == Verdict.lost ? Loss.time : Loss.none;
            return;
        }
        loss = lossIn(world, broken);
        if (loss != Loss.none)
        {
            verdict = Verdict.lost;
            return;
        }
        const fallen = !players.any!(player => world.exists(player) && world.unit(player).alive);
        if (stage.askMs && !fallen)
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
        // Ours, the user's word of 25 December 2026: what is met in this step counts before the fall of the last player in it. It has to end the mission,
        // since nobody is left for another stage.
        if (isOver && (!fallen || !stage.askMs && at + 1 == plan.stages.length))
            advance(world);
        else if (fallen)
        {
            verdict = Verdict.lost;
            loss = Loss.fallen;
        }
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
        foreach_reverse (ref one; plan.stages[0 .. at + isSaid])
            if (plan.speakerOf(one.says) == person)
                return one.says;
        return TalkId.init;
    }

    /// Somebody of the side has used this. It counts for all of them.
    void use(ObjectId object)
    {
        foreach (i, ref goal; plan.goals)
            if (goal.stage == stage.id && goal.kind == GoalKind.use && goal.object == object)
                met[i] = true;
    }

    /// Whether it is for another stage: until then, and after it, nobody can use it.
    bool isClosed(ObjectId object) const
    {
        return plan.goals.any!((ref const goal) => goal.object && goal.object == object)
            && !plan.goals.any!((ref const goal) => goal.object == object && goal.stage == stage.id);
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

    /// The words that this stage begins with and who says them, once. Where enemies come with it, as soon as one of them goes for somebody.
    bool takeSaid(out TalkId talk, out UnitId speaker)
    {
        if (isSaid || !stage.says || isQuiet)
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

    /// Whether enemies have come with this stage, and all of them still go for nobody.
    private bool isQuiet() const
    {
        bool isThere(ref const Came one) { return one.row.stage == stage.id && one.row.side != side; }
        return there.any!isThere && !there.any!((ref const one) => isThere(one) && !resting.canFind(one.unit));
    }

    Verdict outcome() const
    {
        return verdict;
    }

    /// Of this stage, in the order of the rows, and then what holds for the whole mission. Without any of its stage: it asks.
    GoalState[] goals(const World world) const
    {
        GoalState[] all;
        foreach (id; [stage.id, StageId.init])
            foreach (i, ref goal; plan.goals)
                if (goal.stage == id)
                    all ~= stateOf(world, i);
        return all;
    }

    /// Why it was lost, and with a goal which one.
    Loss lostBy(out GoalId goal) const
    {
        goal = broken;
        return loss;
    }

    /// Those of the enemies who go for nobody: they are no danger, wherever they stand. Said before each step, and again after it.
    void rest(UnitId[] units)
    {
        resting = units;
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
            if (unit.gone || !unit.alive || (friends ? !players.canFind(unit.id) : !fights(unit)))
                continue;
            const far = distance(world.unit(from), unit);
            gap = far < gap ? far : gap;
        }
        return gap;
    }

    private bool fights(const ref Unit unit) const
    {
        return unit.side != side && !resting.canFind(unit.id);
    }

    /// Whoever still has to come counts: nobody stands up into the next blow. Whoever only stands guard does not.
    private bool isDangerous(const World world) const
    {
        return coming.any!((ref const row) => row.side != side) || world.units.any!((ref const unit) => !unit.gone && unit.alive && fights(unit));
    }

    private Vec3 besideWhom(const World world, UnitId fallen) const
    {
        const guarded = ward;
        return world.unit(guarded ? guarded : fallen).body_.position;
    }

    /// Whoever is protected has fallen. No other goal makes up for that.
    private Loss lossIn(const World world, out GoalId goal_) const
    {
        foreach (ref goal; plan.goals)
            if (goal.kind == GoalKind.protect)
                foreach (ref one; there)
                    if (one.row.person == goal.person && !world.unit(one.unit).alive)
                    {
                        goal_ = goal.id;
                        return Loss.goal;
                    }
        return Loss.none;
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
                {
                    // Nobody waits for the dead, or for somebody whose line is lost
                    bool somebody, missing;
                    foreach (n, player; players)
                        if (world.exists(player) && world.unit(player).alive && !isAway[n])
                            (isThere(world.unit(player)) ? somebody : missing) = true;
                    have = somebody && !missing;
                }
                break;
            case GoalKind.defeat:
                have = there.count!((ref const one) => one.row.stage == stage.id && one.row.side != side && !world.unit(one.unit).alive);
                break;
            case GoalKind.talkTo, GoalKind.protect, GoalKind.use:
                break;
            }
        return GoalState(goal.id, cast(ubyte)(have < goal.count ? have : goal.count), goal.count);
    }
}

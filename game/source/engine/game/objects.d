/// The things of one place that can be used, and who is using them. Everybody finds the same thing in the same state.
/// WoW's client casts the spell of a lock at the thing; here whoever runs the place lends them that spell while they do it.
module engine.game.objects;

public import engine.game.objectdefs;

import engine.core.math : length, Vec3;
import engine.core.time : fromMs, Tick;
import engine.game.defs : SpellId;
import engine.game.events : CastFailure, CastLaunched;
import engine.game.step : Command, StopCasting, UseSpell;
import engine.game.talks : Mark, TalkFacts, TalkId, TalkRows;
import engine.game.unit : Body, UnitId;
import engine.game.world : World;
import std.algorithm : any, filter;
import std.array : array;
import std.conv : text;
import std.sumtype : match;

struct ObjectPlan
{
    ObjectDef def;
    Body place;
}

/// All of one place, with what there is to read on them.
struct ObjectsPlan
{
    const(ObjectPlan)[] all;
    TalkRows talks;

    bool isRead(ObjectId id) const @safe
    {
        return talks.talks.any!((ref const talk) => talk.object == id);
    }

    /// Null, or what is wrong with the rows.
    string problem() const @safe
    {
        foreach (ref one; all)
            if (isRead(one.def.id) && (one.def.spell || one.def.usedThing.length || one.def.backMs))
                return text("the object ", one.def.id.value, " is there to be read, so nobody uses it up");
        return null;
    }
}

/// So near one must be: WoW's INTERACTION_DISTANCE in GameObject_C.h, for whatever has something to read. From middle to middle; there it is to the box.
enum float useYards = 5.56f;

/// Whether they can lay hands on what stands there.
bool mayReach(const World world, UnitId who, const Body place) @safe
{
    return whyBeyond(world, who, place) == CastFailure.none;
}

/// Alive, near, and with nothing solid in between, or what is wrong. What stands around the thing itself is in nobody's way.
CastFailure whyBeyond(const World world, UnitId who, const Body place) @safe
{
    enum float around = 1;                  // yards. Ours
    const unit = &world.unit(who);
    auto to = place.position - unit.body_.position;
    const far = length(to);
    if (!unit.alive)
        return CastFailure.dead;
    if (far > useYards)
        return CastFailure.outOfRange;
    if (far <= around)
        return CastFailure.none;
    const eyes = unit.body_.position + Vec3(0, 0, world.rules.movement.bodyHeight);
    return world.map.isClear(eyes, eyes + to * ((far - around) / far)) ? CastFailure.none : CastFailure.notInSight;
}

struct Objects
{
    private static struct Standing
    {
        const(ObjectPlan)* plan;
        bool used;
        bool closed;                        /// its mission does not ask for it now
        Tick back;
    }

    private static struct Using
    {
        UnitId who;
        size_t what;
        uint request;                       /// the player's own number for it
        bool begun;                         /// the spell was asked for
    }

    private Standing[] all;
    private Using[] hands;
    private TalkRows talks;

@safe:

    this(const ObjectsPlan plan)
    {
        foreach (i; 0 .. plan.all.length)
            all ~= Standing(&plan.all[i]);
        talks = TalkRows(plan.talks.conditions, plan.talks.talks, plan.talks.options, plan.talks.missions);
    }

    /// Each, in the order of the rows.
    void each(scope void delegate(ref const ObjectPlan plan, bool used, bool closed) @safe tell) const
    {
        foreach (ref one; all)
            tell(*one.plan, one.used, one.closed);
    }

    /// Before each step: which of them nobody may use now, however near.
    void close(scope bool delegate(ObjectId id) @safe isClosed)
    {
        foreach (ref one; all)
            one.closed = isClosed(one.plan.def.id);
    }

    /// Whether this one may be used by them now.
    bool isOpen(const World world, UnitId who, ObjectId id) const
    {
        return whyNot(world, who, id) == CastFailure.none;
    }

    private CastFailure whyNot(const World world, UnitId who, ObjectId id) const
    {
        foreach (ref one; all)
            if (one.plan.def.id == id)
                return one.used || one.closed ? CastFailure.badTarget : whyBeyond(world, who, one.plan.place);
        return CastFailure.badTarget;
    }

    /// Which spell it takes, or none.
    SpellId spellOf(ObjectId id) const
    {
        foreach (ref one; all)
            if (one.plan.def.id == id)
                return one.plan.def.spell;
        return SpellId.init;
    }

    /// On which of them there is a mission for whoever these facts are about.
    void eachMark(const TalkFacts facts, scope void delegate(ObjectId id, Mark mark) @safe tell) const
    {
        foreach (ref one; all)
            if (const mark = talks.markOf(talks.greeting(one.plan.def.id, facts).id, facts))
                tell(one.plan.def.id, mark);
    }

    /// What there is to read on it for them, or nothing.
    TalkId read(ObjectId id, const TalkFacts facts) const
    {
        return talks.greeting(id, facts).id;
    }

    TalkRows rows() const
    {
        return talks;
    }

    /// Somebody lays hands on it, or this is why not. It is up to command to begin. Once more on the same thing changes nothing, and nobody goes over
    /// to another while the cast for the first runs: the one spell would open both.
    CastFailure use(const World world, UnitId who, ObjectId id, uint request = 0)
    {
        if (const reason = whyNot(world, who, id))
            return reason;
        foreach (ref hand; hands)
            if (hand.who == who)
            {
                if (all[hand.what].plan.def.id == id)
                    return CastFailure.none;
                if (casts(world, hand))
                    return CastFailure.casting;
            }
        hands = hands.filter!((ref hand) => hand.who != who).array;
        foreach (i, ref one; all)
            if (one.plan.def.id == id)
                hands ~= Using(who, i, request);
        return CastFailure.none;
    }

    /// Before a step: whoever has begun gets the spell for it.
    void command(World world, ref Command[] commands)
    {
        foreach (ref hand; hands)
        {
            const thing = &all[hand.what], spell = thing.plan.def.spell;
            if (!world.exists(hand.who))
                continue;
            auto unit = &world.unit(hand.who);
            unit.lent = spell;
            unit.lentAt = thing.plan.place;
            if (thing.used || thing.closed) // somebody was faster
            {
                if (casts(world, hand))
                    commands ~= Command(hand.who, typeof(Command.action)(StopCasting()));
                else if (unit.queued.spell == spell)
                    unit.queued = typeof(unit.queued).init;     // and what they cast before it goes on
            }
            else if (spell && !hand.begun)
                commands ~= Command(hand.who, typeof(Command.action)(UseSpell(spell, hand.who, hand.request)));
            hand.begun = true;
        }
    }

    /// After it: what is due is at rest again. Gives those that were used in the step, each once.
    ObjectId[] after(World world)
    {
        foreach (ref one; all)
            if (one.used && one.plan.def.backMs && world.now >= one.back)
                one.used = false;
        ObjectId[] done;
        void finish(size_t what)
        {
            auto one = &all[what];
            if (one.used)
                return;
            one.used = true;
            one.back = world.now + fromMs(one.plan.def.backMs);
            done ~= one.plan.def.id;
        }
        // In the order in which it happened: of two who end together the first one has done it
        foreach (ref event; world.events)
            event.match!(
                (const CastLaunched cast_) {
                    foreach (ref hand; hands)
                        if (hand.who == cast_.caster && all[hand.what].plan.def.spell == cast_.spell)
                            finish(hand.what);
                },
                (const _) {});
        foreach (ref hand; hands)
            if (!all[hand.what].plan.def.spell)
                finish(hand.what);
        foreach (ref hand; hands)
            if (!isBusy(world, hand) && world.exists(hand.who))
                world.unit(hand.who).lent = typeof(world.unit(hand.who).lent).init;
        hands = hands.filter!((ref hand) => isBusy(world, hand)).array;
        return done;
    }

    /// Its spell may also still wait for the end of another cast.
    private bool isBusy(const World world, const Using hand) const
    {
        const spell = all[hand.what].plan.def.spell;
        return !hand.begun || casts(world, hand) || spell && world.exists(hand.who) && world.unit(hand.who).queued.spell == spell;
    }

    private bool casts(const World world, const Using hand) const
    {
        return world.exists(hand.who) && world.unit(hand.who).isCasting && world.unit(hand.who).cast_.spell == all[hand.what].plan.def.spell;
    }
}

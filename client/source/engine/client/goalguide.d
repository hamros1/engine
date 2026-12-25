/// Where the player has to go for the open goal, and whether they get there. It follows from the rows of the goal, its kind, person, place and object, so
/// that a new mission has it by itself. All ours.
module engine.client.goalguide;

import engine.client.errandrows : ErrandRows;
import engine.client.online : Online;
import engine.client.play : Play;
import engine.client.view.things : Things;
import engine.client.view.zones : groundAt;
import engine.core.math : length, Vec3;
import engine.game.collision : CollisionMap;
import engine.game.mission : GoalKind, MissionGoalDef;
import engine.game.people : PersonId;
import engine.game.unit : UnitId;
import engine.protocol.errands : GoalNews;
import engine.uimodel.views : GoalMark;
import wire = engine.protocol.messages;
import std.math : sqrt;

private enum float over = 2.5f;             /// yards between a place and its flame
private enum float eyes = 1.9f;             /// yards over the ground, to see along a way

/// Left: how far what the goal is about still has to go, in yards. For a cart that is its own way, and not that of whoever walks beside it.
package struct Guidance
{
    GoalMark mark;
    float left = 0;
}

/// On a mission. Whoever has to be defeated has the red arrow of every enemy, and whoever has to be protected has a frame.
package Guidance guidanceTo(Online online, Play play, const GoalNews[] goals)
{
    const rows = &play.presentation.looks.errands;
    foreach (ref news; goals)
    {
        const goal = rows.kindOf(news.goal);
        if (!goal || !goal.stage || news.have >= news.need)
            continue;
        const feet = play.world.unit(play.own).body_.position;
        final switch (goal.kind)
        {
            case GoalKind.talkTo:
                if (const who = find(online, *rows, goal.person))
                    return at(who.value, play.world.unit(who).body_.position, feet);
                break;
            case GoalKind.reach:
                Vec3 place;
                const known = play.presentation.placeCalled(goal.place, place);
                if (!goal.person)
                    return known ? Guidance(GoalMark(true, 0, place + Vec3(0, 0, over), flat(place - feet)), flat(place - feet)) : Guidance.init;
                if (const who = find(online, *rows, goal.person))
                {
                    const stands = play.world.unit(who).body_.position;
                    auto found = at(who.value, stands, feet);
                    if (known)
                        found.left = flat(place - stands);
                    return found;
                }
                break;
            case GoalKind.use:
                if (const thing = play.presentation.things.find(goal.object.value))
                    return at(Things.numberOf(thing.object), thing.position, feet);
                break;
            case GoalKind.defeat:
            case GoalKind.protect:
                break;
        }
        return Guidance.init;
    }
    return Guidance.init;
}

/// Where nobody has a mission yet, to what the lanterns lead to.
package Guidance guidanceOut(Play play)
{
    const map = play.world.map, feet = play.world.unit(play.own).body_.position;
    foreach (ref thing; play.presentation.things.all)
        if (thing.leads.length)
        {
            const mark = along(thing.way, thing.position, feet, (from, to) => map.isClear(from, to), place => groundAt(map, place));
            return Guidance(mark, mark.yards);
        }
    return Guidance.init;
}

private Guidance at(uint number, Vec3 position, Vec3 feet)
{
    const far = flat(position - feet);
    return Guidance(GoalMark(true, number, position, far), far);
}

private float flat(Vec3 way) @safe
{
    return sqrt(way.x * way.x + way.y * way.y);
}

/// People have no number on the client. Nobody who plays can be taken for one.
private UnitId find(Online online, const ref ErrandRows rows, PersonId person)
{
    foreach (ref row; rows.people)
        if (row.id == person)
            foreach (id, ref unit; online.client.world.units)
                if (unit.kind == wire.UnitKind.creature && unit.name == row.name)
                    return online.view.local(id);
    return UnitId.init;
}

/// The farthest place on the way to its end that one can walk to in a straight line, so that nothing points through a wall. What rises into the sky is no place
/// to go to. If nothing of the way is seen, it is the nearest place on it.
package GoalMark along(const Vec3[] way, Vec3 end, Vec3 feet, scope bool delegate(Vec3 from, Vec3 to) sees, scope float delegate(Vec3 place) ground)
{
    enum float highest = 5;                 // yards over the ground
    static struct Step { Vec3 foot, flame; }
    Step[] steps;
    foreach (place; way)
    {
        const foot = Vec3(place.x, place.y, floorUnder(place, ground, highest));
        if (place.z - foot.z < highest)
            steps ~= Step(foot, place);
    }
    steps ~= Step(end, end + Vec3(0, 0, over));
    size_t best = steps.length;
    foreach_reverse (i, ref step; steps)
        if (sees(feet + Vec3(0, 0, eyes), step.foot + Vec3(0, 0, eyes)))
        {
            best = i;
            break;
        }
    if (best == steps.length)
    {
        best = 0;
        foreach (i, ref step; steps)
            if (flat(step.foot - feet) < flat(steps[best].foot - feet))
                best = i;
    }
    float yards = flat(steps[best].foot - feet);
    foreach (i; best + 1 .. steps.length)
        yards += flat(steps[i].foot - steps[i - 1].foot);
    return GoalMark(true, 0, steps[best].flame, yards);
}

/// It is found from a little above it, so one asks from higher and higher. Nothing near: as deep as was asked.
private float floorUnder(Vec3 place, scope float delegate(Vec3 place) ground, float deepest)
{
    foreach (down; 0 .. cast(int) deepest + 1)
    {
        const from = place - Vec3(0, 0, down), found = ground(from);
        if (found != from.z)
            return found;
    }
    return place.z - deepest;
}

/// Whether the player gets any further with one goal.
package struct Patience
{
    enum float waitMs = 30_000, nearer = 2;         // yards

    private ulong goal;
    private float best = 0;
    private double since = 0;
    uint stuck;                             /// one more each time that they did not for so long

    /// Goal is another number with every step of the mission. Rests: they have something else to do, or somebody speaks.
    void watch(ulong goal, float left, bool rests, double nowMs) @safe
    {
        if (goal != this.goal || rests || left <= best - nearer)
        {
            this.goal = goal;
            best = left;
            since = nowMs;
        }
        else if (nowMs - since >= waitMs)
        {
            stuck++;
            since = nowMs;
        }
    }
}

@safe unittest // Nothing for 30 s: once. Two yards nearer, a new goal and a fight begin the 30 s anew, and one yard does not
{
    Patience one;
    one.watch(1, 50, false, 1000);
    one.watch(1, 49, false, 30_900);
    assert(!one.stuck);
    one.watch(1, 49, false, 31_000);
    one.watch(1, 49, false, 31_100);
    assert(one.stuck == 1);
    one.watch(1, 48, false, 50_000);
    one.watch(1, 48, false, 79_900);
    assert(one.stuck == 1);
    one.watch(2, 48, false, 80_100);
    one.watch(2, 48, true, 100_000);
    one.watch(2, 48, false, 129_900);
    assert(one.stuck == 1);
    one.watch(2, 48, false, 130_000);
    assert(one.stuck == 2);
}

unittest // Round a corner it is the corner, and the yards go along the way: 10 to it and 20 on. Once the end is seen it is the end. What is 8 yards up is no step
{
    const way = [Vec3(0, 0, 3.8f), Vec3(10, 0, 3.8f), Vec3(10, 15, 3.8f), Vec3(10, 18, 8)];
    const end = Vec3(10, 20, 0);
    float ground(Vec3 place) { return place.z < 5 ? 0 : place.z; }
    // a wall along y = 5 that ends at x = 9
    bool sees(Vec3 from, Vec3 to) { return to.y <= 5 || from.x > 9; }
    const first = along(way, end, Vec3(0, 0, 0), &sees, &ground), then = along(way, end, Vec3(10, 0, 0), &sees, &ground);
    assert(first.there && first.at == Vec3(10, 0, 3.8f) && first.yards == 30);
    assert(then.at == Vec3(10, 20, 2.5f) && then.yards == 20);
    const blind = along(way, end, Vec3(3, -4, 0), (from, to) => false, &ground);
    assert(blind.at == Vec3(0, 0, 3.8f) && blind.yards == 5 + 10 + 20);
}

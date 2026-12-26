/// Where somebody can stand who comes to a place where others may stand already. Asked of the solid world alone.
module engine.game.arriving;

import engine.core.math : length, normalized, Vec3;
import engine.core.time : ticksPerSecond;
import engine.game.collision : CollisionMap;
import engine.game.defs : MovementDef;
import engine.game.movement : capsuleAt, MoveLimits, stepBody;
import engine.game.unit : Body;
import engine.game.world : World;
import std.algorithm : any;
import std.math : abs, atan2, ceil, cos, PI, sin;

@safe:

/// How far down one looks for the ground, in yards. Ours.
package enum float deepest = 12;

/// Where everybody stands who is there.
Vec3[] feetIn(const World world)
{
    Vec3[] all;
    foreach (ref unit; world.units)
        if (!unit.gone)
            all ~= unit.body_.position;
    return all;
}

/// This place, or a step beside whoever stands there: to the right or the left of the way one looks, or somewhere else around it where there is room and ground, and
/// where one can walk to from there. Without such a place this one itself. It has to be on the ground, and taken are the feet of everybody but the newcomer.
Vec3 placeBeside(const CollisionMap map, const ref MovementDef rules, const Body start, const Vec3[] taken, scope bool delegate(Vec3) @safe isFree)
{
    enum float aside = 1.5f;                // yards. Ours
    static immutable float[7] turns = [-90, 90, -135, 135, -45, 45, 180];
    const place = start.position;
    bool isTaken(Vec3 at) { return taken.any!(one => length(one - at) < 2 * rules.bodyRadius); }
    if (!isTaken(place))
        return place;
    foreach (turn; turns)
    {
        const angle = start.facing + turn * float(PI) / 180;
        const level = place + Vec3(cos(angle), sin(angle), 0) * aside, at = onGround(map, rules, level);
        const hasGround = map.below(level + Vec3(0, 0, rules.bodyRadius), rules.bodyRadius, rules.stepHeight).found;
        if (isFree(level) && hasGround && !isTaken(at) && leadsTo(map, rules, place, at))
            return at;
    }
    return place;
}

/// Nothing touches the body, and nothing goes through it.
bool isFree(const CollisionMap map, const ref MovementDef rules, Vec3 feet)
{
    enum float touching = 0.01f;            // whoever stands on something touches it a little
    const body_ = capsuleAt(rules, feet);
    return map.isClear(body_.bottom, body_.top, true) && !map.isIn(body_, touching);
}

/// The same place on what is below it. Unchanged with nothing there.
package Vec3 onGround(const CollisionMap map, const ref MovementDef rules, Vec3 feet)
{
    const ground = map.below(feet + Vec3(0, 0, rules.bodyRadius), rules.bodyRadius, deepest);
    return ground.found ? feet - Vec3(0, 0, ground.drop) : feet;
}

/// Whether somebody who walks straight from one place to the other, with the steps that everybody walks with, gets there: over what one steps up on, and not through a
/// wall. It ends less than one step beside it, and on the same floor.
private bool leadsTo(const CollisionMap map, const ref MovementDef rules, Vec3 from, Vec3 to)
{
    const way = Vec3(to.x - from.x, to.y - from.y, 0);
    const far = length(way), step = rules.runSpeed / ticksPerSecond;
    auto walker = Body(from);
    walker.direction = normalized(way);
    walker.facing = atan2(way.y, way.x);
    foreach (_; 0 .. cast(int) ceil(far / step))
        stepBody(map, rules, walker, MoveLimits.init);
    const left = to - walker.position;
    return length(Vec3(left.x, left.y, 0)) < step && abs(left.z) < rules.stepHeight;
}

/// Where everybody stands when an offline fight begins.
module engine.apps.studio.starts;

import engine.apps.studio.world : Place;
import engine.core.math : length, Vec3;
import engine.core.time : ticksPerSecond;
import engine.game.control : MoveInput, OwnState, predict;
import engine.game.rules : Rules;
import engine.game.unit : Body, Medium;
import engine.server.areamaker : beside;
import std.algorithm : maxElement, minElement;
import std.math : PI;

/// Where a place is held the others begin at the start that is furthest away, and friends stand as on the server. Elsewhere ten yards apart, and three
/// beside a friend.
package Body startOf(const ref Place place, Vec3 start, bool theirs, size_t before)
{
    if (!place.starts.length)
        return Body(start + Vec3(theirs * 10.0f, before * 3.0f, 0), theirs * float(PI));
    float away(const Body one) => length(one.position - start);
    const Body mine = {position: start, facing: place.starts.minElement!away.facing};
    return beside(theirs ? place.starts.maxElement!away : mine, before);
}

/// The ground under it.
package Vec3 floorAt(const ref Place place, const Rules rules, Vec3 position)
{
    OwnState state;
    state.body_.position = position;
    state.body_.medium = Medium.air;
    foreach (i; 0 .. 10 * ticksPerSecond)
        if (state.body_.medium == Medium.air)
            predict(place.collision, rules.movement, state, MoveInput(i + 1));
    return state.body_.position;
}

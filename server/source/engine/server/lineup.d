/// How a side stands beside each other at its start. By itself, because the game offline uses it too and needs nothing else of a server that saves.
module engine.server.lineup;

import engine.core.math : Vec3;
import engine.game.unit : Body;
import std.math : cos, sin;

/// Of one side the first stands in the middle, and the others to its left and right in turn.
Body beside(Body place, size_t before) @safe
{
    enum float apart = 2;               // yards. Ours
    const steps = (before + 1) / 2 * (before % 2 ? apart : -apart);
    place.position = place.position + Vec3(-sin(place.facing), cos(place.facing), 0) * steps;
    return place;
}

@safe unittest // who looks along x has the second to the left at y 2, the third at -2, the fourth at 4
{
    foreach (i, y; [0.0f, 2, -2, 4, -4])
        assert(beside(Body.init, i).position.y == y && beside(Body.init, i).position.x == 0);
}

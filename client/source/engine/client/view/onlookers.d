/// Those who look on while the player fights: pale, and thin wherever they would hide one of the two. All numbers are ours.
module engine.client.view.onlookers;

import engine.client.view.matter : smooth;
import engine.core.math : length, Vec3;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.scene.frame : Instance;
import std.algorithm : clamp, max;
import std.math : abs, sqrt;

private enum float tall = 2, thinnest = 0.9f;               /// yards, and how much of them goes at most when they are in the way

package void standAside(Instance[] body_, const World world, Vec3 eye, Vec3 feet, scope Vec3 delegate(UnitId) feetOf)
{
    float thin = 1 - ramp(length(feet + Vec3(0, 0, tall / 2) - eye), 1.5f, 4);       // the camera itself never looks out of somebody
    foreach (ref unit; world.units)
        if (!unit.apart)
            thin = max(thin, thinnest * hides(eye, feetOf(unit.id), feet));
    foreach (ref part; body_)
    {
        part.pale = true;
        part.thin = thin;
    }
}

/// How much of the one who fights is behind the other, from 0 to 1. Seen from above first, and then by height: a camera high up looks over a head.
private float hides(Vec3 eye, Vec3 fighter, Vec3 other) pure nothrow @nogc @safe
{
    const line = fighter - eye, from = other - eye;
    const far = sqrt(max(1e-4f, line.x * line.x + line.y * line.y));
    const along = (from.x * line.x + from.y * line.y) / far, aside = abs(from.x * line.y - from.y * line.x) / far;
    const share = clamp(along / far, 0f, 1f);
    const low = from.z - line.z * share, high = low + tall;      // of the other, over the line to the feet of the one who fights
    const above = tall * share;                                 // and so high the one who fights reaches there
    const gap = max(0f, max(low - above, -high));
    return (1 - ramp(aside, 0.8f, 2)) * (1 - ramp(gap, 0, 0.7f)) * (1 - ramp(along - far, -0.3f, 0.6f)) * ramp(along, 0, 0.5f);
}

private float ramp(float x, float from, float to) pure nothrow @nogc @safe
{
    return smooth(clamp((x - from) / (to - from), 0f, 1f));
}

unittest // Between the camera and one who fights they are gone, 3 yards beside the line or behind the fighter they are not. From high up one looks over a head
{
    const eye = Vec3(0, 0, 3), fighter = Vec3(20, 0, 0);
    assert(hides(eye, fighter, Vec3(10, 0, 0)) > 0.99f);
    assert(hides(eye, fighter, Vec3(10, 3, 0)) == 0 && hides(eye, fighter, Vec3(22, 0, 0)) == 0 && hides(eye, fighter, Vec3(-5, 0, 0)) == 0);
    // from 30 up and 20 away the line is 15 above the ground halfway there
    assert(hides(Vec3(0, 0, 30), fighter, Vec3(10, 0, 0)) == 0 && hides(Vec3(0, 0, 30), fighter, Vec3(19.4f, 0, 0)) > 0.5f);
}

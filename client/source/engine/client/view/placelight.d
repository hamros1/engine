/// The light that stands over the place that both sides fight for, so that one sees from behind any wall where it is and whose. It begins over everybody's
/// head and hides nobody. Every size here is ours.
module engine.client.view.placelight;

import engine.client.view.drawn : ribbon;
import engine.core.math : Vec3, Vec4;
import engine.core.time : ticksPerSecond;
import engine.game.holding : nobody, objectiveOf;
import engine.game.world : World;
import engine.scene.effects : EffectVertex, Triangles;
import engine.scene.frame : Camera;
import std.math : PI, sin;

enum float lowest = 7;          /// yards over the place

/// Nothing where no place is held. In the colour of whoever holds it, or white.
package void placeLight(ref Triangles to, const World world, ubyte side, const ref Camera camera, Vec4 mine, Vec4 theirs)
{
    if (!objectiveOf(world))
        return;
    const holder = world.holding.holder;
    const own = holder == nobody ? Vec4(1, 0.97f, 0.88f, 1) : holder == side ? mine : theirs;
    light(to, world.holding.at, Vec3(own.x, own.y, own.z), sin(world.now.number * 2 * PI / (2.4f * ticksPerSecond)), camera);
}

/// Sharp below like a brush and lost in the sky. Only the slim stroke in the middle is thick: whoever is far behind it still shows through the rest.
private void light(ref Triangles all, Vec3 at, Vec3 colour, float beat, const ref Camera camera)
{
    static immutable float[4] heights = [lowest, 10, 34, 62], shares = [0.05f, 1, 0.8f, 0];
    const pale = colour * 0.45f + Vec3(0.55f, 0.55f, 0.55f);
    foreach (layer, width; [2.8f, 1.25f, 0.9f])
    {
        Vec3[4] places;
        float[4] wide = void;
        foreach (i, high; heights)
        {
            places[i] = at + Vec3(0, 0, high + (i ? 0 : 0.35f * beat + layer * 0.5f));
            wide[i] = shares[i] * width * (1 + 0.1f * beat);
        }
        const first = all.length;
        ribbon(all, camera, places[], wide[], 1, layer == 0 ? colour : layer == 1 ? colour * 0.25f : pale);
        if (!layer)
            foreach (ref corner; all[first .. $])
                corner.colour.w = 0.5f;
    }
}

unittest // it never comes lower than 6.65 yards over the place, and is no wider than 2.8 and a tenth of that
{
    import std.algorithm : all, any;
    import std.math : abs;

    Camera camera;
    camera.position = Vec3(-40, 0, 10);
    foreach (beat; [-1, 0, 1])
    {
        Triangles drawn;
        light(drawn, Vec3(0, 0, 0), Vec3(1, 0, 0), beat, camera);
        assert(drawn[].all!(corner => corner.position.z > 6.64f && abs(corner.position.y) < 1.55f));
        assert(drawn[].any!(corner => corner.position.z > 61));
    }
}

/// What every shader is told about one frame.
module engine.render.sharing;

import engine.core.math : lengthSquared, Mat4, Vec3, Vec4;
import engine.scene.frame : ArtStyle, Flare, frontOf, Frame;
import std.algorithm : min, sort;
import std.math : abs, tan;

/// As many as the shaders look at. Ours.
enum size_t mostLamps = 32, mostRealms = 4, mostFlares = 8;

/// The same block as in shared.glsl.
package struct Shared
{
    Mat4 projection;
    Vec4 eye, towardsSun, sun, ambient, fog;
    Vec4[6] bands;
    Vec4 forward, right, up, lampLight;
    Vec4[mostLamps] lamps;
    Vec4[mostRealms] realms, realmLooks;
    Vec4[8][mostRealms + 1] realmColours;
    Vec4 cutFrom, cutAlong, cutAcross, moonrise, clear;
    Vec4[mostFlares] flares, flareColours;
}

package Shared sharedOf(const Frame frame, float aspect)
{
    static Vec4 wide(Vec3 v, float w = 0)
    {
        return Vec4(v.x, v.y, v.z, w);
    }
    const tall = tan(frame.camera.height(aspect) / 2);
    Shared values;
    values.projection = frame.camera.projection(aspect);
    values.eye = wide(frame.camera.position, frame.lines);
    values.towardsSun = wide(frame.sky.towardsSun, frame.linesNumber % 1024);
    const left = 1 - 0.5f * frame.sky.eclipse;      // ours: dark, but everybody can still be seen
    values.sun = wide(frame.sky.sun * left, frame.sky.eclipse);
    values.ambient = wide(frame.sky.ambient * left, frame.sky.night);
    values.moonrise = wide(frame.sky.moonrise * left, frame.sky.moonrise != Vec3.init);
    values.fog = Vec4(frame.follows + frame.sky.fogStart, frame.follows + frame.sky.fogEnd, frame.black, frame.sky.ink);
    foreach (i, band; frame.sky.bands)
        values.bands[i] = wide(band * left);
    values.clear = Vec4(frame.clear, frame.clear * 1.12f, frame.clearAbove, frontOf(frame));       // ours: the edge is a narrow one of dots
    const realms = frame.realms[0 .. min($, mostRealms)];
    foreach (i, ref realm; realms)
    {
        values.realms[i] = wide(realm.centre, realm.radius);
        values.realmLooks[i] = Vec4(realm.age, 0, 0, 0);
        values.realmColours[i] = coloursOf(realm.style);
    }
    values.realmColours[mostRealms] = coloursOf(frame.cut.behind);
    values.cutFrom = wide(frame.cut.from, frame.cut.open);
    values.cutAlong = wide(frame.cut.along);
    values.cutAcross = wide(frame.cut.across);
    values.forward = wide(frame.camera.forward, realms.length);
    values.right = wide(frame.camera.right * (tall * aspect));
    values.up = wide(frame.camera.up * tall);
    const near = nearest(frame.sky.lamps, frame.camera.position + frame.camera.forward * frame.follows);
    values.lampLight = wide(frame.sky.lampLight, near.length);
    values.lamps[0 .. near.length] = near;
    foreach (i, ref flare; brightest(frame.flares))
    {
        values.flares[i] = wide(flare.at, flare.reach);
        values.flareColours[i] = wide(flare.colour);
    }
    return values;
}

/// The strongest, as many as the shaders look at. Two near each other shine fully. What is weaker and within the reach of both has less the weaker it is, down to
/// a third at 0.7 of the second, or in a crowd nobody could tell who strikes. So two that change places do not leap. The third and the 0.7 are ours.
private const(Flare)[] brightest(const(Flare)[] flares)
{
    if (flares.length < 3)
        return flares;
    static float shine(const ref Flare one) { return one.reach * (one.colour.x + one.colour.y + one.colour.z); }
    auto all = flares.dup;
    all.sort!((ref a, ref b) => shine(a) > shine(b));
    all = all[0 .. min($, mostFlares)];
    float[mostFlares] shares = 1;
    foreach (i, ref one; all)
    {
        uint near;
        foreach (ref stronger; all[0 .. i])
            if (lengthSquared(one.at - stronger.at) < stronger.reach * stronger.reach && ++near == 2)
                shares[i] = 1 - 2 / 3.0f * min(1, (1 - shine(one) / shine(stronger)) / 0.3f);
    }
    foreach (i, ref one; all)
        one.colour = one.colour * shares[i];
    return all;
}

unittest // Nine a hundred yards apart: the least is left out, the others keep their light. Three at one place: the weakest, half
// as strong as the second, has a third. At 0.85 of it, half way to 0.7, it has two thirds
{
    Flare[] far, near;
    foreach (reach; [7, 4, 9, 8, 1, 6, 5, 3, 2])
        far ~= Flare(Vec3(reach * 100, 0, 0), reach, Vec3(0.6, 0, 0));
    const seen = brightest(far);
    assert(seen.length == 8 && seen[0].reach == 9 && seen[7].reach == 2 && seen[7].colour.x == 0.6f);
    foreach (strength; [0.3f, 1f, 0.6f])
        near ~= Flare(Vec3(0, 0, 0), 5, Vec3(strength, 0, 0));
    const three = brightest(near);
    assert(three[0].colour.x == 1 && three[1].colour.x == 0.6f && abs(three[2].colour.x - 0.1f) < 1e-6);
    near[0].colour.x = 0.51f;
    assert(abs(brightest(near)[2].colour.x - 0.34f) < 1e-6);
}

/// In the order of styles.glsl.
private Vec4[8] coloursOf(const ArtStyle style)
{
    Vec4[8] colours;
    const Vec3[8] all = [style.ground, style.groundShade, style.line, style.wall, style.wallShade, style.skyLow, style.skyHigh, style.glow];
    foreach (n, colour; all)
        colours[n] = Vec4(colour.x, colour.y, colour.z, 0);
    return colours;
}

/// Where there are more lamps than the shaders look at, the far ones are left out.
private const(Vec4)[] nearest(const(Vec4)[] lamps, Vec3 middle)
{
    if (lamps.length <= mostLamps)
        return lamps;
    auto all = lamps.dup;
    all.sort!((a, b) => lengthSquared(Vec3(a.x, a.y, a.z) - middle) < lengthSquared(Vec3(b.x, b.y, b.z) - middle));
    return all[0 .. mostLamps];
}

unittest // 40 lamps in a row, a yard apart: from its end the 32 nearest are the last 32
{
    Vec4[] row;
    foreach (i; 0 .. 40)
        row ~= Vec4(i, 0, 0, 5);
    Frame frame;
    frame.camera.position = Vec3(39, 0, 0);
    frame.sky.lamps = row;
    const values = sharedOf(frame, 1);
    assert(values.lampLight.w == 32 && values.lamps[0].x == 39 && values.lamps[31].x == 8);
    frame.sky.lamps = row[0 .. 3];
    assert(sharedOf(frame, 1).lampLight.w == 3);
    // Seen from 20 yards before the row, whoever stands at 5 keeps the lamps from 0 to 31, and fog from 44 to 90 begins behind them at 69
    frame.sky.lamps = row;
    frame.camera.position = Vec3(-20, 0, 0);
    frame.follows = 25;
    frame.sky.fogStart = 44;
    frame.sky.fogEnd = 90;
    const far = sharedOf(frame, 1);
    foreach (lamp; far.lamps)
        assert(lamp.x < 32);
    assert(far.fog.x == 69 && far.fog.y == 115);
}

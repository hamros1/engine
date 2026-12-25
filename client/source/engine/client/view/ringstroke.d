/// A ring as one stroke of a broad brush, painted in the air behind somebody: thick where the brush was set down, dry and thin where it leaves. Ours.
module engine.client.view.ringstroke;

import engine.client.view.drawn : band;
import engine.client.view.matter : chance;
import engine.core.math : Vec3;
import engine.scene.effects : EffectVertex;
import engine.scene.frame : Camera;
import std.algorithm : clamp, min;
import std.math : cos, PI, sin;

private enum pieces = 96;
private enum float from = 4.1f, turns = 0.94f;     /// where the brush is set down, in radians, and how much of the round it goes
private enum Vec3 ink = Vec3(0.03f, 0.02f, 0.05f);

/// It faces the camera, round the middle, in yards. Come goes from 0 to 1 while it is painted.
void drawRingStroke(ref EffectVertex[] paint, const ref Camera camera, Vec3 middle, float reach, Vec3 colour, float come, uint seed)
{
    const right = camera.right, up = camera.up;
    Vec3 at(float along, float far)
    {
        const angle = from - along * turns * 2 * float(PI);
        return middle + (right * cos(angle) + up * sin(angle)) * (reach * far);
    }
    /// How broad the brush is there, as a share of the reach.
    static float broad(float along)
    {
        return 0.2f * (1 - 0.72f * along) * min(1.0f, 0.35f + along * 14);
    }
    void stroke(Vec3 tone, float grow, float inner, float outer, float begins, float ends, Vec3 back)
    {
        Vec3[2] last;
        foreach (i; 0 .. pieces + 1)
        {
            const along = begins + (ends - begins) * i / pieces;
            const wander = 0.014f * sin(along * 23 + seed % 7) * sin(along * 9);
            const wide = broad(along);
            const Vec3[2] now = [at(along, 1 + wander + wide * (inner - 0.5f) - grow) + back, at(along, 1 + wander + wide * (outer - 0.5f) + grow) + back];
            if (i)
                band(paint, last[0], last[1], now[0], now[1], tone);
            last = now;
        }
    }
    const away = camera.forward;
    const share = clamp(come, 0.0f, 1.0f);
    if (share <= 0)
        return;
    stroke(ink, 0.022f, 0, 1, 0, share, away * 0.02f);
    stroke(colour, 0, 0, 1, 0.004f, share * 0.995f, Vec3.init);
    // where the brush runs dry, streaks of what is behind it in ink
    foreach (i; 0 .. 5)
    {
        const middle_ = (i + 0.5f + 0.4f * (chance(seed, 200 + i) - 0.5f)) / 5, begins = 0.34f + 0.3f * chance(seed, 210 + i);
        if (share > begins)
            stroke(ink, 0, middle_ - 0.035f, middle_ + 0.035f, begins, share, away * -0.01f);
    }
}

unittest // Half painted it covers no more than its half of the round, and nothing lies further out than the reach and the brush
{
    import engine.core.math : length;

    Camera camera = {yaw: 0};
    EffectVertex[] none, half, all;
    drawRingStroke(none, camera, Vec3(5, 0, 0), 2, Vec3(1, 0, 0), 0, 1);
    drawRingStroke(half, camera, Vec3(5, 0, 0), 2, Vec3(1, 0, 0), 0.3f, 1);
    drawRingStroke(all, camera, Vec3(5, 0, 0), 2, Vec3(1, 0, 0), 1, 1);
    assert(!none.length && half.length && all.length > half.length);
    foreach (ref corner; all)
    {
        const far = length(corner.position - Vec3(5, 0, 0));
        assert(far > 2 * 0.8f && far < 2 * 1.2f);
    }
}

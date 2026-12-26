/// What is drawn between two steps. As in WoW the body goes on by the time of each picture (Movement.cpp:5266): it is shown on its way through the step
/// that has begun, with the keys as they are now, and nothing waits for the end of it. The steps themselves stay what the server counts.
module engine.client.predict.gliding;

import engine.core.math : length, Vec3;
import engine.game.unit : Body, Medium;
import std.algorithm : max;
import std.math : pow;

/// Up a rim one is drawn as WoW's client walks up it: by the way walked over the radius of the body and no faster, so 3 yards up for each yard along
/// (Movement.cpp, TraceSurface 3830). There the unit itself is on its way up so long; ours is up after one step, and only the picture follows.
struct Climbing
{
    float below = 0;                    /// yards that the unit is drawn lower than it stands

    /// Gives how far the picture goes in this step. The way walked counts as that of a run, also for whoever stands still, so that nobody stays drawn in a rim.
    Vec3 step(const ref Body from, const ref Body to, float stride, float radius) pure nothrow @nogc @safe
    {
        const way = to.position - from.position, before = below;
        const rise = from.medium == Medium.ground && to.medium == Medium.ground ? max(0, way.z) : 0;
        below = max(0, below + rise - max(stride, length(Vec3(way.x, way.y, 0))) / radius);
        return way + Vec3(0, 0, before - below);
    }
}

struct Gliding
{
    enum float fading = 0.85f;          /// of what is shown wrong, what is left of it after a whole step
    float stride = 0;                   /// yards of one step at a run. So much stays while the unit stands, so that nobody slides back on letting go
    private Vec3 way;                   /// of the step that has begun
    private float part = 0;             /// of that step, already shown
    private Vec3 lead;                  /// from where the unit would be drawn to where it was drawn, when its keys changed during a step

pure nothrow @nogc @safe:

    /// The step leads there now. What was drawn already stays where it was, and only the rest of the way changes.
    void aim(Vec3 way)
    {
        lead += (this.way - way) * part;
        this.way = way;
    }

    /// So much of the step is shown now. Gives what is left of anything that fades.
    float to(float part)
    {
        const left = pow(fading, part - this.part);
        fade(left);
        this.part = part;
        return left;
    }

    /// The step is over, and it was the one aimed at.
    float over()
    {
        const left = pow(fading, 1 - part);
        fade(left);
        part = 0;
        way = Vec3.init;
        return left;
    }

    Vec3 ahead() const
    {
        return lead + way * part;
    }

    private void fade(float left)
    {
        const flat = Vec3(lead.x, lead.y, 0);
        const stands = way.x == 0 && way.y == 0 && length(flat) <= stride * 1.001f;     // the rounding
        lead = Vec3(stands ? lead.x : lead.x * left, stands ? lead.y : lead.y * left, lead.z * left);
    }
}

version (unittest) private float[] climbed(float rise, float stride, float along)
{
    Climbing one;
    Body from, to;
    from.medium = to.medium = Medium.ground;
    to.position = Vec3(along, 0, rise);
    float[] heights = [one.step(from, to, stride, 1 / 3f).z];
    while (one.below > 0)
        heights ~= heights[$ - 1] + one.step(to, to, stride, 1 / 3f).z;
    return heights;
}

unittest // 8.5 yards a second are 0.14167 a step, and 0.425 up. A rim of 0.7 takes two steps, at half the pace four, and a slope of 45 degrees is drawn as it is
{
    import std.algorithm : equal;
    import std.math : abs;

    alias same = (a, b) => abs(a - b) < 1e-5;
    assert(climbed(0.7f, 8.5f / 60, 0.1f).equal!same([0.425f, 0.7f]));
    assert(climbed(0.7f, 4.25f / 60, 0.07f).equal!same([0.2125f, 0.425f, 0.6375f, 0.7f]));
    assert(climbed(0.1f, 8.5f / 60, 0.1f).equal!same([0.1f]));
    assert(climbed(0.05f, 0.85f / 60, 0.05f).equal!same([0.05f]));      // pushed along faster than one's own pace: the way itself counts
}

version (unittest) private bool near(Vec3 a, float x) => length(a - Vec3(x, 0, 0)) < 1e-5;

unittest // Six yards a second are 0.1 yards a step, a third of it in each picture. A key that goes down or up during the step moves nobody back or by a leap.
{
    auto one = Gliding(0.1f);
    one.aim(Vec3(0.1f, 0, 0));
    one.to(1 / 3.0f);
    assert(near(one.ahead, 0.1f / 3));
    one.to(2 / 3.0f);
    assert(near(one.ahead, 0.2f / 3));
    one.aim(Vec3.init);                                 // the key goes up: it stands where it is drawn, and stays there
    assert(near(one.ahead, 0.2f / 3));
    foreach (_; 0 .. 60)
        one.over();
    assert(near(one.ahead, 0.2f / 3));
    one.to(0.5f);
    one.aim(Vec3(0.1f, 0, 0));                          // down again in the middle of a step: from there on
    assert(near(one.ahead, 0.2f / 3));
    one.over();
    foreach (_; 0 .. 60)
    {
        one.aim(Vec3(0.1f, 0, 0));
        one.over();
    }
    assert(near(one.ahead, 0));                         // and on the move what was wrong has faded
}

unittest // Two thirds of a step and the last third fade as much as a whole one. What is too high or low fades even while it stands.
{
    Gliding one;
    one.to(0.5f);
    one.aim(Vec3(0, 0, -0.2f));
    one.aim(Vec3.init);
    one.aim(Vec3(0, 0, 0.2f));
    one.aim(Vec3.init);
    one.lead.z = 1;
    const a = one.to(2 / 3.0f), b = one.over();
    assert(one.lead.z > 0.85f && one.lead.z < 0.94f && a * b > 0.85f);
    one.lead.z = 1;
    one.over();
    assert(one.lead.z == 0.85f);
}

/// A camera offset never changes the controls or the simulation.
module engine.client.view.impact;

import engine.core.math : lerp, Vec3;
import engine.client.view.moves : Moves;
import engine.game.unit : UnitId;
import engine.scene.frame : Camera;
import std.algorithm : max, min;
import std.math : exp2, PI, sin;

struct Shake
{
    private float age = 0, duration = 0, yards = 0, hz = 0;

    void start(uint ms, float distance, float frequency)
    {
        if (age < duration && distance < yards * (1 - age / duration))
            return;
        age = 0;
        duration = ms;
        yards = distance;
        hz = frequency;
    }

    void advance(float seconds) { age += seconds * 1000; }

    void apply(ref Camera camera, float scale) const
    {
        if (age < duration && scale > 0)
        {
            const wave = sin(2 * float(PI) * hz * age / 1000);
            camera.position += camera.up * (wave * yards * scale * (1 - age / duration));
        }
    }
}

/// What a great blow does to the picture of the two who are in it. Scale is the player's setting for shaking, and 0 turns all of it off.
struct Drama
{
    /// Flashes tire the eyes and can hurt people. Ours.
    enum float blackEveryMs = 3000;

    float wanted = 0;           /// percent nearer, set anew in every frame
    UnitId[2] fighters;
    uint drawing;               /// of the speed lines, twelve new ones a second as anime is drawn
    private float nearer = 0, degrees = 0, age = 0, length = 0, sinceDrawing = 0;
    private float blackFor = 0, sinceBlack = blackEveryMs;

    void widen(float by, uint ms)
    {
        if (!ms || age < length && by < degrees * (1 - age / length))
            return;
        degrees = by;
        length = ms;
        age = 0;
    }

    void blacken(uint ms, UnitId a, UnitId b)
    {
        if (!ms || sinceBlack < blackEveryMs)
            return;
        blackFor = ms;
        sinceBlack = 0;
        fighters = [a, b];
    }

    bool black(float scale) const { return scale > 0 && sinceBlack < blackFor; }

    /// Speed lines, full at 14 degrees wider or 28 percent nearer. Ours.
    float lines(float scale) const
    {
        const wide = age < length ? degrees * (1 - age / length) : 0;
        return min(1, max(wide, nearer / 2) / 14) * scale;
    }

    void arrange(const Moves moves)
    {
        foreach (ref one; fighters)
            one = moves.now(one);
    }

    void advance(float seconds)
    {
        nearer += (wanted - nearer) * (1 - exp2(-15 * seconds));        // ours: half the way in 67 ms
        wanted = 0;
        age += seconds * 1000;
        sinceBlack += seconds * 1000;
        for (sinceDrawing += seconds; sinceDrawing >= 1 / 12f; sinceDrawing -= 1 / 12f)
            drawing++;
    }

    void apply(ref Camera camera, Vec3 eyes, float scale) const
    {
        camera.position = lerp(camera.position, eyes, nearer / 100 * scale);
        if (age < length)
            camera.fieldOfView += degrees * (1 - age / length) * scale * float(PI) / 180;
    }
}

unittest // Half the way in 67 ms, six degrees down to three in half the time, and one black moment in three seconds.
{
    import std.math : abs;
    Drama drama;
    Camera camera;
    camera.position = Vec3(-10, 0, 0);
    drama.wanted = 20;
    drama.widen(6, 200);
    drama.blacken(100, UnitId(1), UnitId(2));
    assert(drama.black(1) && !drama.black(0));
    drama.advance(1 / 15f);
    assert(drama.black(1));
    auto still = camera;
    drama.apply(still, Vec3.init, 0);
    assert(still == camera);
    drama.apply(camera, Vec3.init, 1);
    assert(abs(camera.position.x + 9) < 1e-4);
    assert(abs((camera.fieldOfView - still.fieldOfView) * 180 / PI - 4) < 1e-3);      // 67 of 200 ms are over
    assert(abs(drama.lines(1) - 5 / 14f) < 1e-4 && drama.lines(0) == 0);               // half of 10 percent nearer is more than 4 degrees
    drama.advance(0.05);
    assert(!drama.black(1));
    drama.blacken(100, UnitId(1), UnitId(2));
    assert(!drama.black(1));
    drama.advance(3);
    drama.blacken(100, UnitId(1), UnitId(2));
    assert(drama.black(1));
}

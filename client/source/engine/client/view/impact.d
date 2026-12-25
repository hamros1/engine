/// A camera offset never changes the controls or the simulation.
module engine.client.view.impact;

import engine.core.math : lengthSquared, lerp, normalized, Vec3;
import engine.scene.frame : ArtStyle, Camera, Cut, Frame;
import std.algorithm : clamp, max, min;
import std.math : cos, exp2, PI, sin;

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

    // All ours. The lean is from upright, and to the other side each time
    enum float cutYards = 1.2f, cutHeight = 1.1f, cutLean = 0.75f, cutOpenMs = 60, cutShutMs = 100;
    uint cutStyle;              /// of what is behind the cut
    private Cut cut_;
    private float cutFor = 0;
    private bool leansLeft;

    float wanted = 0;           /// percent nearer, set anew in every frame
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

    /// Did it begin?
    bool blacken(uint ms)
    {
        if (!ms || sinceBlack < blackEveryMs)
            return false;
        blackFor = ms;
        sinceBlack = 0;
        cutFor = 0;
        return true;
    }

    /// All of it, for this picture. Behind is what one sees through the cut.
    void show(ref Frame frame, float scale, const ArtStyle behind) const
    {
        frame.black = black(scale);
        frame.lines = lines(scale);
        frame.linesNumber = scale > 0 ? drawing : 0;       // at 0 nothing is torn anew
        frame.cut = cut(scale);
        frame.cut.behind = behind;
    }

    /// When the black frame is over the world is cut in two, from here towards there.
    void split(Vec3 from, Vec3 to, uint ms, uint style)
    {
        const way = Vec3(to.x - from.x, to.y - from.y, 0);
        if (!ms || lengthSquared(way) < 0.01f)
            return;
        const ahead = normalized(way), right = Vec3(ahead.y, -ahead.x, 0);
        leansLeft = !leansLeft;
        cut_.from = from + Vec3(0, 0, cutHeight);
        cut_.along = ahead;
        cut_.across = right * cos(cutLean) + Vec3(0, 0, leansLeft ? sin(cutLean) : -sin(cutLean));
        cutFor = ms;
        cutStyle = style;
    }

    /// It springs open, creeps on, and snaps shut.
    Cut cut(float scale) const
    {
        const age = sinceBlack - blackFor;
        if (scale <= 0 || age < 0 || age >= cutFor)
            return Cut.init;
        Cut result = cut_;
        const shut = min(1, (cutFor - age) / cutShutMs);
        result.open = cutYards * min(1, age / cutOpenMs) * (1 + 0.25f * age / cutFor) * shut * shut;
        return result;
    }

    bool black(float scale) const { return scale > 0 && sinceBlack < blackFor; }

    /// Speed lines, full at 14 degrees wider or 28 percent nearer. Only a great blow has them: one that widens by 8 or comes nearer by more than 8. Ours.
    float lines(float scale) const
    {
        const wide = age < length && degrees >= 8 ? degrees * (1 - age / length) : 0;
        const near = nearer / 2 * clamp((nearer - 8) / 2, 0, 1);
        return min(1, max(wide, near) / 14) * scale;
    }

    /// For a new match. The time since the last flash goes on.
    Drama renewed() const
    {
        Drama result = {sinceBlack: sinceBlack};
        return result;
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
    drama.blacken(100);
    assert(drama.black(1) && !drama.black(0));
    drama.advance(1 / 15f);
    assert(drama.black(1));
    auto still = camera;
    drama.apply(still, Vec3.init, 0);
    assert(still == camera);
    drama.apply(camera, Vec3.init, 1);
    assert(abs(camera.position.x + 9) < 1e-4);
    assert(abs((camera.fieldOfView - still.fieldOfView) * 180 / PI - 4) < 1e-3);      // 67 of 200 ms are over
    assert(abs(drama.lines(1) - 5 / 14f) < 1e-4 && drama.lines(0) == 0);               // from 10 percent nearer. The six degrees give none
    drama.advance(0.05);
    assert(!drama.black(1));
    drama = drama.renewed;
    drama.blacken(100);
    assert(!drama.black(1) && drama.lines(1) == 0);
    drama.advance(3);
    drama.blacken(100);
    assert(drama.black(1));
}

unittest // It waits for the black frame, is open after 60 ms, a quarter as wide with half of the last 100 ms left, and gone after 520.
{
    import std.math : abs;
    Drama drama;
    assert(drama.blacken(120) && !drama.blacken(120));
    drama.split(Vec3(1, 2, 0), Vec3(1, 7, 3), 520, 1);
    drama.advance(0.1);
    assert(drama.cut(1).open == 0);
    drama.advance(0.08);
    const cut = drama.cut(1);
    assert(abs(cut.open - 1.2346) < 1e-3 && drama.cut(0).open == 0);        // 1.2 yards and 0.25 * 60 / 520 more
    assert(cut.from == Vec3(1, 2, 1.1f) && cut.along == Vec3(0, 1, 0) && cut.across.y == 0 && abs(lengthSquared(cut.across) - 1) < 1e-5);
    drama.advance(0.41);
    assert(abs(drama.cut(1).open - 0.3678) < 1e-3);                         // 1.2 * 1.22596 * 0.25
    drama.advance(0.06);
    assert(drama.cut(1).open == 0);
}

/// The camera behind the player, with WoW 3.3.5a's numbers and habits (audit 6, section 15).
module engine.client.camera;

import engine.core.math : Vec3;
import engine.game.collision : CollisionMap;
import engine.scene.frame : Camera;
import std.algorithm : clamp, max, min;
import std.math : abs, cos, floor, PI;

private enum float degree = PI / 180;

/// The same angle, between half a turn back and half a turn on.
float shortWay(float angle) pure nothrow @nogc @safe
{
    return cast(float)(angle - 2 * PI * floor(angle / (2 * PI) + 0.5));
}

/// A value on its way to another: slow at both ends.
private struct Glide
{
    float from = 0, to = 0, length = 0, time = 0;

pure nothrow @nogc @safe:

    bool runs() const
    {
        return time < length;
    }

    float pass(float seconds)
    {
        time = min(time + seconds, length);
        return from + (to - from) * (1 - cos(cast(float) PI * time / length)) / 2;
    }
}

struct FollowCamera
{
    enum float farthest = 15;
    private enum float nearAtFirst = 9;             /// ours, WoW starts at 5.55: a body that close hides the opponent
    private enum float zoomSpeed = 8.33f;           /// yards a second
    private enum float steepest = 89 * degree;
    private enum float lowest = 30 * degree;        /// moving brings the camera back between this far down and level
    private enum float yawBack = 180 * degree, pitchBack = 45 * degree;     /// a second
    private enum float gap = 1 / 9.0f;              /// kept to whatever is in the way
    private enum float afterWall = 2;               /// seconds to go back to where it was

    private float yaw_ = 0;             /// from the facing of the unit, or on its own while the player looks around
    private float pitch_ = -10 * degree;
    private float distance = nearAtFirst, wanted = nearAtFirst;
    private float toZoom = 0;           /// yards still to go outwards, or inwards when negative
    private float eyes, height;         /// above the feet: where it looks from, and where a ceiling lets it
    private float bodyHeight;
    private bool looking_;
    private Glide yawGlide, pitchGlide, distanceGlide, heightGlide;

pure nothrow @nogc @safe:

    this(float eyes, float bodyHeight)
    {
        this.eyes = height = eyes;
        this.bodyHeight = bodyHeight;
    }

    float yaw(float facing) const
    {
        return looking_ ? yaw_ : shortWay(facing + yaw_);
    }

    float pitch() const
    {
        return pitch_;
    }

    /// While the player looks around, the camera does not turn with the unit.
    void look(bool on, float facing)
    {
        if (on == looking_)
            return;
        yaw_ = shortWay(on ? yaw_ + facing : yaw_ - facing);
        looking_ = on;
        yawGlide = pitchGlide = Glide.init;
    }

    /// Behind the unit again, however it was turned. How far away and how steep stays.
    void behind(float facing)
    {
        yaw_ = looking_ ? facing : 0;
        yawGlide = pitchGlide = Glide.init;
    }

    void turn(float left, float up)
    {
        yaw_ = shortWay(yaw_ + left);
        pitch_ = clamp(pitch_ + up, -steepest, steepest);
    }

    /// Yards outwards. The other direction begins at once, the same one adds up.
    void zoom(float yards)
    {
        toZoom = toZoom * yards < 0 ? yards : toZoom + yards;
    }

    /// The player started or stopped something. Going or turning brings the camera behind the unit; standing still leaves it.
    void settle(bool active)
    {
        if (looking_)
            return;
        if (!active)
        {
            yawGlide = pitchGlide = Glide.init;
            return;
        }
        if (yawGlide.runs || pitchGlide.runs)
            return;
        const level = clamp(pitch_, -lowest, 0);
        const length = clamp(max(abs(yaw_) / yawBack, abs(level - pitch_) / pitchBack), 0.1f, 2);
        if (abs(yaw_) >= 0.001f)
            yawGlide = Glide(yaw_, 0, length);
        if (abs(level - pitch_) >= 0.001f)
            pitchGlide = Glide(pitch_, level, length);
    }

    void pass(float seconds)
    {
        if (yawGlide.runs)
            yaw_ = yawGlide.pass(seconds);
        if (pitchGlide.runs)
            pitch_ = pitchGlide.pass(seconds);
        const step = clamp(toZoom, -zoomSpeed * seconds, zoomSpeed * seconds);
        toZoom -= step;
        wanted = clamp(wanted + step, 0, farthest);
        distanceGlide.to = wanted;
        distance = distanceGlide.runs ? distanceGlide.pass(seconds) : wanted;
        height = heightGlide.runs ? heightGlide.pass(seconds) : eyes;
    }

    /// Where it is now. Something in between brings it closer at once, and it goes back slowly.
    Camera place(const CollisionMap map, Vec3 feet, float facing, float aspect)
    {
        Camera camera = {yaw: yaw(facing), pitch: pitch_};
        const tall = min(height, underCeiling(map, feet));
        giveWay(height, heightGlide, tall, eyes);
        const head = feet + Vec3(0, 0, tall);
        const free = min(distance, freeDistance(map, camera, head, max(distance, wanted), aspect));
        giveWay(distance, distanceGlide, free, wanted);
        camera.position = head - camera.forward * free;
        return camera;
    }

    private static void giveWay(ref float value, ref Glide glide, float now, float to)
    {
        if (value - now <= gap)
            return;
        value = now + gap;
        glide = Glide(value, to, afterWall);
    }

    private float underCeiling(const CollisionMap map, Vec3 feet) const
    {
        enum float start = 5 / 6.0f;
        const low = feet + Vec3(0, 0, start), up = Vec3(0, 0, 1);
        if (map.isClear(low, low + up * (eyes - start)))
            return eyes;
        return max(start + reach(eyes - start, (float off) => map.isClear(low, low + up * off)) - gap, bodyHeight * 0.75f);
    }

    /// The middle, and the corners of the nearest thing that the picture can show, a little widened.
    private static float freeDistance(const CollisionMap map, const Camera camera, Vec3 head, float most, float aspect)
    {
        import std.math : tan;

        const tall = Camera.near * tan(camera.height(aspect) / 2) * 1.75f;
        const up = camera.up * tall, right = camera.right * (tall * aspect), back = camera.forward * -1;
        bool clear(float off)
        {
            if (!map.isClear(head, head + back * off, true))
                return false;
            const there = back * max(off - Camera.near, 0);
            foreach (corner; [up + right, up - right, right - up, up * -1 - right].staticArray)
                if (!map.isClear(head + corner, head + corner + there, true))
                    return false;
            return true;
        }
        return clear(most) ? most : max(reach(most, &clear) - gap, 0);
    }

    /// The greatest length, within a few thousandths, that is still clear.
    private static float reach(float most, scope bool delegate(float) pure nothrow @nogc @safe clear)
    {
        float free = 0, blocked = most;
        foreach (i; 0 .. 12)
        {
            const middle = (free + blocked) / 2;
            if (clear(middle))
                free = middle;
            else
                blocked = middle;
        }
        return free;
    }
}

private import std.array : staticArray;

version (unittest)
{
    import engine.core.math : length;
    import engine.game.collision : Triangle;

    private enum float wide = 16 / 9.0f;

    private CollisionMap empty()
    {
        return new CollisionMap([], []);
    }

    private void passes(ref FollowCamera camera, float seconds)
    {
        foreach (i; 0 .. cast(int)(seconds * 100 + 0.5f))
            camera.pass(0.01f);
    }
}

unittest // the first view: 9 yards behind the head, 10 degrees above it
{
    auto camera = FollowCamera(2, 2);
    const seen = camera.place(empty, Vec3(0, 0, 0), 0, wide);
    assert(length(seen.position - Vec3(-8.8633, 0, 3.5628)) < 1e-3);
}

unittest // a step of the wheel is a yard, at 8.33 yards a second, and 15 is the end
{
    auto camera = FollowCamera(2, 2);
    camera.zoom(1);
    passes(camera, 0.06);
    assert(abs(camera.distance - 9 - 0.4998) < 1e-3);
    camera.zoom(1);
    passes(camera, 0.2);
    assert(abs(camera.distance - 11) < 1e-3);
    camera.zoom(30);
    passes(camera, 4);
    assert(camera.distance == 15);
}

unittest // a wall three yards behind, or a fence: closer at once, and two seconds to go back
{
    static CollisionMap wall(bool blocksSight)
    {
        return new CollisionMap([Triangle(Vec3(-3, -50, -50), Vec3(-3, 50, -50), Vec3(-3, 0, 90), blocksSight)], []);
    }
    auto fenced = FollowCamera(2, 2);
    fenced.turn(0, 10 * degree);
    assert(length(fenced.place(wall(false), Vec3(0, 0, 0), 0, wide).position - Vec3(-2.889, 0, 2)) < 0.01);
    auto camera = FollowCamera(2, 2);
    camera.turn(0, 10 * degree);
    // the middle line meets it first, and a ninth of a yard is kept
    assert(length(camera.place(wall(true), Vec3(0, 0, 0), 0, wide).position - Vec3(-2.889, 0, 2)) < 0.01);
    passes(camera, 1);
    // halfway from 3 to 9
    assert(abs(-camera.place(empty, Vec3(0, 0, 0), 0, wide).position.x - 6) < 0.01);
    passes(camera, 1.1);
    assert(abs(-camera.place(empty, Vec3(0, 0, 0), 0, wide).position.x - 9) < 1e-3);
}

unittest // a ceiling at 1.8 yards lowers it, but never below three quarters of the body
{
    const feet = Vec3(0, 0, 0);
    static CollisionMap ceiling(float z)
    {
        return new CollisionMap([Triangle(Vec3(-50, -50, z), Vec3(50, -50, z), Vec3(0, 90, z))], []);
    }
    auto camera = FollowCamera(2, 2);
    camera.turn(0, 10 * degree);
    assert(abs(camera.place(ceiling(1.8), feet, 0, wide).position.z - 1.689) < 0.01);
    camera = FollowCamera(2, 2);
    camera.turn(0, 10 * degree);
    assert(abs(camera.place(ceiling(1.2), feet, 0, wide).position.z - 1.5) < 0.01);
}

unittest // moving brings it back behind the unit: 90 degrees in half a second. Stopping leaves it where it is
{
    auto camera = FollowCamera(2, 2);
    camera.turn(90 * degree, 0);
    camera.settle(true);
    passes(camera, 0.25);
    assert(abs(camera.yaw(0) - 45 * degree) < 1e-3);
    camera.settle(false);
    passes(camera, 1);
    assert(abs(camera.yaw(0) - 45 * degree) < 1e-3);
    // from 70 degrees down to 30, at 45 a second, takes longer than the turn, and both end together
    camera.turn(0, -60 * degree);
    camera.settle(true);
    passes(camera, 0.8);
    assert(camera.yaw(0) > 0.001f);
    passes(camera, 0.1);
    assert(camera.yaw(0) == 0 && abs(camera.pitch + 30 * degree) < 1e-5);
}

unittest // A new round: W runs on, a jump is forgotten, and the camera is behind the body again, also while the mouse holds it.
{
    import engine.client.input.controls : Controls, Way;
    import engine.core.flags : Flags;
    import engine.core.input : InputEvent, MouseButton;
    import engine.game.control : Button;

    foreach (looks; [false, true])
    {
        Controls controls = {camera: FollowCamera(2, 2)};
        controls.hold(Way.forward, true);
        controls.hold(Way.jump, true);
        if (looks)
        {
            InputEvent press = {kind: InputEvent.Kind.buttonDown, button: MouseButton.right}, way = {kind: InputEvent.Kind.turn, x: -300};
            controls.handle(press);
            controls.handle(way);
        }
        controls.restart(1);
        assert(controls.facing == 1 && abs(controls.camera.yaw(controls.facing) - 1) < 1e-5);
        assert(controls.take == Flags!Button(Button.forward) && controls.wantsMouse == looks);
    }
}

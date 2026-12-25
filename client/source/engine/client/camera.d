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
    enum float farthest = 50;                       /// WoW's own upper limit (Camera_CVar.cpp:355). Its option starts at 15
    private enum float atFirst = 20;                /// ours, WoW starts at 5.55
    private enum float zoomSpeed = 30;              /// yards a second. Ours, WoW's is 8.33
    private enum float steepest = 89 * degree;
    private enum float lowest = 30 * degree;        /// moving brings the camera back between this far down and level
    private enum float yawBack = 180 * degree, pitchBack = 45 * degree;     /// a second
    private enum float gap = 1 / 9.0f;              /// kept to whatever is in the way
    private enum float afterWall = 2;               /// seconds to go back to where it was
    private enum float passing = 0.6f;              /// seconds that a pillar may stand in between. Ours: 3 yards and the edges of the picture take 0.5 at a run
    private enum float beside = 45 * degree;        /// one looks past a pillar so far to both sides, so it is no wider than it is away. Ours

    private float yaw_ = 0;             /// from the facing of the unit, or on its own while the player looks around
    private float pitch_ = -10 * degree;
    private float distance = atFirst, wanted = atFirst;
    private float toZoom = 0;           /// yards still to go outwards, or inwards when negative
    private float eyes, height;         /// above the feet: where it looks from, and where a ceiling lets it
    private float bodyHeight;
    private float hidden = 0;           /// seconds since nothing stood in between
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
        hidden += seconds;
    }

    /// Where it is now. Something in between brings it closer at once, and it goes back slowly. It waits for a pillar that one only runs past.
    Camera place(const CollisionMap map, Vec3 feet, float facing, float aspect)
    {
        Camera camera = {yaw: yaw(facing), pitch: pitch_};
        const tall = min(height, underCeiling(map, feet));
        giveWay(height, heightGlide, tall, eyes);
        const head = feet + Vec3(0, 0, tall);
        auto free = min(distance, freeDistance(map, camera, head, max(distance, wanted), aspect));
        if (distance - free <= gap)
            hidden = 0;
        else if (hidden < passing && isPillar(map, camera, head, free))
            free = distance;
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
        return max(start + (eyes - start) * map.freeShare(low, low + up * (eyes - start)) - gap, bodyHeight * 0.75f);
    }

    /// The middle, and the corners of the nearest thing that the picture can show, a little widened.
    private static float freeDistance(const CollisionMap map, const Camera camera, Vec3 head, float most, float aspect)
    {
        import std.math : tan;

        const tall = Camera.near * tan(camera.height(aspect) / 2) * 1.75f;
        const up = camera.up * tall, right = camera.right * (tall * aspect), back = camera.forward * -1;
        float free = most * map.freeShare(head, head + back * most);
        const further = max(most - Camera.near, 0);
        foreach (corner; [up + right, up - right, right - up, up * -1 - right].staticArray)
        {
            const share = map.freeShare(head + corner, head + corner + back * further);
            if (share < 1)
                free = min(free, Camera.near + further * share);
        }
        return free < most ? max(free - gap, 0) : most;
    }

    /// Does what stands in between lie in the nearer half of the way, with nothing in the other half, and does one look past it on both sides?
    private bool isPillar(const CollisionMap map, const Camera camera, Vec3 head, float free) const
    {
        const half = distance / 2, middle = head - camera.forward * half;
        if (free >= half || map.freeShare(middle, middle - camera.forward * half) < 1)
            return false;
        foreach (side; [-beside, beside].staticArray)
            if (map.freeShare(head, head - Camera(yaw: camera.yaw + side, pitch: camera.pitch).forward * min(half, free * 2)) < 1)
                return false;
        return true;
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

unittest // the first view: 20 yards behind the head, 10 degrees above it: 20 * 0.98481 back and 2 + 20 * 0.17365 up
{
    auto camera = FollowCamera(2, 2);
    const seen = camera.place(empty, Vec3(0, 0, 0), 0, wide);
    assert(length(seen.position - Vec3(-19.6962, 0, 5.4730)) < 1e-3);
}

unittest // from 20 to 50 in one second at 30 yards a second, and that is the end
{
    auto camera = FollowCamera(2, 2);
    camera.zoom(40);
    passes(camera, 0.5);
    assert(abs(camera.distance - 35) < 1e-3);
    passes(camera, 0.5);
    assert(abs(camera.distance - 50) < 1e-3);
    passes(camera, 1);
    assert(camera.distance == 50);
    assert(abs(length(camera.place(empty, Vec3(0, 0, 0), 0, wide).position - Vec3(0, 0, 2)) - 50) < 1e-3);
}

unittest // a step of the wheel is 3 yards: 0.6 after 0.02 s, all after 0.1 s. Three steps the other way give 14
{
    import engine.client.input.controls : Controls;
    import engine.core.input : InputEvent;

    Controls controls = {camera: FollowCamera(2, 2)};
    InputEvent away = {kind: InputEvent.Kind.wheel, y: -1}, nearer = {kind: InputEvent.Kind.wheel, y: 1};
    controls.handle(away);
    passes(controls.camera, 0.02);
    assert(abs(controls.camera.distance - 20.6f) < 1e-3);
    passes(controls.camera, 0.08);
    assert(abs(controls.camera.distance - 23) < 1e-3);
    foreach (i; 0 .. 3)
        controls.handle(nearer);
    passes(controls.camera, 0.3);
    assert(abs(controls.camera.distance - 14) < 1e-3);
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
    // halfway from 3 to 20
    assert(abs(-camera.place(empty, Vec3(0, 0, 0), 0, wide).position.x - 11.5f) < 0.01);
    passes(camera, 1.1);
    assert(abs(-camera.place(empty, Vec3(0, 0, 0), 0, wide).position.x - 20) < 1e-3);
    // the same from 50: still at once, halfway 26.5
    camera.zoom(30);
    passes(camera, 1.1);
    assert(abs(-camera.place(empty, Vec3(0, 0, 0), 0, wide).position.x - 50) < 1e-3);
    assert(length(camera.place(wall(true), Vec3(0, 0, 0), 0, wide).position - Vec3(-2.889, 0, 2)) < 0.01);
    passes(camera, 1);
    assert(abs(-camera.place(empty, Vec3(0, 0, 0), 0, wide).position.x - 26.5f) < 0.01);
    passes(camera, 1.1);
    assert(abs(-camera.place(empty, Vec3(0, 0, 0), 0, wide).position.x - 50) < 1e-3);
}

unittest // Running past a pillar 3 yards wide and 5 behind, it stays at 20. Whoever stops behind it has it closer after 0.6 s, at 4.889.
{
    static CollisionMap pillar(float wide_, float x = -5)
    {
        const a = Vec3(x, -wide_ / 2, -50), b = Vec3(x, wide_ / 2, -50), up = Vec3(0, 0, 100);
        return new CollisionMap([Triangle(a, b, a + up), Triangle(b, b + up, a + up)], []);
    }
    float far(ref FollowCamera camera, const CollisionMap map, float y) =>
        -camera.place(map, Vec3(0, y, 0), 0, wide).position.x;
    FollowCamera fresh()
    {
        auto camera = FollowCamera(2, 2);
        camera.turn(0, 10 * degree);
        return camera;
    }
    auto runs = fresh, stops = fresh, atWall = fresh, late = fresh;
    const one = pillar(3);
    foreach (i; 0 .. 60)
    {
        passes(runs, 0.02);
        assert(abs(far(runs, one, i * 0.14f - 4) - 20) < 1e-3);          // 7 yards a second
    }
    far(stops, one, 9);
    passes(stops, 0.4);
    assert(abs(far(stops, one, 0) - 20) < 1e-3);
    passes(stops, 0.3);
    assert(abs(far(stops, one, 0) - 4.889f) < 0.01);
    foreach (i; 0 .. 150)                                                // and it stays there
    {
        passes(stops, 0.02);
        assert(abs(far(stops, one, 0) - 4.889f) < 0.01);
    }
    // 5 yards behind, 45 degrees to the side are 5: what is 12 wide is a wall. So is what stands nearer to the camera than to the body
    assert(abs(far(atWall, pillar(12), 0) - 4.889f) < 0.01);
    assert(abs(far(late, pillar(3, -15), 0) - 14.889f) < 0.01);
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

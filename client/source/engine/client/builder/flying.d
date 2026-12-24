/// The view of whoever builds: it flies, while the body stays where it is.
module engine.client.builder.flying;

import engine.client.builder.rows : Act;
import engine.core.math : dot, length, normalized, Vec3;
import engine.scene.frame : Camera;
import std.algorithm : clamp;
import std.math : asin, atan2, exp;

struct Flying
{
    Camera camera;
    bool looks;                             /// the mouse turns it
    private bool[Act.fast + 1] held;
    private Vec3 speed = Vec3(0, 0, 0);

    // All ours: yards a second, seconds, and radians for a pixel
    private enum float slow = 9, fast = 28, smooth = 0.09f, perPixel = 0.0025f, steepest = 1.5f;

    void hold(Act act, bool down)
    {
        held[act] = down;
    }

    void letGo()
    {
        held[] = false;
        looks = false;
    }

    void turn(float x, float y)
    {
        camera.yaw -= x * perPixel;
        camera.pitch = clamp(camera.pitch - y * perPixel, -steepest, steepest);
    }

    void step(float yards)
    {
        camera.position += camera.forward * yards;
    }

    void advance(float seconds, Vec3 low, Vec3 high)
    {
        float way(Act more, Act less) { return held[more] - float(held[less]); }
        const wish = camera.forward * way(Act.forward, Act.back) + camera.right * way(Act.right, Act.left) + Vec3(0, 0, way(Act.up, Act.down));
        const to = normalized(wish) * (held[Act.fast] ? fast : slow);
        speed = speed + (to - speed) * (1 - exp(-seconds / smooth));
        const at = camera.position + speed * seconds;
        camera.position = Vec3(clamp(at.x, low.x, high.x), clamp(at.y, low.y, high.y), clamp(at.z, low.z, high.z));
    }

    /// Goes to where something of that size can be seen well, looking the same way.
    void lookAt(Vec3 middle, float size)
    {
        camera.position = middle - camera.forward * clamp(size * 1.6f, 3, 60);
    }
}

unittest // After a second of W it has gone 9 yards but for what the start took: 9 * 0.09 = 0.81
{
    Flying view;
    view.hold(Act.forward, true);
    foreach (_; 0 .. 1000)
        view.advance(0.001f, Vec3(-99, -99, -99), Vec3(99, 99, 99));
    assert(view.camera.position.x > 8.1f && view.camera.position.x < 8.3f);
    view.lookAt(Vec3(50, 0, 0), 5);
    assert(length(view.camera.position - Vec3(42, 0, 0)) < 1e-4f);
}

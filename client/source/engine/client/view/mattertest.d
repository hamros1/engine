/// Checks of the pieces that matter.d draws.
module engine.client.view.mattertest;

version (unittest):
import engine.client.view.drawn : drift;
import engine.client.view.kits : Kind, KitEffectDef, Point;
import engine.client.view.matter;
import engine.core.math : Vec3;
import engine.scene.effects : EffectVertex, Triangles;
import engine.scene.frame : Camera;
import std.algorithm : max, min;

unittest // Rocks fly in an arc, come to rest on the ground, and never sink through it. The same piece is always the same.
{
    KitEffectDef row = {kind: Kind.rocks, count: 9, startSize: 0.3f, speed: 7, spread: 80, durationMs: 1000, colour: Vec3(200, 200, 200)};
    Burst b = {origin: Vec3(3, 4, 1.2f), direction: Vec3(1, 0, 0), ground: 0};
    EffectVertex[] last;
    foreach (age; [0f, 200, 400, 740, 745])
    {
        b.age = age;
        Matter one = {camera: Camera(Vec3(-10, 0, 3))}, other = one;
        one.bursting(row, b);
        other.bursting(row, b);
        assert(one.solid.length && one.solid == other.solid && !one.loose.length);
        foreach (ref v; one.solid)
            assert(v.position.z > -0.3f);       // half of the largest stone
        last = one.solid.dup;
    }
    b.age = 1000;
    Matter gone;
    gone.bursting(row, b);
    assert(!gone.solid.length);
}

unittest // The dust behind somebody keeps the places where it began.
{
    KitEffectDef row = {kind: Kind.smoke, count: 1, startSize: 0.4f, endSize: 1, durationMs: 1000};
    Burst b = {age: 500, path: [Vec3(0, 0, 0), Vec3(5, 0, 0)], births: [Vec3(0, 0, 0), Vec3(400, 0, 0)]};
    Matter dust = {camera: Camera(Vec3(2, -20, 5))};
    dust.bursting(row, b);
    float least = 100, most = -100;
    Triangles all;
    drift(all, dust.camera, dust.clouds);
    foreach (ref v; all)
    {
        least = min(least, v.position.x);
        most = max(most, v.position.x);
    }
    assert(least < 0.5f && least > -1 && most > 4.5f && most < 6);
}

unittest // What falls comes from above, lies on the ground before its place goes off, and never misses that place.
{
    KitEffectDef row = {kind: Kind.falling, count: 5, startSize: 1, length: 4, travel: 14, colour: Vec3(255, 160, 80)};
    float highest(float share)
    {
        Matter one = {camera: Camera(Vec3(-20, 0, 5))};
        one.standing(row, Vec3(0, 0, 0), Vec3(0, 0, 0), share, 1, 1, 0);
        float best = -100;
        foreach (ref v; one.solid)
            best = max(best, v.position.z);
        return best;
    }
    assert(highest(0.05f) > 12 && highest(0.5f) > 1 && highest(0.9f) < 1.4f);
}

unittest // What burns round somebody for a while is never between them and the camera. A fire on the ground burns all round its place.
{
    KitEffectDef row = {kind: Kind.flames, point: Point.feet, count: 14, clearance: 0.6f, width: 0.3f, length: 2, colour: Vec3(255, 160, 80)};
    foreach (from; [Vec3(-8, 0, 2), Vec3(-5, 0, 6), Vec3(-9, 0, 0)])
    {
        float nearest(bool ofBody)
        {
            Matter one = {camera: Camera(from), ofBody: ofBody};
            one.standing(row, Vec3(0, 0, 0), Vec3(0, 0, 0), 1, 1, 1, 0.4f);
            float best = -100;
            foreach (ref v; one.loose)
                best = max(best, -v.position.x);
            return best;
        }
        assert(nearest(true) < -0.3f && nearest(false) > 0.2f);
    }
}

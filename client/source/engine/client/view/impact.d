/// A camera offset never changes the controls or the simulation.
module engine.client.view.impact;

import engine.core.math : Vec3;
import engine.scene.frame : Camera;
import std.math : PI, sin;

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

/// A small picture of each thing that a world can be built of, for the window that offers them.
module engine.apps.studio.portraits;

import engine.apps.studio.moods : lineOf;
import engine.core.math : length, Mat4, Vec3;
import engine.gpu.gpu : Gpu;
import engine.render.renderer : Renderer;
import engine.scene.frame : AssetId, Camera, Frame, Instance, Sky;
import std.algorithm : clamp;
import std.math : sin;

/// The thing alone, as large as it fits, before a quiet ground. Its model and the colours of the mood must be there. Low and high are the corners of its box,
/// dye the colour of the mood that it is shown in, from 0, and side that of the picture in pixels.
ubyte[] portrait(Gpu gpu, Renderer renderer, string shape, Vec3 low, Vec3 high, uint dye, Sky light, Vec3 ground, uint side)
{
    const middle = (low + high) * 0.5f, reach = length(high - low) / 2;
    Camera camera = {yaw: 1.05f, pitch: -0.36f, fieldOfView: 0.42f};
    const away = reach * 1.03f / sin(camera.height(1) / 2);
    camera.position = middle - camera.forward * away;
    light.bands[] = ground;
    light.fogStart = away * 8;
    light.fogEnd = away * 9;
    light.night = false;
    light.lamps = null;
    enum float line = 1.25f;                                    // pixels
    light.ink = line * 2 / side * 900 / 1.1f / clamp(16 / away, 0.35f, 1.0f);       // as ink.glsl reckons
    // Looking down there is no moon and no cloud behind it, only the colour of the ground.
    const Instance[1] one = [Instance(AssetId.of("thing " ~ shape), Mat4.init, dye: lineOf(dye))];
    Frame frame = {camera: camera, sky: light, instances: one[]};
    const target = renderer.draw(frame, side, side);
    return gpu.read(target);
}

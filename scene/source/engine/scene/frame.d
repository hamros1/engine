/// Everything the renderer is told about one frame. It asks nobody for more.
module engine.scene.frame;
import engine.scene.effects : EffectVertex;

import engine.core.math : cross, dot, Mat4, normalized, Vec3, Vec4;
import std.math : cos, PI_2, sin, sqrt, tan;

/// A name for a model or texture that the renderer was given.
struct AssetId
{
    ulong value;

    static AssetId of(scope const(char)[] path) pure nothrow @nogc @safe
    {
        import engine.core.hash : stableHash;

        return AssetId(stableHash(path));
    }
}

struct Camera
{
    Vec3 position;
    float yaw = 0;              /// in radians, 0 looks towards +x, growing to the left
    float pitch = 0;            /// positive looks up
    float fieldOfView = PI_2;   /// in radians, roughly from corner to corner, as WoW measures it. See height
    enum float near = 0.2f;

pure nothrow @nogc @safe:

    Vec3 forward() const
    {
        return Vec3(cos(yaw) * cos(pitch), sin(yaw) * cos(pitch), sin(pitch));
    }

    Vec3 right() const
    {
        return Vec3(sin(yaw), -cos(yaw), 0);
    }

    Vec3 up() const
    {
        return cross(right, forward);
    }

    /// The angle from the bottom to the top of a picture with that width for each height
    float height(float aspect) const
    {
        return fieldOfView / sqrt(aspect * aspect + 1);
    }

    /// The direction to a place in the picture: x from -1 at the left to 1, y from -1 at the bottom to 1.
    Vec3 towards(float x, float y, float aspect) const
    {
        const tall = tan(height(aspect) / 2);
        return normalized(forward + right * (x * tall * aspect) + up * (y * tall));
    }

    /// From the world to the picture. Depth is 1 at the near plane and 0 infinitely far away.
    Mat4 projection(float aspect) const
    {
        const f = forward, r = right, u = up, p = position;
        const tall = 1 / tan(height(aspect) / 2), wide = tall / aspect;
        static float against(Vec3 a, Vec3 b)
        {
            return -(a.x * b.x + a.y * b.y + a.z * b.z);
        }
        Mat4 result;
        result.m = [
            r.x * wide, u.x * tall, 0, f.x,
            r.y * wide, u.y * tall, 0, f.y,
            r.z * wide, u.z * tall, 0, f.z,
            against(r, p) * wide, against(u, p) * tall, near, against(f, p),
        ];
        return result;
    }
}

struct Sky
{
    Vec3 towardsSun = Vec3(0, 0, 1);
    Vec3 sun, ambient;
    /// Colours from straight above down to the horizon. The last is also the fog's.
    Vec3[6] bands;
    float fogStart = 0, fogEnd = 1;     /// in yards
    float ink = 0;                      /// width of the outlines in pixels of a picture 900 high. Above 0 the light falls in two hard tones
    bool night;                         /// the light in the sky is a moon, and there are stars. Only drawn with ink
    float eclipse = 0;                  /// 0 to 1: how far the moon has gone dark, and the light with it
    Vec3 moonrise;                      /// the horizon away from the sun, where it is night already and a full moon has risen. Black: the same sky all around
    Vec3 lampLight;
    const(Vec4)[] lamps;                /// where each is, and how far it lights
}

/// What fills a texture that the model leaves open, such as the skin of a body.
struct Fill
{
    ubyte slot;
    AssetId texture;
}

struct Instance
{
    AssetId model;
    Mat4 place;
    const(ushort)[] shapes;     /// chosen shapes, beside 0, which always shows
    const(Fill)[] fills;
    const(Mat4)[] bones;        /// from the model at rest to how it stands; empty when it does not move
    bool white;                 /// in a black frame, inked in black and white
    bool veiled;                /// only the dots of a printed screen tone are left of it, and one sees through between them
    bool pale;                  /// drawn lighter: it does not belong to the fight
    float thin = 0;             /// so much of it is not drawn, in the dots of a printed screen tone, because it is in the way
    bool givesWay;              /// what of it is close before the camera is not drawn, as Frame.clear says
    bool cutOpen;               /// some of it is not drawn for that, so it is drawn without lines: they are the inside of a black shell
    bool onlyBehind;            /// of what is thin only that goes which lies no further than whomever the camera follows: a slope or a ledge at their back
    bool person;                /// keeps its own drawing inside a realm
    float dye = 0;              /// how much further down in its picture its colours are, 0 to 1. So things in different colours are still drawn together
    float dyedTo = float.max;   /// so high up in the world it has them. Above it is as the last line of its picture, and a bright line runs between the two
    Vec4 echo = Vec4(0, 0, 0, 0);   /// a picture that is left behind: all in this colour with a light line, and so much of its printed dots. 0 is no echo
    Vec4 shade = Vec4(0, 0, 0, 0);  /// a body of one colour that one sees through, the more the less its fourth number, from 0 to 1. Of all that lies behind each other in it only the nearest shows. 0: a body like any other
}

/// A picture laid on the ground from above, as the circle under a target. Its light is added to the ground's. The top of the picture points away from
/// the camera. It fades in the outer sixths of its height, which is as much as its width.
struct GroundMark
{
    const(Vec3)[] corners;      /// of the ground's triangles there, three each
    Vec3 centre;
    float radius = 0;
    Vec4 colour;
    AssetId picture;
}

/// Light of its own colour, for a moment. It is added to what a place has.
struct Flare
{
    Vec3 at;
    float reach = 0;            /// yards
    Vec3 colour;                /// and how strong
}

/// How a realm draws what stands in it. Colours from 0 to 1.
struct ArtStyle
{
    Vec3 ground, groundShade, line, wall, wallShade, skyLow, skyHigh, glow;
}

/// A ball in which the world is drawn in another style. Only a picture: what stands there stays as it is.
struct Realm
{
    Vec3 centre;
    float radius = 0;           /// in yards
    float age = 0;              /// in seconds
    ArtStyle style;
}

/// The world cut in two, as if it were a drawing. The halves part ahead of where the cut began, the wider the further away. Only a picture: people stay
/// where they are, and so does everything in the rules.
struct Cut
{
    Vec3 from, along, across;   /// along lies in the cut, across points out of it. Both are one long
    float open = 0;             /// yards that each half moves, 10 yards from where it began. 0: there is no cut
    ArtStyle behind;
}

struct Frame
{
    Camera camera;
    bool alone;                 /// only the instances, before the lowest colour of the sky
    float follows = 0;          /// yards ahead of the camera to whomever it follows, or 0. Fog begins behind them: who zooms out sees no less
    float clear = 0, clearAbove = 0;    /// so many yards ahead of the camera nothing is drawn of what gives way, as far as it is higher than the second
    bool black;                 /// everything is black but white instances and bright effects
    float lines = 0;            /// 0 to 1, speed lines from the edges of the picture towards its middle
    uint linesNumber;           /// a new number is a new drawing of them
    Sky sky;
    Cut cut;
    const(Realm)[] realms;      /// the renderer shows the first four
    const(Instance)[] instances;
    const(GroundMark)[] marks;
    const(EffectVertex)[] effects;
    const(Flare)[] flares;      /// the renderer shows the eight that shine most
}

unittest // a sky that says nothing about it has no night side
{
    assert(Sky.init.moonrise == Vec3(0, 0, 0));
}

unittest // the middle of the picture, its right side, its top and its depth
{
    import std.math : abs, PI_2;

    const camera = Camera(Vec3(10, 20, 30), 0, 0, PI_2 * sqrt(5f));       // at twice as wide as high, a right angle upwards
    const all = camera.projection(2);
    Vec4 seen(Vec3 p)
    {
        const v = all * Vec4(p.x, p.y, p.z, 1);
        return Vec4(v.x / v.w, v.y / v.w, v.z / v.w, v.w);
    }
    const ahead = seen(Vec3(14, 20, 30));
    assert(abs(ahead.x) < 1e-5 && abs(ahead.y) < 1e-5 && abs(ahead.z - 0.05) < 1e-5 && abs(ahead.w - 4) < 1e-5);
    assert(abs(seen(Vec3(14, 12, 30)).x - 1) < 1e-5);       // 8 yards to the right at 4 yards away, twice as wide as high
    assert(abs(seen(Vec3(14, 20, 34)).y - 1) < 1e-5);
    assert(all.at(3, 0) == 1);

    const left = Camera(Vec3.init, PI_2, 0.3f);
    assert(left.forward.y > 0.9 && left.forward.z > 0.2 && left.up.z > 0.9);
}

unittest // WoW's view: 44 degrees high on a wide screen, 54 on an old one
{
    import std.math : abs, PI;

    const camera = Camera.init;
    assert(abs(camera.height(16 / 9.0f) * 180 / PI - 44.12) < 0.01 && abs(camera.height(4 / 3.0f) * 180 / PI - 54) < 0.01);
}

/// The way ahead on level ground.
Vec3 levelOf(const Camera camera) pure nothrow @nogc @safe
{
    const ahead = camera.forward;
    return normalized(Vec3(ahead.x, ahead.y, 0));
}

/// How far along that way the front is of whomever the camera follows. Ours: 0.4 yards before the middle, and a body reaches 0.39 each way.
float frontOf(const ref Frame frame) pure nothrow @nogc @safe
{
    return dot(frame.camera.position + frame.camera.forward * frame.follows, levelOf(frame.camera)) + 0.4f;
}

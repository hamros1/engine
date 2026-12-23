/// What every picture beside the player's own body is drawn from: how far its parts are open, and the fire behind it while its bearer is awakened.
/// Drawn by code, and every shape and number is ours.
module engine.client.beside;

import engine.client.ink;
import engine.client.lettering : chance;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import std.algorithm : max, min;
import std.math : cos, PI, sin, sqrt;

/// What a drawing depends on, besides its place.
package struct Beside
{
    const(float)[] open;        /// each part, from the lowest up
    const(float)[] flash;       /// just after it has opened
    float bare = 0;             /// how far it has run wild
    float awake = 0;            /// how far it has grown and burns
    float clock = 0;
    Vec4 colour;
    float unquiet = 1;

    bool whole() const { return open[$ - 1] > 0.9f; }
    bool trembles() const { return unquiet > 0 && (whole || awake > 0.02f); }
    /// Something that hangs in the air goes up and down, each part in its own time.
    float sways(size_t part) const { return unquiet > 0 ? sin(clock * 1.7f + part * 1.9f) : 0; }
}

package Vec2 unit(Vec2 v) { return v * (1 / max(1e-3f, sqrt(v.x * v.x + v.y * v.y))); }

/// A shape without dents, some pixels larger on every side.
package void shape(ref FlatVertex[] paint, scope const Vec2[] rim, Vec4 colour, float grow = 0)
{
    Vec2 middle = Vec2(0, 0);
    foreach (corner; rim)
        middle = middle + corner * (1.0f / rim.length);
    Vec2 far(size_t i) { const corner = rim[i % rim.length]; return corner + unit(corner - middle) * grow; }
    foreach (i; 0 .. rim.length)
        triangle(paint, middle, far(i), far(i + 1), colour);
}

/// The same with a black edge and a light one inside it.
package void inked(ref FlatVertex[] paint, scope const Vec2[] rim, Vec4 colour, Vec4 light, float one)
{
    shape(paint, rim, black, 5.5f * one);
    shape(paint, rim, light, 2.2f * one);
    shape(paint, rim, colour);
}

/// A tongue of fire: a wide foot, a bend, and a point that is never in the same place.
package void tongue(ref FlatVertex[] paint, Vec2 foot, Vec2 up, float wide, uint seed, Vec4 colour)
{
    const across = Vec2(-up.y, up.x) * (wide / max(1e-3f, sqrt(up.x * up.x + up.y * up.y)));
    const bend = foot + up * 0.5f + across * (chance(seed) - 0.5f), tip = foot + up * (0.8f + 0.4f * chance(seed + 1)) + across * (1.4f * (chance(seed + 2) - 0.5f));
    triangle(paint, foot - across * 0.5f, foot + across * 0.5f, bend + across * 0.38f, colour);
    triangle(paint, foot - across * 0.5f, bend + across * 0.38f, bend - across * 0.38f, colour);
    triangle(paint, bend - across * 0.38f, bend + across * 0.38f, tip, colour);
}

/// The fire of whoever is awakened: along a bow from the hip over the shoulder, behind the picture. Black first, then its colour, then a light heart.
package void burn(ref FlatVertex[] paint, const ref Beside view, Vec4 box, float one, float side)
{
    enum tongues = 11;
    if (view.awake < 0.02f)
        return;
    const wide = box.z - box.x, high = box.w - box.y, inner = side > 0 ? box.x : box.z, moment = drawing(67, view.clock, view.unquiet > 0);
    foreach (layer; 0 .. 3)
        foreach (i; 0 .. tongues)
        {
            const t = i / float(tongues - 1), angle = (-20 + 105 * t) * PI / 180;
            const foot = Vec2(inner + side * wide * (0.04f + 0.42f * cos(angle)), box.w - high * (0.3f + 0.34f * sin(angle)));
            const lean = Vec2(side * (0.55f * cos(angle)), -1), size = high * (0.24f + 0.16f * chance(moment + i * 5)) * view.awake * (layer == 2 ? 0.55f : 1);
            const colour = layer == 0 ? black : layer == 1 ? mixed(view.colour, black, 0.12f) : mixed(view.colour, paper, 0.65f);
            tongue(paint, foot, unit(lean) * (size + (layer ? 0 : 9 * one)), high * (layer == 0 ? 0.13f : layer == 1 ? 0.10f : 0.045f), moment + i * 5, colour);
        }
}

/// Where one of several parts hangs in a bow beside the body: from below the hip outwards and up over the shoulder.
package Vec2 hung(size_t part, size_t parts, Vec4 box, float side, float sway)
{
    const angle = (-42 + 118.0f * part / (parts - 1)) * PI / 180, wide = box.z - box.x, high = box.w - box.y;
    return Vec2((side > 0 ? box.x : box.z) + side * wide * (0.12f + 0.56f * cos(angle)), box.w - high * (0.44f + 0.42f * sin(angle) + 0.014f * sway));
}

/// The handles about what is chosen: three arrows to move it, three rings to turn it, or one knob to make it larger. Always as large on the screen, however far away.
module engine.client.builder.handles;

import engine.client.builder.picking : Box, Ray;
import engine.core.math;
import engine.scene.flat : FlatVertex;
import engine.scene.frame : Camera;
import std.algorithm : max;
import std.math : abs, atan2, cos, PI, sin, sqrt;

enum Mode : ubyte { move, turn, size }

enum Grip : ubyte { none, x, y, z, size }

/// A picture of the world, and where on the window each place of it is seen.
struct View
{
    Camera camera;
    Vec2 window;                    /// in pixels
    private Mat4 projection;

    this(Camera camera, Vec2 window)
    {
        this.camera = camera;
        this.window = window;
        projection = camera.projection(window.x / window.y);
    }

    bool see(Vec3 p, out Vec2 place) const
    {
        const seen = projection * Vec4(p.x, p.y, p.z, 1);
        if (seen.w < Camera.near)
            return false;
        place = Vec2((seen.x / seen.w + 1) / 2 * window.x, (1 - seen.y / seen.w) / 2 * window.y);
        return true;
    }

    Ray through(Vec2 place) const
    {
        return Ray(camera.position, camera.towards(place.x / window.x * 2 - 1, 1 - place.y / window.y * 2, window.x / window.y));
    }
}

/// How a line lies beside a ray: so far along the line is it nearest. Not a number when they are side by side.
float along(Vec3 from, Vec3 way, const Ray ray)
{
    const apart = from - ray.from, b = dot(way, ray.way), flat = 1 - b * b;
    return flat < 1e-3f ? float.nan : (b * dot(ray.way, apart) - dot(way, apart)) / flat;
}

/// Where the ray goes through the plane there, as an angle about its axis. Not a number when it runs beside the plane.
float angleAbout(Vec3 middle, size_t axis, const Ray ray)
{
    const slope = ray.way.tupleof_(axis);
    if (abs(slope) < 0.02f)
        return float.nan;
    const far = (middle.tupleof_(axis) - ray.from.tupleof_(axis)) / slope;
    if (far < 0)
        return float.nan;
    const p = ray.at(far) - middle;
    return atan2(p.tupleof_((axis + 2) % 3), p.tupleof_((axis + 1) % 3));
}

float tupleof_(Vec3 v, size_t axis) { return axis == 0 ? v.x : axis == 1 ? v.y : v.z; }

Vec3 axisOf(size_t axis) { return Vec3(axis == 0, axis == 1, axis == 2); }

struct Handles
{
    Vec3 middle;
    Mode mode;

    private enum float share = 0.13f;       /// of the distance to whoever looks
    private enum size_t steps = 48;         /// of a ring

    float reach(const View view) const
    {
        return max(0.3f, dot(middle - view.camera.position, view.camera.forward)) * share * view.camera.fieldOfView;
    }

    /// The lines of one of them.
    private Vec2[] line(const View view, Grip grip) const
    {
        const r = reach(view);
        Vec2[] all;
        Vec2 place;
        void add(Vec3 p)
        {
            if (view.see(p, place))
                all ~= place;
        }
        const axis = grip - Grip.x;
        if (mode == Mode.turn)
            foreach (i; 0 .. steps + 1)
            {
                const a = 2 * PI * i / steps;
                add(middle + (axisOf((axis + 1) % 3) * cos(a) + axisOf((axis + 2) % 3) * sin(a)) * r);
            }
        else if (grip == Grip.size)
        {
            add(middle);
            add(middle + (view.camera.right + view.camera.up) * (r * 0.7f));
        }
        else
        {
            add(middle + axisOf(axis) * (r * 0.12f));
            add(middle + axisOf(axis) * r);
        }
        return all;
    }

    private const(Grip)[] grips() const
    {
        static immutable three = [Grip.x, Grip.y, Grip.z], one = [Grip.size];
        return mode == Mode.size ? one : three;
    }

    Grip find(const View view, Vec2 pointer) const
    {
        enum float close = 11;              // pixels
        Grip best;
        float nearest = close;
        foreach (grip; grips)
        {
            const points = line(view, grip);
            foreach (i; 1 .. points.length)
            {
                const far = beside(pointer, points[i - 1], points[i]);
                if (far < nearest)
                {
                    nearest = far;
                    best = grip;
                }
            }
        }
        return best;
    }

    /// Colours: of x, y, z and size, and of the one under the pointer or in the hand.
    void draw(ref FlatVertex[] paint, const View view, Grip over, const Vec4[5] colours, float one) const
    {
        foreach (black; [true, false])
            foreach (grip; grips)
            {
                const colour = black ? Vec4(0.03f, 0.02f, 0.05f, 0.9f) : over == grip ? colours[4] : colours[grip - Grip.x];
                const wide = (over == grip ? 5.5f : 4) * one + (black ? 4 * one : 0);
                const points = line(view, grip);
                foreach (i; 1 .. points.length)
                    stroke(paint, points[i - 1], points[i], wide, colour);
                if (points.length < 2 || mode == Mode.turn)
                    continue;
                const tip = points[$ - 1], way = unit(tip - points[$ - 2]), side = Vec2(-way.y, way.x), size = (black ? 13 : 10) * one;
                if (mode == Mode.size)
                    paint ~= [FlatVertex(tip + way * size, colour), FlatVertex(tip + side * size, colour), FlatVertex(tip - side * size, colour),
                        FlatVertex(tip - way * size, colour), FlatVertex(tip - side * size, colour), FlatVertex(tip + side * size, colour)];
                else
                    paint ~= [FlatVertex(tip + way * (2 * size), colour), FlatVertex(tip + side * size, colour), FlatVertex(tip - side * size, colour)];
            }
    }
}

/// How far a point is from a line between two others.
float beside(Vec2 p, Vec2 a, Vec2 b)
{
    const ab = b - a, ap = p - a, square = ab.x * ab.x + ab.y * ab.y;
    float t = square > 0 ? (ap.x * ab.x + ap.y * ab.y) / square : 0;
    t = t < 0 ? 0 : t > 1 ? 1 : t;
    const off = ap - ab * t;
    return sqrt(off.x * off.x + off.y * off.y);
}

private Vec2 unit(Vec2 v) { return v * (1 / max(1e-3f, sqrt(v.x * v.x + v.y * v.y))); }

void stroke(ref FlatVertex[] paint, Vec2 a, Vec2 b, float wide, Vec4 colour)
{
    const way = unit(b - a), side = Vec2(-way.y, way.x) * (wide / 2), end = way * (wide / 4);
    const p = a - end, q = b + end;
    paint ~= [FlatVertex(p + side, colour), FlatVertex(q + side, colour), FlatVertex(q - side, colour), FlatVertex(p + side, colour), FlatVertex(q - side, colour), FlatVertex(p - side, colour)];
}

/// The twelve edges of a box by its corners, floor first.
void frame(ref FlatVertex[] paint, const View view, const Vec3[8] corners, float wide, Vec4 colour)
{
    const ink = Vec4(0.03f, 0.02f, 0.05f, colour.w);        // under the line, so that it is seen before white too
    foreach (round; 0 .. 2)
        foreach (i; 0 .. 4)
            foreach (edge; [[i, (i + 1) % 4], [i + 4, (i + 1) % 4 + 4], [i, i + 4]])
            {
                Vec2 a, b;
                if (view.see(corners[edge[0]], a) && view.see(corners[edge[1]], b))
                    stroke(paint, a, b, round ? wide : wide * 2.4f, round ? colour : ink);
            }
}

unittest // Ten yards before the middle of the window, and what is seen there is there
{
    const view = View(Camera(Vec3(0, 0, 0)), Vec2(1600, 900));
    Vec2 place;
    assert(view.see(Vec3(10, 0, 0), place) && abs(place.x - 800) < 1e-2f && abs(place.y - 450) < 1e-2f && !view.see(Vec3(-1, 0, 0), place));
    view.see(Vec3(10, 2, 1), place);
    const ray = view.through(place);
    assert(length(ray.at(length(Vec3(10, 2, 1))) - Vec3(10, 2, 1)) < 1e-3f);
}

unittest // The arrow along y goes to the left, and a pointer 3 yards along it says 3
{
    const view = View(Camera(Vec3(0, 0, 0)), Vec2(1600, 900));
    const handles = Handles(Vec3(10, 0, 0));
    Vec2 place;
    view.see(Vec3(10, handles.reach(view) / 2, 0), place);
    assert(handles.find(view, place) == Grip.y && handles.find(view, Vec2(10, 10)) == Grip.none);
    assert(abs(along(Vec3(10, 0, 0), Vec3(0, 1, 0), Ray(Vec3(0, 0, 0), normalized(Vec3(10, 3, 0)))) - 3) < 1e-4f);
    // from above, a yard to the side of x is no turn about z and one along y a quarter
    assert(abs(angleAbout(Vec3(0, 0, 0), 2, Ray(Vec3(1, 0, 5), Vec3(0, 0, -1)))) < 1e-5f && abs(angleAbout(Vec3(0, 0, 0), 2, Ray(Vec3(0, 1, 5), Vec3(0, 0, -1))) - PI / 2) < 1e-5f);
}

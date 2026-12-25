/// What stands between the camera and the body it follows is drawn thin while it is in the way: a pillar, a tree, the roof of a gate. Only a picture.
module engine.client.view.thinning;

import engine.assets.model : Model;
import engine.core.math : cross, dot, length, Mat4, Vec3, Vec4;
import engine.scene.frame : AssetId, Frame, Instance;
import std.algorithm : clamp, max, min;

/// What a model fills, before it is placed.
struct Bulk
{
    const(Vec3)[] corners;      /// of its triangles, three each
    Vec3 middle;
    float radius = 0;           /// of a ball around the middle that holds it all
    float narrow = 0;           /// the shorter of its two sides along the ground
    const(Vec4)[] balls;        /// around every `together` corners, middle and radius: most of them need no closer look
}

private enum size_t together = 24;

private void boundsOf(const Vec3[] corners, out Vec3 low, out Vec3 high) pure nothrow @nogc @safe
{
    low = high = corners[0];
    foreach (at; corners)
    {
        low = Vec3(min(low.x, at.x), min(low.y, at.y), min(low.z, at.z));
        high = Vec3(max(high.x, at.x), max(high.y, at.y), max(high.z, at.z));
    }
}

Bulk bulkOf(const Model model) pure @safe
{
    Bulk bulk;
    if (!model.indices.length)
        return bulk;
    Vec3[] corners;
    corners.reserve(model.indices.length);
    foreach (index; model.indices)
        corners ~= model.vertices[index].position;
    Vec3 low, high;
    for (size_t i = 0; i < corners.length; i += together)
    {
        boundsOf(corners[i .. min(i + together, $)], low, high);
        const middle = (low + high) / 2;
        bulk.balls ~= Vec4(middle.x, middle.y, middle.z, length(high - low) / 2);
    }
    boundsOf(corners, low, high);
    bulk.corners = corners;
    bulk.middle = (low + high) / 2;
    bulk.radius = length(high - low) / 2;
    bulk.narrow = min(high.x - low.x, high.y - low.y);
    return bulk;
}

struct Thinning
{
    private enum float thinnest = 0.915f;   /// leaves dots on 15 of 100 parts of the surface. Ours
    private enum float takes = 0.2f;        /// seconds, both ways. Ours
    private enum float widest = 16;         /// yards: what is wider both ways is ground or a hill, and stays whole. Ours

    private float[] thin;                   /// of each thing that stands there
    private Instance[] drawn;               /// the same memory for each picture
    private double before = 0;

    /// The first instances of the frame are what stands in the place.
    void show(ref Frame frame, size_t standing, const Bulk[AssetId] bulks, double seconds)
    {
        const step = clamp(cast(float)(seconds - before) / takes, 0.0f, 1.0f);
        before = seconds;
        if (thin.length != standing)
        {
            thin.length = standing;
            thin[] = 0;
        }
        bool any;
        foreach (i, ref share; thin)
        {
            const bulk = frame.instances[i].model in bulks;
            const hides = bulk && frame.follows > 0 && isInWay(frame, *bulk, frame.instances[i].place);
            share = hides ? min(share + step, 1) : max(share - step, 0);
            any = any || share > 0;
        }
        if (!any)
            return;
        drawn.length = frame.instances.length;
        drawn[] = frame.instances[];
        foreach (i, share; thin)
            drawn[i].thin = share * thinnest;
        frame.instances = drawn;
    }

    /// On one of the ways from the camera to the head, to both shoulders and to the chest.
    private static bool isInWay(const ref Frame frame, const ref Bulk bulk, const Mat4 place)
    {
        const eye = frame.camera.position, head = eye + frame.camera.forward * frame.follows;
        const x = column(place, 0), y = column(place, 1), z = column(place, 2);
        const size = max(length(x), length(y), length(z));
        if (bulk.narrow * size > widest)
            return false;
        const beside = frame.camera.right * 0.4f, lower = Vec3(0, 0, -0.6f);
        if (distance(place.transformPoint(bulk.middle), eye, head) > bulk.radius * size + 0.6f)
            return false;
        // Into the measures of the model: its axes stay at right angles
        const origin = place.transformPoint(Vec3(0, 0, 0));
        Vec3 inside(Vec3 at)
        {
            const away = at - origin;
            return Vec3(dot(away, x) / dot(x, x), dot(away, y) / dot(y, y), dot(away, z) / dot(z, z));
        }
        const from = inside(eye);
        const Vec3[4] to = [inside(head), inside(head + beside), inside(head - beside), inside(head + lower)];
        const around = 0.6f / min(length(x), length(y), length(z));
        foreach (number, ball; bulk.balls)
        {
            if (distance(Vec3(ball.x, ball.y, ball.z), from, to[0]) > ball.w + around)
                continue;
            for (size_t i = number * together; i < min((number + 1) * together, bulk.corners.length); i += 3)
                foreach (ref end; to)
                    if (crosses(from, end, bulk.corners[i], bulk.corners[i + 1], bulk.corners[i + 2]))
                        return true;
        }
        return false;
    }
}

private Vec3 column(const ref Mat4 place, size_t axis) pure nothrow @nogc @safe
{
    return Vec3(place.m[axis * 4], place.m[axis * 4 + 1], place.m[axis * 4 + 2]);
}

private float distance(Vec3 point, Vec3 from, Vec3 to) pure nothrow @nogc @safe
{
    const way = to - from;
    return length(point - from - way * clamp(dot(point - from, way) / max(dot(way, way), 1e-6f), 0.0f, 1.0f));
}

/// Does the way from here to there go through the triangle, from either side?
private bool crosses(Vec3 from, Vec3 to, Vec3 a, Vec3 b, Vec3 c) pure nothrow @nogc @safe
{
    const way = to - from, first = b - a, second = c - a;
    const across = cross(way, second);
    const size = dot(first, across);
    if (size > -1e-9f && size < 1e-9f)
        return false;
    const away = from - a;
    const u = dot(away, across) / size;
    if (u < 0 || u > 1)
        return false;
    const turned = cross(away, first);
    const v = dot(way, turned) / size;
    const share = dot(second, turned) / size;
    return v >= 0 && u + v <= 1 && share >= 0 && share <= 1;
}

version (unittest)
{
    import engine.assets.model : Vertex;
    import engine.core.math : Quat;
    import engine.scene.frame : Camera;

    /// A sign across the way along x, so wide and as high, with its middle on the ground.
    private Bulk sign(float wide)
    {
        Model model;
        foreach (corner; [Vec3(0, -wide, -wide), Vec3(0, wide, -wide), Vec3(0, 0, wide)])
            model.vertices ~= Vertex(corner);
        model.indices = [0, 1, 2];
        return bulkOf(model);
    }

    private Instance at(Vec3 place, float scale = 1)
    {
        Instance one = {model: AssetId(1), place: Mat4.transform(place, Quat.around(Vec3(0, 0, 1), 0), Vec3(1, 1, 1) * scale)};
        return one;
    }
}

unittest // The camera is at 0 and the body 20 yards ahead. Of four signs of one yard only the one between them is thin: after 0.1 s by half, after 0.2 s whole
{
    const bulks = [AssetId(1): sign(1)];
    assert(bulks[AssetId(1)].radius > 1.41f && bulks[AssetId(1)].radius < 1.42f);
    const Instance[] standing = [at(Vec3(10, 0, 0)), at(Vec3(25, 0, 0)), at(Vec3(-3, 0, 0)), at(Vec3(10, 3, 0))];
    Thinning thinning;
    Frame frame = {camera: Camera(Vec3(0, 0, 0)), follows: 20};
    float[] shown(double seconds)
    {
        frame.instances = standing ~ at(Vec3(5, 0, 0));       // the last one is somebody's body
        thinning.show(frame, 4, bulks, seconds);
        float[] all;
        foreach (ref one; frame.instances)
            all ~= one.thin;
        return all;
    }
    static bool near(float a, float b) => a - b < 1e-4f && b - a < 1e-4f;
    auto now = shown(0.1);
    assert(near(now[0], 0.4575f) && now[1 .. $] == [0, 0, 0, 0]);
    assert(near(shown(0.3)[0], 0.915f) && standing[0].thin == 0);
    frame.camera.position = Vec3(0, 6, 0);
    assert(near(shown(0.4)[0], 0.4575f) && shown(0.6)[0] == 0);
}

unittest // 40 signs in a row of 3 yards in one model are 120 corners in five balls, and the way is found through the last one too
{
    Model model;
    foreach (i; 0 .. 40)
        foreach (corner; [Vec3(0, -1, -1), Vec3(0, 1, -1), Vec3(0, 0, 1)])
        {
            model.indices ~= cast(uint) model.vertices.length;
            model.vertices ~= Vertex(corner + Vec3(0, i * 3, 0));
        }
    const row = bulkOf(model);
    assert(row.corners.length == 120 && row.balls.length == 5);
    Frame frame = {camera: Camera(Vec3(0, 117, 0)), follows: 20};
    assert(Thinning.isInWay(frame, row, at(Vec3(10, 0, 0)).place));
    frame.camera.position = Vec3(0, 121, 0);
    assert(!Thinning.isInWay(frame, row, at(Vec3(10, 0, 0)).place));
}

unittest // three times as large it reaches 3 yards to the side, and nothing wider than 16 yards becomes thin
{
    Frame frame = {camera: Camera(Vec3(0, 0, 0)), follows: 20};
    const small = sign(1);
    assert(!Thinning.isInWay(frame, small, at(Vec3(10, 1.5f, 0)).place) && Thinning.isInWay(frame, small, at(Vec3(10, 1.5f, 0), 3).place));
    Bulk ground = small;
    ground.narrow = 5;
    assert(Thinning.isInWay(frame, ground, at(Vec3(10, 0, 0), 3).place) && !Thinning.isInWay(frame, ground, at(Vec3(10, 0, 0), 4).place));
}

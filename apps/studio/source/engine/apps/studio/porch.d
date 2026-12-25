/// What lies behind the entrance: the place where one logs in, seen by a camera that never quite rests, and the body of the class that is being chosen, which
/// strikes its pose before a ring of ink in its colour.
module engine.apps.studio.porch;

import engine.apps.studio.poses : between;
import engine.client.looks : ClassLookDef;
import engine.client.view.drift : drawDrift, DriftDef;
import engine.client.view.fighter : Fighter;
import engine.client.view.motions : Motion;
import engine.client.view.ringstroke : drawRingStroke;
import engine.core.math : Vec3, Vec4;
import engine.core.table : Key, Numbered, Table;
import engine.game.defs : ClassId;
import engine.scene.effects : Triangles;
import engine.scene.frame : Camera, Frame, Instance;
import std.algorithm : clamp, min;
import std.math : floor, fmod, sin;

/// One view of a place. Ours.
@Table("entrance_views") struct EntranceViewDef
{
    @Key @Numbered uint id;
    Vec3 position;                  /// of the camera
    float yaw = 0, pitch = 0, fieldOfView = 1;
    float sway = 0;                 /// yards to each side
    bool stands;                    /// the body of the chosen class is there
    Vec3 feet;
    float facing = 0;
}

struct EntranceViews
{
    EntranceViewDef[] entranceViews;
}

struct Porch
{
    private const(EntranceViewDef)[] views;
    private const(DriftDef)[] drift;
    private const(ClassLookDef)[] looks;
    private enum float beside = 1.6f, above = 1.4f, reach = 9;      /// the lamp by the camera that lights the body: from it, in yards
    private Triangles drifting;
    private ClassId shown;
    private double clock = 0, since = 0;

    this(const EntranceViewDef[] views, const DriftDef[] drift, const ClassLookDef[] looks)
    in (views.length)
    {
        this.views = views;
        this.drift = drift;
        this.looks = looks;
    }

    /// The camera, the body if a class is being chosen, and what flies about. Colour is that of the class.
    void show(ref Frame frame, const(Instance)[] place, const(Vec4)[] lamps, ClassId class_, const(Fighter)* body_, Vec3 colour, double seconds)
    {
        clock += seconds;
        since = class_ == shown ? since + seconds : 0;
        shown = class_;
        const view = viewOf(class_ != ClassId.init);
        frame.camera = cameraOf(view, clock);
        frame.instances = place.dup;
        frame.sky.lamps = body_ ? Vec4(frame.camera.position.x, frame.camera.position.y + beside, frame.camera.position.z + above, reach) ~ lamps : lamps;
        drifting.clear();
        drawDrift(drifting, drift, frame.camera, 12, clock);
        scope (exit)
            frame.effects = drifting.all;
        if (!body_)
            return;
        foreach (ref row; looks)
            if (row.class_ == class_)
            {
                const pose = &body_.motions.entries[row.pose].variations[0], stance = &body_.motions.entries[row.stance].variations[0];
                const now = figureAt(since, pose.length / 1000.0f, row.poseAt);
                const round = stance.length ? fmod(clock * 1000, double(stance.length)) / stance.length : 0;
                frame.instances ~= between(*body_, row.stance, round, row.pose, now.share, now.weight, view.feet, view.facing);
            }
        drawRingStroke(drifting, frame.camera, view.feet + Vec3(0, 0, 1.1f) + frame.camera.forward * 1.2f, 1.12f, colour, cast(float)(1 - (1 - min(1, since / 0.55)) ^^ 2), class_.value * 977);
    }

    private ref const(EntranceViewDef) viewOf(bool stands) const
    {
        foreach (ref row; views)
            if (row.stands == stands)
                return row;
        return views[0];
    }
}

/// It drifts in a slow figure of eight and always looks the same way, so that what is near moves against what is far.
Camera cameraOf(const EntranceViewDef view, double clock)
{
    Camera camera = {yaw: view.yaw, pitch: view.pitch, fieldOfView: view.fieldOfView, position: view.position};
    camera.position = view.position + camera.right * cast(float)(sin(clock * 0.21) * view.sway) + Vec3(0, 0, cast(float)(sin(clock * 0.42) * view.sway * 0.25));
    return camera;
}

/// The share of the pose's motion, and how much of the pose there is beside the stance.
struct Figure
{
    float share, weight;
}

private enum float comes = 0.12f, holds = 2.2f, leaves = 0.6f, rests = 6;      /// seconds

/// Since the class was chosen. The motion goes at its own speed until the moment to stay in, creeps on there, and gives way to the stance; and again.
/// Lasts: the whole motion, in seconds.
Figure figureAt(double since, float lasts, float stay) pure nothrow @nogc @safe
{
    const reach = lasts * stay, round = reach + holds + leaves + rests;
    const t = cast(float)(since - floor(since / round) * round);
    const first = since < round;        // it appears in the pose's beginning, and later comes from the stance
    if (t < reach)
        return Figure(t / lasts, first ? 1 : clamp(t / comes, 0.0f, 1.0f));
    const creeps = min(stay + (t - reach) / holds * 0.03f, stay + 0.03f, 1.0f);
    const goes = clamp((t - reach - holds) / leaves, 0.0f, 1.0f);
    return Figure(creeps, 1 - goes * goes * (3 - 2 * goes));
}

unittest // A motion of one second that stays at its half: there after 0.5 s, still there at 2.7, half gone at 3.0, gone at 3.3, and again from 9.3 s on
{
    import std.math : isClose;

    assert(figureAt(0, 1, 0.5f) == Figure(0, 1) && isClose(figureAt(0.25, 1, 0.5f).share, 0.25f));
    assert(isClose(figureAt(0.5, 1, 0.5f).share, 0.5f) && figureAt(2.6, 1, 0.5f).weight == 1);
    assert(isClose(figureAt(3.0, 1, 0.5f).weight, 0.5f, 1e-3) && figureAt(3.31, 1, 0.5f).weight == 0 && figureAt(9.2, 1, 0.5f).weight == 0);
    assert(isClose(figureAt(9.36, 1, 0.5f).weight, 0.5f, 1e-3) && isClose(figureAt(9.36, 1, 0.5f).share, 0.06f, 1e-3));
}

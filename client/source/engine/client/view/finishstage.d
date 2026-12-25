/// Where the finish is drawn: the camera, the people and their poses, the sky, the ground and the cut. Everything follows from the moment alone, in seconds,
/// and every number is ours. The camera looks along +x, and whoever struck stands before it.
module engine.client.view.finishstage;

import engine.client.lettering : chance;
import engine.client.view.bodies : BodyChange;
import engine.client.view.bodypose : BodyPose, sample, toMatrices;
import engine.client.view.clothing : clothed, Garment;
import engine.client.view.drawn : solid;
import engine.client.view.fighter : Side;
import engine.client.view.finish : FinishDef;
import engine.client.view.motions : Motion;
import engine.client.view.presentation : Presentation;
import engine.core.math : cross, dot, lerp, Mat4, normalized, Vec2, Vec3;
import engine.game.defs : SpellId;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.scene.effects : EffectVertex, Triangles;
import engine.scene.frame : ArtStyle, Camera, Cut, Instance, Sky;
import std.algorithm : clamp, max, min;
import std.math : cos, PI, sin;

private enum float lean = 0.72f;                                /// of the cut, from the level
package enum Vec2 cutSlope = Vec2(0.7518f, 0.6594f);            /// its cosine and sine

/// What somebody has on.
package struct Worn
{
    private const(Garment)[] garments;
    private const(uint)[] looks;
    private bool armed;
}

package Worn wornBy(const Presentation shown, UnitId id)
{
    return Worn(shown.looks.goods.garments, shown.looksOf(id).dup, shown.armed(id));
}

/// Somebody who stands there. The first is whoever fell, the second whoever struck.
package struct Actor
{
    private const(Side)* side;
    private const(BodyChange)* change;
    private Worn wears;
    Vec3 feet;
    private float facing = 0, size = 1;
    private Motion motion;
    private bool strikes;           /// goes through its blow at the cut. The others only breathe
    private Motion sinks;           /// of whoever fell: what it goes into at the cut,
    private float sinksMs = 0, over = 0;    /// how far into it, and how many seconds that takes

    package Vec3 chest() const { return feet + Vec3(0, 0, 1.25f * size); }
    package Vec3 crown() const { return feet + Vec3(0, 0, 2.45f * size); }

    /// Since the blow, below 0 before it.
    package Instance[] drawn(float since, bool whole, bool white) const
    {
        const fighter = side.fighter;
        const down = sinksMs > 0 && since >= 0;
        const clip = &fighter.motions.entries[down ? sinks : motion].variations[0];
        BodyPose pose;
        sample(*clip, down ? sunkAt(since / over) * sinksMs : strikes ? blowAt(since, contactOf(*clip)) : ((since + 9) * 400) % clip.length, pose);
        Mat4[] matrices;
        toMatrices(fighter.bones, pose, 0, 0, matrices);
        auto parts = clothed(fighter.instances(feet, facing, matrices, false, size, change), *fighter, wears.garments, wears.looks, wears.armed);
        foreach (ref part; parts)
        {
            part.person = whole;    // whoever fell is cut as the world is
            part.white = white;
        }
        return parts;
    }

    private static float contactOf(Clip)(const ref Clip clip)
    {
        foreach (name; ["hit", "release"])
            foreach (marker; clip.markers)
                if (marker.name == name)
                    return marker.at;
        return clip.length * 0.55f;
    }
}

/// What the picture needs to know of the fight.
package const(FinishDef)[] finishes(const Presentation shown) { return shown.tables.finishes; }
package const(Side) sideOf(const Presentation shown, UnitId id) { return shown.sides[id.value - 1]; }
package ArtStyle artStyle(const Presentation shown, uint id) { return shown.tables.style(id); }

/// The movement of a blow. Idle: it has none of its own.
package Motion launchOf(const Presentation shown, SpellId spell) { return spell ? shown.stage.motionsOf(spell).launch : Motion.idle; }

private Motion stanceOf(const Presentation shown, const Side side)
{
    return side.look ? side.stance : shown.tables.look(side.class_).stance;
}

/// Milliseconds into the clip: it is held back, creeping, goes through in 80 ms, and then stands almost still.
package float blowAt(float since, float contact) pure nothrow @nogc @safe
{
    const back = max(0.0f, contact - 260);
    if (since < -0.08f)
        return max(0.0f, back - 40 * min(1, -since));
    return since < 0 ? lerp(back, contact, (since + 0.08f) / 0.08f) : contact + 90 * min(1, since / 1.8f);
}

/// From 0 at the cut to 1 at the end of the picture: most of it early, and never quite still before the end.
package float sunkAt(float share) pure nothrow @nogc @safe
{
    const left = 1 - clamp(share, 0.0f, 1.0f);
    return 1 - left * left;
}

/// Whoever struck in front, to the left; whoever fell behind, to the right and large; friends to both sides. Whoever of them lies on the ground is on one knee.
package Actor[] castOf(const World world, UnitId own, const Presentation shown, const Side fallen, const(BodyChange)* change, const Side striker, Worn wears, UnitId struck, Motion blow, const ref FinishDef row)
{
    static const(Side)* kept(const Side side)
    {
        auto one = new Side;
        *one = cast() side;
        return one;
    }
    const known = struck && striker.fighter && world.exists(struck) && world.unit(struck).side == world.unit(own).side;
    const who = known ? struck : own;
    Actor[] all;
    all ~= Actor(kept(fallen), change, Worn.init, Vec3(6.2f, -1.75f, 0), PI + 0.12f, change ? change.size : fallen.fighter.size, row.falls, false, row.sinks, row.sinksMs, (row.lastsMs - row.cutMs) / 1000f);
    const front = known ? striker : shown.sideOf(who);
    all ~= Actor(kept(front), null, known ? wears : wornBy(shown, who), Vec3(0, 0.62f, 0), PI + 0.62f, front.fighter.size, blow == Motion.idle || !known ? Motion.finisher : blow, true);
    static immutable Vec3[3] places = [Vec3(2.3f, 2.35f, 0), Vec3(2.6f, -2.85f, 0), Vec3(4.2f, 3.4f, 0)];
    size_t friends;
    foreach (ref unit; world.units)
    {
        if (unit.id == who || unit.side != world.unit(own).side || unit.apart || friends == places.length)
            continue;
        const side = shown.sideOf(unit.id);
        const place = places[friends++];
        all ~= Actor(kept(side), null, wornBy(shown, unit.id), place, PI + (place.y > 0 ? 0.35f : -0.35f), side.fighter.size, unit.alive ? shown.stanceOf(side) : Motion.aimKneel);
    }
    return all;
}

/// Low, before whoever struck. It comes nearer until the blow, is thrown back by it, and then creeps nearer until the end.
package Camera cameraAt(float at, float cutAt, float ends, float aspect)
{
    const since = at - cutAt;
    const near = since < 0 ? lerp(3.55f, 2.95f, at / cutAt) : lerp(3.35f, 2.9f, min(1, since / (ends - cutAt)));
    const jolt = since > 0 && since < 0.25f ? (1 - since / 0.25f) * 0.05f * sin(since * 90) : 0;
    auto camera = Camera(Vec3(-near, 0, 0.72f + jolt));
    camera.yaw = -0.03f;
    camera.pitch = 0.17f;
    // A narrow window shows as much from side to side as a wide one.
    camera.fieldOfView *= clamp((16 / 9f) / aspect, 1.0f, 1.4f);
    return camera;
}

package float linesAt(float at, float cutAt) pure nothrow @nogc @safe
{
    return at < cutAt ? 0.35f + 0.65f * at / cutAt : max(0.0f, 1 - (at - cutAt) / 0.7f);
}

/// Through whoever fell, seen along its edge: a leaning line across the picture. It springs open and stays.
package Cut cutAtMoment(float since, Vec3 fallen, const Camera camera)
{
    if (since < 0)
        return Cut.init;
    const middle = fallen + Vec3(0, 0, 2);
    const along = normalized(Vec3(middle.x - camera.position.x, middle.y - camera.position.y, 0));
    const right = Vec3(along.y, -along.x, 0);
    Cut cut = {from: middle - along * 6, along: along, across: right * sin(lean) - Vec3(0, 0, cos(lean))};
    cut.open = 0.85f * min(1, since / 0.06f) * (1 + 0.25f * min(1, since / 2));
    return cut;
}

package Sky skyFrom(const ArtStyle style, float ink)
{
    Sky sky = {towardsSun: normalized(Vec3(0.86f, -0.34f, 0.38f)), sun: Vec3(0.55f, 0.30f, 0.26f), ambient: Vec3(0.66f, 0.54f, 0.60f), fogStart: 60, fogEnd: 400, ink: ink, night: true};
    foreach (i, ref band; sky.bands)
        band = lerp(style.skyHigh, style.skyLow, float(i) / (sky.bands.length - 1));
    return sky;
}

/// A plain of one colour with a few strokes on it, open where the cut goes through.
package EffectVertex[] floorOf(const ArtStyle style, const Cut cut)
{
    Triangles all;
    void quad(Vec3 a, Vec3 b, Vec3 c, Vec3 d, Vec3 colour)
    {
        all ~= [solid(a, colour), solid(b, colour), solid(c, colour), solid(c, colour), solid(b, colour), solid(d, colour)];
    }
    enum float far = 90, wide = 120;
    if (cut.open <= 0)
        quad(Vec3(-8, wide, 0), Vec3(far, wide, 0), Vec3(-8, -wide, 0), Vec3(far, -wide, 0), style.ground);
    else
    {
        // where the leaning cut meets the ground
        const right = Vec3(cut.along.y, -cut.along.x, 0), level = dot(cut.across, right);
        const root = Vec3(cut.from.x, cut.from.y, 0) + right * (cut.from.z * cut.across.z / level);
        foreach (half; [-1, 1])
        {
            const out_ = right * (half * wide), gap = right * (half * cut.open * 6);
            quad(root - cut.along * 12, root + cut.along * 60 + gap, root - cut.along * 12 + out_, root + cut.along * 60 + out_, style.ground);
        }
    }
    foreach (i; 0 .. 46)
    {
        const at = Vec3(1 + 34 * chance(i * 5 + 1) * chance(i * 5 + 2), (chance(i * 5 + 3) - 0.5f) * 40, 0.01f);
        const long_ = 0.6f + 2.4f * chance(i * 5 + 4), thick = 0.03f + 0.05f * chance(i * 5 + 5);
        quad(at, at + Vec3(0, long_, 0), at + Vec3(thick, long_ * 0.1f, 0), at + Vec3(thick, long_ * 0.9f, 0), style.groundShade);
    }
    return all;
}

unittest // Held 260 ms before its contact at 400, through it at the moment of the cut, and 90 ms further at most
{
    import std.math : abs;
    assert(abs(blowAt(-1, 400) - 100) < 1e-3 && abs(blowAt(-0.04f, 400) - 270) < 1e-2 && blowAt(0, 400) == 400 && blowAt(5, 400) == 490);
    assert(blowAt(-1, 100) == 0);
}

unittest // Three quarters of the way down after half of the time, and still moving shortly before the end
{
    assert(sunkAt(0) == 0 && sunkAt(0.5f) == 0.75f && sunkAt(1) == 1 && sunkAt(2) == 1 && sunkAt(0.9f) < 0.991f);
}

unittest // Whoever fell stands in the cut, 6 yards along it, and its edge is seen from the camera as a line
{
    import engine.core.math : length;
    import std.math : abs;
    const camera = cameraAt(1, 0.8f, 3, 16 / 9f), fallen = Vec3(6.2f, -1.75f, 0);
    const cut = cutAtMoment(0.06f, fallen, camera);
    assert(abs(dot(fallen + Vec3(0, 0, 2) - cut.from, cut.along) - 6) < 1e-4 && abs(dot(fallen + Vec3(0, 0, 2) - cut.from, cut.across)) < 1e-4);
    assert(abs(length(cut.across) - 1) < 1e-4 && abs(dot(cut.along, cut.across)) < 1e-4);
    assert(abs(dot(Vec3(camera.position.x, camera.position.y, 2) - cut.from, cut.across)) < 1e-4);
    assert(cutAtMoment(-0.01f, fallen, camera).open == 0 && abs(cut.open - 0.856f) < 1e-3);
}

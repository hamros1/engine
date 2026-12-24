/// A red eye over the head of whoever an enemy goes for that a computer plays, when it could have gone for somebody else. Ours.
module engine.client.hunted;

import engine.client.ink;
import engine.client.state : Picture;
import engine.client.view.matchview : MatchView;
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.scene.flat : FlatVertex;
import engine.uimodel.views : ScreenView;
import std.algorithm : canFind, clamp, count, max, min;

package enum Vec4 huntedRed = Vec4(0.86f, 0.06f, 0.10f, 1);

/// Nobody, if the player is the only one on their side: then it is clear.
void tellHunted(ref ScreenView screen, const ref Picture world, const MatchView view)
{
    const own = world.area.you in world.units;
    if (!own || world.units.byValue.count!((ref const unit) => unit.side == own.side) < 2)
        return;
    foreach (id, ref unit; world.units)
    {
        const prey = unit.after in world.units;
        if (!prey || unit.side == own.side || !unit.vitals.health)
            continue;
        const who = view.local(unit.after).value;
        if (who && !screen.hunted.canFind(who))
            screen.hunted ~= who;
        if (screen.boss.there && view.local(id).value == screen.boss.unit)
            screen.boss.after = prey.name;
    }
}

package struct Eyes
{
    private enum float opens = 0.22f;       /// seconds
    private float[uint] ages;               /// by the unit under it

    void show(const uint[] hunted, float seconds)
    {
        float[uint] now;
        foreach (unit; hunted)
            now[unit] = ages.get(unit, -seconds) + seconds;
        ages = now;
    }

    /// NameOf gives the point over a unit's head where its name belongs.
    void draw(ref FlatVertex[] paint, const Mat4 projection, Vec2 window, scope Vec3 delegate(uint unit) nameOf) const
    {
        foreach (unit, age; ages)
        {
            const at = nameOf(unit), seen = projection * Vec4(at.x, at.y, at.z + 0.75f, 1);
            if (seen.w <= 0.2f)
                continue;
            const size = window.y * 0.034f * clamp(11 / seen.w, 0.7f, 1.3f);
            const middle = Vec2((seen.x / seen.w + 1) / 2 * window.x, max(size * 1.4f, (1 - seen.y / seen.w) / 2 * window.y));
            eye(paint, middle, size * (1 + 1.4f * (1 - min(1, age / opens))), min(1, age / opens));
        }
    }
}

/// Wide open at 1, a line at 0. Size is half of its width.
package void eye(ref FlatVertex[] paint, Vec2 middle, float size, float open)
{
    void lid(float grown, Vec4 colour)
    {
        const wide = size * grown, high = size * 0.58f * open + size * (grown - 1);
        const left = middle - Vec2(wide, -0.10f * size), right = middle + Vec2(wide, -0.10f * size);
        const above = [Vec2(-0.45f, -0.86f), Vec2(0.10f, -1), Vec2(0.62f, -0.62f)], below = [Vec2(0.48f, 0.72f), Vec2(-0.10f, 0.92f), Vec2(-0.62f, 0.56f)];
        Vec2[8] edge = [left, middle, middle, middle, right, middle, middle, middle];
        foreach (i; 0 .. 3)
        {
            edge[1 + i] = middle + Vec2(above[i].x * wide, above[i].y * high);
            edge[5 + i] = middle + Vec2(below[i].x * wide, below[i].y * high);
        }
        foreach (i; 0 .. edge.length)
            triangle(paint, middle, edge[i], edge[(i + 1) % $], colour);
    }
    // three lashes, so that it reads as an eye from far away
    foreach (lean; [-0.7f, 0.0f, 0.7f])
        stroke(paint, middle + Vec2(lean * 0.6f * size, -0.4f * size), middle + Vec2(lean * 1.35f * size, (-1.35f + 0.25f * (lean < 0 ? -lean : lean)) * size), size * 0.26f, black, 0.1f);
    lid(1.24f, black);
    lid(1, huntedRed);
    triangle(paint, middle + Vec2(-0.15f * size, 0), middle + Vec2(0, -0.62f * size * open), middle + Vec2(0.15f * size, 0), black);
    triangle(paint, middle + Vec2(-0.15f * size, 0), middle + Vec2(0.15f * size, 0), middle + Vec2(0, 0.62f * size * open), black);
    triangle(paint, middle + Vec2(-0.42f * size, -0.18f * size * open), middle + Vec2(-0.24f * size, -0.40f * size * open), middle + Vec2(-0.20f * size, -0.12f * size * open), paper);
}

unittest // it stays over the head, and whoever it leaves has none
{
    import engine.scene.frame : Camera;
    import std.math : abs;

    const projection = Camera(Vec3(0, 0, 0)).projection(16 / 9.0f);
    Eyes eyes;
    FlatVertex[] paint;
    eyes.show([2], 0.1f);
    eyes.show([2], 1);
    eyes.draw(paint, projection, Vec2(1600, 900), unit => Vec3(10, 0, -0.75f));
    assert(paint.length);
    foreach (ref corner; paint)
        assert(abs(corner.place.x - 800) < 70 && abs(corner.place.y - 450) < 70);
    eyes.show(null, 0.1f);
    paint = null;
    eyes.draw(paint, projection, Vec2(1600, 900), unit => Vec3(10, 0, 0));
    assert(!paint.length);
}

/// The flag between two who fight a duel: a tall pole with a torn strip of cloth, half in the colour of each. It drops from above and cracks the ground, and it falls
/// towards whoever has lost. And the border of the duel, as a line of light near whoever comes to it. Shapes, times and sizes are all ours.
module engine.client.view.duelflags;

import engine.client.looks : Looks;
import engine.client.view.drawn : band, solid;
import engine.client.view.matter : chance;
import engine.client.view.zones : groundAt;
import engine.core.math : cross, dot, length, lerp, normalized, Vec3, Vec4;
import engine.game.collision : CollisionMap;
import engine.game.world : World;
import engine.protocol.flags : DuelFlag, FlagState;
import engine.protocol.units : decodeFacing;
import engine.scene.effects : EffectVertex, Triangles;
import engine.scene.frame : Camera;
import std.algorithm : canFind, clamp, max, min, remove, sort;
import std.math : abs, cos, exp, PI, sin, sqrt;

private enum float high = 4.6f, thick = 0.11f, long_ = 2.7f, broad = 1.15f;     /// yards: the pole, and the cloth away from it and down
private enum float drops = 0.24f, dropsFrom = 16;                               /// seconds, and yards above
private enum float topples = 0.6f, goes = 0.25f;                                /// seconds
private enum float dusts = 0.75f;
private enum Vec3 ink = Vec3(0.03f, 0.02f, 0.05f), wood = Vec3(0.36f, 0.24f, 0.15f), dust = Vec3(0.72f, 0.66f, 0.55f);

/// That of its health, by which one knows a class everywhere else, or gold for a class without one.
Vec3 colourOf(const Looks looks, uint class_)
{
    foreach (ref row; looks.classes)
        if (row.class_.value == class_ && row.colour)
        {
            const colour = looks.colours[row.colour.value - 1].value;
            return Vec3(colour.x, colour.y, colour.z);
        }
    return Vec3(0.86f, 0.68f, 0.24f);
}

struct DuelFlags
{
    private static struct Shown
    {
        uint number;
        Vec3 foot, way;                 /// towards whoever lost
        Vec3[2] colours;
        float age = 0;                  /// since it came down
        float fallen = 0, gone = 0;     /// since then. 0: not yet
        bool falls, there;
    }

    private Shown[] shown;
    private uint newest;                /// of all numbers that it has seen. The older ones do not drop again
    private float clock = 0;
    private bool hasBorder;
    private Vec3 middle;
    bool isOut;                         /// the player has gone too far from it

    /// What the server says now. Whoever has just come finds those standing that stood before. ColourOf gives that of a class.
    void follow(const DuelFlag[uint] told, bool justCame, scope Vec3 delegate(uint class_) colourOf)
    {
        foreach (ref one; shown)
            one.there = false;
        hasBorder = false;
        uint last = newest;
        foreach (number, ref flag; told)
        {
            last = max(last, number);
            Shown* known;
            foreach (ref one; shown)
                if (one.number == number)
                    known = &one;
            if (!known)
            {
                Shown fresh = {number: number, foot: Vec3(flag.position[0], flag.position[1], flag.position[2]), age: justCame || number <= newest ? 60 : 0};
                foreach (i, ref side; flag.sides)
                    fresh.colours[i] = colourOf(side.class_);
                if (fresh.colours[0] == fresh.colours[1])
                    fresh.colours[1] = lerp(fresh.colours[1], Vec3(0.95f, 0.91f, 0.84f), 0.7f);
                fresh.fallen = justCame && flag.state == FlagState.fallen ? topples : 0;
                shown ~= fresh;
                known = &shown[$ - 1];
            }
            known.there = true;
            if (flag.state == FlagState.fallen && !known.falls)
            {
                known.falls = true;
                const angle = decodeFacing(flag.facing);
                known.way = Vec3(cos(angle), sin(angle), 0);
            }
            if (flag.yours && flag.state == FlagState.standing)
            {
                hasBorder = true;
                middle = known.foot;
            }
        }
        newest = last;
    }

    void advance(float seconds)
    {
        clock += seconds;
        foreach (ref one; shown)
        {
            one.age += seconds;
            if (one.falls)
                one.fallen += seconds;
            if (!one.there)
                one.gone += seconds;
        }
        shown = shown.remove!(one => one.gone > goes);
    }

    /// Whoever is too far away sees the line where coming back counts.
    void draw(ref Triangles paint, const Camera camera, const World world, Vec3 feet)
    {
        shown.sort!((a, b) => length(a.foot - camera.position) > length(b.foot - camera.position));
        foreach (ref one; shown)
            draw(paint, one, camera);
        if (hasBorder)
            foreach (ref row; world.rules.tables.matchBorders)
                if (row.mode == world.mode)
                    border(paint, world.map, feet, isOut ? row.returnYards : row.leaveYards);
    }

    private void draw(ref Triangles paint, const ref Shown one, const ref Camera camera) const
    {
        const size = 1 - one.gone / goes, fall = max(0, 1 - one.age / drops), since = one.age - drops;
        const tip = min(1f, one.fallen / topples), shakes = since > 0 ? 0.07f * sin(38 * since) * exp(-6 * since) : 0;
        const lean = tip * tip * (float(PI) / 2 - 0.03f) + shakes;
        const way = one.falls ? one.way : Vec3(1, 0, 0);
        const axis = Vec3(0, 0, 1) * cos(lean) + way * sin(lean);
        const foot = one.foot + Vec3(0, 0, dropsFrom * (1 - (1 - fall) * (1 - fall)) * (fall > 0) + 0.07f);
        // the wind blows it to one side, and on the ground it lies beside its pole
        const wind = normalized(lerp(Vec3(0.94f, 0.34f, 0), Vec3(-way.y, way.x, 0), tip));
        const out_ = normalized(cross(axis, wind));
        if (since > 0)
            ground(paint, one, since);
        // each point of the cloth: along it from 0 at the pole to 1, and down it from 0 to 1
        Vec3 at(float along, float down)
        {
            const wave = 0.17f * sin(along * 7 - clock * 7 + one.number) * along * (1 - 0.85f * tip) + 0.05f * sin(along * 17 - clock * 11) * along * (1 - tip);
            const hangs = 0.35f * along * along * (1 - tip);
            return foot + (axis * (high - 0.25f - down * broad - hangs) + wind * (along * long_) + out_ * wave) * size;
        }
        enum pieces = 10, teeth = 5;
        const back = camera.forward * 0.04f;
        foreach (layer; 0 .. 2)                         // black behind it, and then the colours
        {
            foreach (half; 0 .. 2)
                foreach (i; 0 .. pieces)
                {
                    const a = i * 0.8f / pieces, b = (i + 1) * 0.8f / pieces, top = half * 0.5f, low = top + 0.5f;
                    if (!layer)
                    {
                        band(paint, at(a, top - 0.06f) + back, at(b, top - 0.06f) + back, at(a, low + 0.06f) + back, at(b, low + 0.06f) + back, ink);
                        continue;
                    }
                    const fold = 0.86f + 0.14f * sin((a + b) * 3.5f - clock * 7 + one.number + 1.5f);
                    band(paint, at(a, top), at(b, top), at(a, low), at(b, low), one.colours[half] * fold);
                }
            foreach (i; 0 .. teeth)                     // torn at its end
            {
                const top = i / float(teeth), low = (i + 1) / float(teeth), far = 0.84f + 0.17f * chance(one.number * 7 + i, 5) + (layer ? 0 : 0.03f);
                const shift = layer ? Vec3.init : back;
                const colour = layer ? one.colours[top + 0.5f / teeth < 0.5f ? 0 : 1] * 0.9f : ink;
                paint ~= [solid(at(0.8f, top) + shift, colour), solid(at(0.8f, low) + shift, colour), solid(at(far, (top + low) / 2) + shift, colour)];
            }
        }
        pole(paint, camera, foot, axis, size);
    }

    /// Turned to the camera, with a dark edge and a point.
    private static void pole(ref Triangles paint, const ref Camera camera, Vec3 foot, Vec3 axis, float size)
    {
        const top = foot + axis * (high * size), side = normalized(cross(axis, camera.position - foot), camera.right);
        foreach (layer; 0 .. 2)
        {
            const half = side * ((layer ? thick : thick + 0.07f) / 2 * size), colour = layer ? wood : ink;
            band(paint, foot - half, foot + half, top - half, top + half, colour);
            const tip = top + axis * ((layer ? 0.34f : 0.42f) * size);
            paint ~= [solid(top - half * 1.9f, layer ? Vec3(0.78f, 0.80f, 0.84f) : colour), solid(top + half * 1.9f, layer ? Vec3(0.6f, 0.62f, 0.68f) : colour), solid(tip, layer ? Vec3(0.9f, 0.92f, 0.95f) : colour)];
        }
    }

    /// Cracks for as long as it is there, and dust when it strikes and when it lies down.
    private static void ground(ref Triangles paint, const ref Shown one, float since)
    {
        const opens = min(1f, since / 0.08f) * (1 - one.gone / goes), foot = one.foot + Vec3(0, 0, 0.04f);
        foreach (i; 0 .. 8)
        {
            const seed = one.number * 31 + i;
            float angle = 2 * float(PI) * (i + 0.6f * chance(seed, 1)) / 8;
            Vec3 from = foot;
            float wide = 0.13f;
            foreach (j; 0 .. 3)
            {
                angle += (chance(seed + j, 2) - 0.5f) * 1.1f;
                const way = Vec3(cos(angle), sin(angle), 0), side = Vec3(-way.y, way.x, 0);
                const to = from + way * ((0.3f + 0.4f * chance(seed + j, 3)) * opens);
                const thin = j == 2 ? 0 : wide * 0.6f;
                band(paint, from - side * (wide / 2), from + side * (wide / 2), to - side * (thin / 2), to + side * (thin / 2), ink);
                from = to;
                wide = thin;
            }
        }
        puffs(paint, one.foot, since, one.number, 1);
        if (one.fallen > topples)
            foreach (i; 0 .. 3)
                puffs(paint, one.foot + one.way * (high * (0.4f + 0.3f * i)), one.fallen - topples, one.number + i * 11 + 3, 0.5f);
    }

    private static void puffs(ref Triangles paint, Vec3 at, float age, uint seed, float size)
    {
        if (age <= 0 || age >= dusts)
            return;
        const share = age / dusts, far = 1 - (1 - share) * (1 - share);
        foreach (i; 0 .. 9)
        {
            const angle = 2 * float(PI) * (i + chance(seed + i, 4)) / 9, way = Vec3(cos(angle), sin(angle), 0);
            const middle = at + way * (size * (0.3f + 1.7f * far)) + Vec3(0, 0, size * (0.15f + 0.5f * far * chance(seed + i, 5)));
            const r = size * (0.24f + 0.2f * chance(seed + i, 6)) * (1 - share);
            const side = Vec3(-way.y, way.x, 0);
            enum corners = 6;
            Vec3 corner(size_t k) { return middle + (side * cos(k * 2 * float(PI) / corners) + Vec3(0, 0, 1) * sin(k * 2 * float(PI) / corners)) * r; }
            foreach (k; 1 .. corners - 1)
                paint ~= [solid(corner(0), dust), solid(corner(k), dust), solid(corner(k + 1), dust)];
        }
    }

    /// Only the part near the player, and the fainter the farther away. The rules count height too, so it bends inwards on a hill.
    private void border(ref Triangles paint, const CollisionMap map, Vec3 feet, float radius) const
    {
        enum float near = 12, step = 0.5f, wide = 0.26f;
        const from = Vec3(feet.x - middle.x, feet.y - middle.y, 0), gap = abs(length(feet - middle) - radius);
        if (gap >= near)
            return;
        const straight = normalized(from, Vec3(1, 0, 0)), turn = step / radius;
        Vec3[2] last;
        float before = 0;
        foreach (i; 0 .. cast(int)(2 * near / step) + 1)
        {
            const angle = (i - near / step) * turn, way = Vec3(straight.x * cos(angle) - straight.y * sin(angle), straight.x * sin(angle) + straight.y * cos(angle), 0);
            Vec3 place = middle + way * radius;
            place.z = groundAt(map, Vec3(place.x, place.y, feet.z));
            const rises = place.z - middle.z;
            place = middle + way * sqrt(max(0, radius * radius - rises * rises));
            place.z = groundAt(map, Vec3(place.x, place.y, feet.z)) + 0.05f;
            const light = 0.9f * clamp(1.7f * (1 - length(place - feet) / near), 0f, 1f);
            const Vec3[2] now = [place - way * (wide / 2), place + way * (wide / 2)];
            if (i && light + before > 0)
            {
                const a = Vec4(1, 0.96f, 0.82f, before), b = Vec4(1, 0.96f, 0.82f, light);
                paint ~= [EffectVertex(last[0], a), EffectVertex(last[1], a), EffectVertex(now[0], b), EffectVertex(now[0], b), EffectVertex(last[1], a), EffectVertex(now[1], b)];
            }
            last = now;
            before = light;
        }
    }
}

unittest // It drops for whoever is there and stands for whoever comes later, falls towards whoever lost, and is gone a moment after the server says so
{
    import engine.protocol.flags : DuelEnd, DuelSide;
    import engine.protocol.units : encodeFacing;

    DuelFlags all;
    DuelFlag[uint] told = [3: DuelFlag(3, FlagState.standing, DuelEnd.none, false, [10f, 0f, 0f], 0, [DuelSide("A", 1), DuelSide("B", 2)])];
    Triangles drawn()
    {
        Triangles paint;
        all.draw(paint, Camera(Vec3(0, -10, 2)), null, Vec3.init);
        return paint;
    }
    float highest()
    {
        float most = -100;
        foreach (v; drawn[])
            most = max(most, v.position.z);
        return most;
    }
    all.follow(told, false, class_ => Vec3(class_, 0, 0));
    all.advance(0.01f);
    assert(highest > 15);
    all.advance(1);
    assert(abs(highest - 5) < 0.3f);
    told[3].state = FlagState.fallen;
    told[3].facing = encodeFacing(PI);
    all.follow(told, false, class_ => Vec3.init);
    all.advance(2);
    assert(highest < 0.8f);
    float farthest = 100;
    foreach (v; drawn[])
        farthest = min(farthest, v.position.x);
    assert(abs(farthest - 5) < 0.5f);                   // 4.6 and its point, back along x
    all.follow(null, false, class_ => Vec3.init);
    all.advance(0.1f);
    assert(all.shown.length == 1);
    all.advance(0.2f);
    assert(!all.shown.length);
    all.follow(told, true, class_ => Vec3.init);
    all.advance(0.01f);
    assert(highest < 0.8f);
}

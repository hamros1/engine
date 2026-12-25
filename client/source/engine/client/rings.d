/// The ring of teeth over somebody who learns. Each blow of one kind drives a tooth into it, in the shape and colour of that kind. Full, it bites shut;
/// broken, it bursts, and light stands in it as long as its unit is open. After the wheel of Mahoraga in Jujutsu Kaisen, but a jaw. Everything here is ours.
module engine.client.rings;

import engine.client.hunted : Eyes;
import engine.client.ink;
import engine.client.lettering : chance;
import engine.client.looks : Looks;
import engine.client.stops : drawStops;
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.game.defs : Stat;
import engine.game.lessons : learntBy, lessonOf, teethOf;
import engine.game.missionforms : isIn;
import engine.game.unit : Unit;
import engine.game.world : World;
import engine.scene.flat : FlatVertex;
import engine.uimodel.views : BossView, RingView, StopView, ToothShape;
import std.algorithm : any, canFind, clamp, max, min;
import std.math : cos, PI, sin, sqrt;

private enum Vec4 light = Vec4(1, 0.86f, 0.42f, 1);

RingView ringOf(const World world, const ref Unit unit, const Looks looks) @safe
{
    RingView view = {unit: unit.id.value};
    const lesson = lessonOf(world, unit);
    if (!lesson)
        return view;
    view.there = true;
    view.most = cast(ubyte) teethOf(world, *lesson, world.rules.tables.lessonKinds[0].learnt);
    foreach (ref aura; unit.auras)
        if (aura.spell == lesson.gap || aura.spell == lesson.broken)
            view.open = clamp((aura.ends - world.now).count / float(aura.length.count), 0.01f, 1);
    if (const knows = learntBy(world, unit))
        foreach (ref kind; world.rules.tables.lessonKinds)
            if (kind.learnt == knows.spell)
                foreach (ref look; looks.kinds)
                    if (look.kind == kind.id)
                    {
                        view.teeth = knows.stacks;
                        view.shape = look.shape;
                        view.colour = looks.colours[look.colour.value - 1].value;
                        view.left = clamp((knows.ends - world.now).count / float(knows.length.count), 0, 1);
                    }
    return view;
}

/// Nothing for whoever is no creature.
BossView bossOf(const World world, const ref Unit unit, const Looks looks) @safe
{
    BossView view;
    if (!world.mode || !world.rules.tables.creatures.canFind!((ref const row) => row.class_ == unit.class_))
        return view;
    view.there = true;
    view.unit = unit.id.value;
    foreach (ref row; looks.classes)
        if (row.class_ == unit.class_)
            view.name = row.title;
    view.health = unit.health;
    view.maxHealth = cast(int) unit.stat(Stat.maxHealth);
    ubyte form = 1;                 // what it was born with says which
    foreach (ref row; looks.forms)
        if (row.spell && unit.auras.any!((ref const aura) => aura.spell == row.spell))
            form = row.order;
    foreach (ref phase; looks.phases)
        if (phase.class_ == unit.class_ && phase.fromPercent < 100 && isIn(form, phase.fromForm, phase.toForm))
            view.notches ~= phase.fromPercent / 100f;
    view.ring = ringOf(world, unit, looks);
    return view;
}

/// Outlines from the base of a tooth, where it sits in the ring, to its tip at 1. Every one can be filled from its middle.
private immutable Vec2[][ToothShape.max + 1] outlines = [
    ToothShape.fang: [Vec2(-0.44f, 0), Vec2(0.40f, 0), Vec2(0.36f, 0.34f), Vec2(0.10f, 1), Vec2(0.02f, 0.62f), Vec2(-0.28f, 0.34f)],
    ToothShape.hook: [Vec2(-0.30f, 0), Vec2(0.26f, 0), Vec2(0.42f, 0.38f), Vec2(0.22f, 0.76f), Vec2(-0.42f, 1), Vec2(-0.08f, 0.60f), Vec2(-0.12f, 0.36f)],
    ToothShape.screw: [Vec2(-0.46f, 0), Vec2(0.46f, 0), Vec2(0.28f, 0.20f), Vec2(0.38f, 0.28f), Vec2(0.17f, 0.50f), Vec2(0.26f, 0.58f), Vec2(0, 1),
        Vec2(-0.26f, 0.58f), Vec2(-0.17f, 0.50f), Vec2(-0.38f, 0.28f), Vec2(-0.28f, 0.20f)],
    ToothShape.block: [Vec2(-0.36f, 0), Vec2(0.36f, 0), Vec2(0.50f, 0.30f), Vec2(0.50f, 0.78f), Vec2(0.30f, 0.94f), Vec2(-0.30f, 0.94f), Vec2(-0.50f, 0.78f), Vec2(-0.50f, 0.30f)],
    ToothShape.arrow: [Vec2(-0.20f, 0), Vec2(0.20f, 0), Vec2(0.17f, 0.42f), Vec2(0.50f, 0.36f), Vec2(0, 1), Vec2(-0.50f, 0.36f), Vec2(-0.17f, 0.42f)],
    ToothShape.flame: [Vec2(-0.32f, 0), Vec2(0.32f, 0), Vec2(0.46f, 0.32f), Vec2(0.26f, 0.48f), Vec2(0.30f, 0.80f), Vec2(0.06f, 0.62f), Vec2(-0.04f, 1),
        Vec2(-0.18f, 0.58f), Vec2(-0.40f, 0.72f), Vec2(-0.42f, 0.28f)],
    ToothShape.shard: [Vec2(-0.12f, 0), Vec2(0.12f, 0), Vec2(0.36f, 0.40f), Vec2(0, 1), Vec2(-0.36f, 0.40f)],
    ToothShape.bar: [Vec2(-0.24f, 0), Vec2(0.24f, 0), Vec2(0.20f, 0.86f), Vec2(0, 1), Vec2(-0.20f, 0.86f)],
    ToothShape.star: [Vec2(-0.16f, 0), Vec2(0.16f, 0), Vec2(0.17f, 0.32f), Vec2(0.50f, 0.46f), Vec2(0.17f, 0.60f), Vec2(0, 1), Vec2(-0.17f, 0.60f),
        Vec2(-0.50f, 0.46f), Vec2(-0.17f, 0.32f)],
];

/// What one ring remembers between frames.
package struct Ring
{
    private enum float drives = 0.14f, shuts = 0.10f, flies = 0.55f;        /// seconds: a tooth goes in, the ring bites, and its pieces fly away
    private RingView view;
    private Vec4 colour;                    /// of what it knew last
    private ToothShape shape;
    private float clock = 0, driven = 10, shut = 10, burst = 10, lost = 10;
    private ubyte gone;                     /// how many teeth fell out when it began again

    bool there() const { return view.there; }
    bool stops() const { return view.stops.most > 0; }

    void show(const RingView now, float seconds, bool withStops = true)
    {
        clock += seconds;
        driven += seconds;
        shut += seconds;
        burst += seconds;
        lost += seconds;
        if (now.unit != view.unit)
            driven = shut = burst = lost = 10;
        else
        {
            if (now.teeth > view.teeth || now.teeth && now.shape != view.shape)
                driven = 0;
            if (now.teeth && now.teeth == now.most && view.teeth != view.most)
                shut = 0;
            if (now.open && !view.open)
                burst = 0;
            else if (view.teeth && !now.open && (now.teeth < view.teeth || now.shape != view.shape))
            {
                lost = 0;
                gone = view.teeth;
            }
        }
        if (view.teeth)
        {
            colour = view.colour;
            shape = view.shape;
        }
        view = now.copy;
        if (!withStops)
            view.stops = StopView.init;
    }

    /// Reach is the radius of the ring, in pixels.
    void draw(ref FlatVertex[] paint, Vec2 middle, float reach, float unquiet) const
    {
        if (stops)
            drawStops(paint, view.stops, middle, reach, clock);
        if (!view.there)
            return;
        const full = view.teeth && view.teeth == view.most, wild = unquiet > 0 && (full || view.open);
        const moment = drawing(31, clock, wild);
        const thick = reach * 0.17f;
        if (view.open)
        {
            // Nothing is left of it but light, which goes out from above on both sides.
            const beat = 1 + 0.10f * sin(clock * 17) * min(1, unquiet);
            star(paint, middle, Vec2(1, 1) * reach * 1.65f * beat, 15, moment, black);
            star(paint, middle, Vec2(1, 1) * reach * 1.48f * beat, 15, moment, light);
            star(paint, middle, Vec2(1, 1) * reach * 0.95f * beat, 11, moment + 7, Vec4(1, 1, 1, 1));
            arc(paint, middle, reach * 1.12f, thick * 1.5f, 1, black, 3);
            arc(paint, middle, reach * 1.12f, thick * 0.8f, view.open, mixed(light, Vec4(1, 0.45f, 0.1f, 1), 1 - view.open), 3);
        }
        else
        {
            const jolt = shut < 0.3f ? (1 - shut / 0.3f) * reach * 0.16f * min(1, unquiet) : 0;
            middle = middle + Vec2(chance(moment + 1) - 0.5f, chance(moment + 2) - 0.5f) * (2 * jolt);
            if (full)
            {
                star(paint, middle, Vec2(1, 1) * reach * 1.55f, 12, moment, black);
                star(paint, middle, Vec2(1, 1) * reach * 1.42f, 12, moment, view.colour);
            }
            disc(paint, middle, reach, Vec4(0.05f, 0.03f, 0.08f, full ? 1 : 0.72f));
            arc(paint, middle, reach, thick * 1.75f, 1, black, 3);
            arc(paint, middle, reach, thick, 1, mixed(paper, black, view.teeth ? 0.62f : 0.35f), 3);
            if (view.teeth)         // it empties as the ring forgets
                arc(paint, middle, reach, thick, view.left, view.colour, 3);
            foreach (i; 0 .. view.most)
            {
                const newest = i + 1 == view.teeth && driven < drives;
                float deep = i >= view.teeth ? 0.22f : newest ? 0.25f + 0.95f * driven / drives : 0.74f;
                if (full && i < view.teeth)
                    deep = 0.74f + 0.30f * min(1, shut / shuts);
                tooth(paint, middle, reach, i, view.most, deep, i < view.teeth ? view.shape : ToothShape.shard,
                    i >= view.teeth ? mixed(paper, black, 0.55f) : newest ? paper : view.colour, 0);
            }
        }
        if (burst < flies || lost < flies)
        {
            const age = burst < flies ? burst : lost, away = age / flies;
            foreach (i; 0 .. burst < flies ? view.most * 3 : gone)
                tooth(paint, middle, reach * (1 - 0.5f * away), i, burst < flies ? view.most * 3 : view.most, 0.7f * (1 - away), shape, burst < 0.06f ? paper : colour,
                    reach * (burst < flies ? 3.2f : 1.1f) * sqrt(away));
        }
    }
}

/// The sign of a kind by itself, upright. Size is how high it is.
package void shapeOf(ref FlatVertex[] paint, Vec2 middle, float size, ToothShape shape, Vec4 colour)
{
    const corners = outlines[shape];
    enum heart = Vec2(0, 0.45f);
    foreach (grow; [1.22f, 1.0f])
        foreach (n; 0 .. corners.length)
        {
            Vec2 at(Vec2 p) { return middle + Vec2(p.x - heart.x, heart.y - p.y) * (size * grow); }
            triangle(paint, at(heart), at(corners[n]), at(corners[(n + 1) % $]), grow > 1 ? black : colour);
        }
}

/// One tooth that points at the middle of the ring. Out: how far it has flown off.
private void tooth(ref FlatVertex[] paint, Vec2 middle, float reach, float i, size_t of, float deep, ToothShape shape, Vec4 colour, float out_)
{
    const turn = (i / of - 0.25f) * 2 * float(PI);
    const outward = Vec2(cos(turn), sin(turn)), across = Vec2(-outward.y, outward.x);
    const wide = reach * 0.82f * min(1, 0.4f + deep), long_ = reach * deep, root = middle + outward * (reach * 1.06f + out_);
    const corners = outlines[shape];
    enum heart = Vec2(0, 0.36f);
    Vec2 at(Vec2 p, float grow)
    {
        const q = heart + (p - heart) * grow;
        return root + across * (q.x * wide) - outward * (q.y * long_);
    }
    foreach (inked; [true, false])
        foreach (n; 0 .. corners.length)
        {
            const grow = inked ? 1.0f + 0.10f * reach / max(1, min(wide, long_)) * 1.6f : 1;
            const a = at(corners[n], grow), b = at(corners[(n + 1) % corners.length], grow);
            // Lit from one side, so that it stands out of the ring.
            triangle(paint, at(heart, 1), a, b, inked ? black : mixed(colour, n * 2 < corners.length ? paper : black, 0.22f));
        }
}

private void disc(ref FlatVertex[] paint, Vec2 middle, float reach, Vec4 colour)
{
    enum sides = 28;
    foreach (i; 0 .. sides)
        triangle(paint, middle, middle + round(i, sides) * reach, middle + round(i + 1, sides) * reach, colour);
}

private Vec2 round(float i, float sides)
{
    const angle = (i / sides - 0.25f) * 2 * float(PI);
    return Vec2(cos(angle), sin(angle));
}

/// A band with rough edges, as much of it as share says, the same on both sides of its foot. So it goes out from above.
private void arc(ref FlatVertex[] paint, Vec2 middle, float reach, float thick, float share, Vec4 colour, uint seed)
{
    enum sides = 40;
    foreach (i; 0 .. sides)
    {
        const from = 0.5f + (i / float(sides) - 0.5f) * share, to = 0.5f + ((i + 1) / float(sides) - 0.5f) * share;
        float rough(float at) { return 1 + 0.16f * (chance(seed + cast(uint)(at * sides + 0.5f) % sides) - 0.5f); }
        const a = round(from, 1), b = round(to, 1);
        const inner = reach - thick / 2, outer = reach + thick / 2;
        const p = middle + a * (inner / rough(from)), q = middle + a * (outer * rough(from)), r = middle + b * (inner / rough(to)), s = middle + b * (outer * rough(to));
        triangle(paint, p, q, r, colour);
        triangle(paint, r, q, s, colour);
    }
}

/// A tooth of a ring that breaks for good, and since how many seconds it has been out. Below 0 it is still there.
package struct BrokenTooth
{
    ToothShape shape;
    Vec4 colour;
    float out_ = 0;
}

/// The ring goes tooth by tooth, and a piece of the ring with each. With the last one all of it is gone but its light. Moment: a new number is a new drawing.
package void breakRing(ref FlatVertex[] paint, Vec2 middle, float reach, const BrokenTooth[] teeth, uint moment, bool filled = true)
{
    enum float flies = 0.7f, flashes = 0.12f;       // seconds
    size_t whole;
    foreach (ref one; teeth)
        whole += one.out_ < 0;
    const last = teeth[$ - 1].out_, thick = reach * 0.17f;
    if (whole)
    {
        if (filled)
            disc(paint, middle, reach, Vec4(0.05f, 0.03f, 0.08f, 0.8f));
        arc(paint, middle, reach, thick * 1.75f, whole / float(teeth.length), black, 3);
        arc(paint, middle, reach, thick, whole / float(teeth.length), paper, 3);
    }
    else if (last < flies)
    {
        const left = 1 - last / flies;
        star(paint, middle, Vec2(1, 1) * reach * (1.2f + 1.5f * (1 - left)) * min(1, left * 4), 15, moment, mixed(light, Vec4(0.80f, 0.10f, 0.10f, 1), 1 - left));      // from gold to red, never through black
        star(paint, middle, Vec2(1, 1) * reach * 1.6f * left, 11, moment + 7, Vec4(1, 1, 1, 1));
    }
    foreach (i, ref one; teeth)
    {
        if (one.out_ < 0)
        {
            tooth(paint, middle, reach, i, teeth.length, 0.74f, one.shape, one.colour, 0);
            continue;
        }
        const away = one.out_ / flies, turn = (float(i) / teeth.length - 0.25f) * 2 * float(PI);
        if (one.out_ < flashes)
            star(paint, middle + Vec2(cos(turn), sin(turn)) * reach, Vec2(1, 1) * reach * 0.9f, 9, moment + cast(uint) i, Vec4(1, 1, 1, 1));
        foreach (n; -1 .. 2)                // it breaks in three
            if (away < 1)
                tooth(paint, middle, reach * (0.75f - 0.4f * away), i + 0.16f * n * (1 + away), teeth.length, 0.8f * (1 - away), one.shape, one.colour, reach * (2.4f + 0.5f * n) * sqrt(away));
    }
}

/// All rings over the heads in the world.
package struct Rings
{
    private Ring[uint] rings;
    private Eyes eyes;                      /// over whoever is hunted, in the same row over the heads

    void clear()
    {
        eyes = Eyes.init;
        rings = null;
    }

    void show(const RingView[] views, const uint[] hunted, float seconds)
    {
        eyes.show(hunted, seconds);
        Ring[uint] now;
        foreach (ref view; views)
        {
            auto ring = rings.get(view.unit, Ring.init);
            ring.show(view, seconds);
            now[view.unit] = ring;
        }
        rings = now;
    }

    /// Over the point where the name belongs, or beside it, and never out of the top of the picture.
    void draw(ref FlatVertex[] paint, const Mat4 projection, Vec2 window, scope Vec3 delegate(uint unit) nameOf, float least, float unquiet) const
    {
        eyes.draw(paint, projection, window, nameOf);
        enum float above = 1.5f, size = 0.62f;          // ours, yards
        foreach (unit, ref ring; rings)
        {
            const head = nameOf(unit);
            Vec2 seen(float up, out bool visible)
            {
                const p = projection * Vec4(head.x, head.y, head.z + up, 1);
                visible = p.w > 0.2f;
                return Vec2((p.x / p.w + 1) / 2 * window.x, (1 - p.y / p.w) / 2 * window.y);
            }
            bool one, two;
            const low = seen(0, one), high = seen(1, two);
            if (!one || !two)
                continue;
            const yard = max(0.0f, low.y - high.y), reach = clamp(yard * size, window.y * 0.030f, window.y * 0.062f);
            const wished = low.y - max(yard * above, reach * 1.9f), high_ = max(least + reach * 1.7f, wished);
            const beside = min(high_ - wished, reach * 3.4f);       // where there is no room above it leaves the head free
            const place = Vec2(clamp(low.x + beside, reach * 2, window.x - reach * 2), high_);
            if (low.x > -window.x * 0.2f && low.x < window.x * 1.2f)
                ring.draw(paint, place, reach, unquiet);
        }
    }
}

unittest // A blow, a full ring, its break and its end each draw something else, and nothing is drawn of somebody who does not learn
{
    size_t drawn(const Ring ring)
    {
        FlatVertex[] paint;
        ring.draw(paint, Vec2(100, 100), 20, 1);
        foreach (ref corner; paint)
            assert(corner.place.x > 0 && corner.place.x < 200 && corner.place.y > 0 && corner.place.y < 200);
        return paint.length;
    }
    Ring ring;
    assert(!drawn(ring));
    RingView view = {there: true, unit: 2, most: 4};
    ring.show(view, 0.1f);
    const empty = drawn(ring);
    view.teeth = 1;
    view.left = 1;
    ring.show(view, 0.1f);
    const one = drawn(ring);
    view.teeth = 4;
    ring.show(view, 0.1f);
    const full = drawn(ring);
    assert(empty && one > empty && full > one);
    view = RingView(true, 2, 0, 4);
    view.open = 1;
    ring.show(view, 0.1f);
    const flying = drawn(ring);
    ring.show(view, 1);
    assert(flying > drawn(ring));
}

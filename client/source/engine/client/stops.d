/// What a cast wants that only different kinds of attack stop: a place for each kind that is still missing, large on both sides of the ring. The first
/// kind that strikes fills one in its shape and colour. The same kind again bounces off the empty one, grey. Everything here is ours.
module engine.client.stops;

import engine.client.ink;
import engine.client.looks : Looks;
import engine.client.rings : shapeOf;
import engine.client.view.moves : Moves;
import engine.core.math : Vec2, Vec4;
import engine.core.time : Tick, ticksPerSecond;
import engine.game.damage : Hit;
import engine.game.defs : SpellId;
import engine.game.events;
import engine.game.kindstops : stopOf;
import engine.game.lessons : taughtBy;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import engine.scene.flat : FlatVertex;
import engine.uimodel.views : StopPlace, StopView;
import std.algorithm : canFind, min;
import std.math : cos, PI, sin;
import std.sumtype : match;

/// Which kinds have struck each cast. Nobody is told so, but whoever sees the blows can count them by the same rows as the server.
struct Stops
{
    private static struct Told
    {
        SpellId spell;
        SpellId[] kinds;                    /// by what they teach
        SpellId again;                      /// that struck once more
        Tick when;
    }

    private Told[uint] told;                /// by unit

@safe:

    /// Somebody came or left.
    void arrange(const Moves moves)
    {
        Told[uint] kept;
        foreach (unit, one; told)
            if (const now = moves.now(UnitId(unit)))
                kept[now.value] = one;
        told = kept;
    }

    void heard(const World world, const GameEvent[] events)
    {
        foreach (ref event; events)
            event.match!(
                (const CastStarted e) {
                    if (stopOf(world, e.spell))
                        told[e.caster.value] = Told(e.spell);
                },
                (const CastStopped e) { over(e.caster, e.spell); },
                (const CastLaunched e) { over(e.caster, e.spell); },
                (const SpellLanded e) {
                    if (e.outcome.landed)
                        count(world, Hit(e.caster, e.target, e.spell));
                },
                (const Damaged e) {
                    if (e.periodic && e.outcome.landed)
                    {
                        Hit hit = {source: e.source, target: e.target, spell: e.spell, periodic: true};
                        count(world, hit);
                    }
                },
                (const _) {},
            );
    }

    /// What strikes from the ground meanwhile, or answers for its ring, is another spell.
    private void over(UnitId caster, SpellId spell)
    {
        if (auto one = caster.value in told)
            if (one.spell == spell)
                *one = Told.init;
    }

    private void count(const World world, const Hit hit)
    {
        auto one = hit.target.value in told;
        const kind = one ? taughtBy(world, hit) : SpellId.init;
        if (!kind)
            return;
        if (!one.kinds.canFind(kind))
        {
            one.kinds ~= kind;
            return;
        }
        one.again = kind;
        one.when = world.now;
    }

    StopView viewOf(const World world, const ref Unit unit, const Looks looks) const
    {
        StopView view;
        const row = stopOf(world, unit.cast_.spell);
        if (!row)
            return view;
        StopPlace placeOf(SpellId taught)
        {
            foreach (ref kind; world.rules.tables.lessonKinds)
                if (kind.learnt == taught)
                    foreach (ref look; looks.kinds)
                        if (look.kind == kind.id)
                            return StopPlace(look.shape, looks.colours[look.colour.value - 1].value);
            return StopPlace.init;
        }
        view.most = row.kinds;
        if (const one = unit.id.value in told)
            if (one.spell == unit.cast_.spell)
            {
                foreach (kind; one.kinds[0 .. min($, row.kinds)])
                    view.struck ~= placeOf(kind);
                if (one.again)
                {
                    view.again = placeOf(one.again);
                    view.sinceAgain = (world.now - one.when).count / float(ticksPerSecond);
                }
            }
        return view;
    }
}

/// The places on both sides of the middle, which is left free for the ring. Reach is the radius of the ring.
void drawStops(ref FlatVertex[] paint, const StopView view, Vec2 middle, float reach, float clock)
{
    enum float falls = 0.6f;                /// seconds
    const size = reach * 1.15f;
    foreach (i; 0 .. view.most)
    {
        const place = middle + Vec2((i % 2 ? 1 : -1) * (i / 2 + 1) * reach * 2.9f, 0);
        if (i < view.struck.length)
        {
            star(paint, place, Vec2(1, 1) * size * 1.65f, 12, 5, black);
            star(paint, place, Vec2(1, 1) * size * 1.50f, 12, 5, view.struck[i].colour);
            circle(paint, place, 0, size * 1.02f, black);
            shapeOf(paint, place, size * 1.5f, view.struck[i].shape, view.struck[i].colour);
            continue;
        }
        const beat = 0.5f + 0.5f * sin(clock * 7);
        circle(paint, place, 0, size * 1.12f, black);
        circle(paint, place, 0, size * 0.86f, Vec4(0.16f, 0.14f, 0.20f, 1));
        circle(paint, place, size * 0.86f, size * (1.02f + 0.10f * beat), paper, true);
        if (i == view.struck.length && view.again.colour.w && view.sinceAgain < falls)
        {
            const gone = view.sinceAgain / falls, side = i % 2 ? 1 : -1;
            const at = place + Vec2(side * reach * 1.6f * gone, reach * (3.4f * gone * gone - 1.4f * gone));
            shapeOf(paint, at, size * 1.3f * (1 - 0.4f * gone), view.again.shape, mixed(paper, black, 0.55f));
            stroke(paint, place - Vec2(1, 1) * size * 0.7f, place + Vec2(1, 1) * size * 0.7f, size * 0.24f, paper);
            stroke(paint, place + Vec2(-1, 1) * size * 0.7f, place + Vec2(1, -1) * size * 0.7f, size * 0.24f, paper);
        }
    }
}

private void circle(ref FlatVertex[] paint, Vec2 middle, float inner, float outer, Vec4 colour, bool broken = false)
{
    enum sides = 36;
    Vec2 at(size_t i, float far) { return middle + Vec2(cos(2 * PI * i / sides), sin(2 * PI * i / sides)) * far; }
    foreach (i; 0 .. sides)
    {
        if (broken && i % 6 >= 4)
            continue;
        triangle(paint, at(i, inner), at(i, outer), at(i + 1, outer), colour);
        if (inner)
            triangle(paint, at(i, inner), at(i + 1, outer), at(i + 1, inner), colour);
    }
}

unittest // Two places, one filled, and a blow of the same kind that falls off the other for 0.6 s
{
    size_t drawn(const StopView view)
    {
        FlatVertex[] paint;
        drawStops(paint, view, Vec2(200, 200), 20, 0);
        foreach (ref corner; paint)
            assert(corner.place.x > 60 && corner.place.x < 340 && corner.place.y > 100 && corner.place.y < 300);
        return paint.length;
    }
    StopView view;
    assert(!drawn(view));
    view.most = 2;
    const empty = drawn(view);
    view.struck = [StopPlace(cast(typeof(StopPlace.shape)) 0, Vec4(1, 0, 0, 1))];
    const one = drawn(view);
    view.again = view.struck[0];
    view.sinceAgain = 0.3f;
    assert(empty && one != empty && drawn(view) > one);
    view.sinceAgain = 1;
    assert(drawn(view) == one);
}

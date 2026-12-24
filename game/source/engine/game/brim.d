/// Ours. A ring that is full and that nobody breaks: whoever learns strikes back with what it has learnt, and begins again.
module engine.game.brim;

import engine.core.time : fromMs, Tick;
import engine.game.auras : applyAura, removeAura;
import engine.game.creaturedefs;
import engine.game.defs;
import engine.game.events : AuraEnd, CastLaunched;
import engine.game.lessons : isFull, learntBy, lessonOf;
import engine.game.space : distance, mayAttack;
import engine.game.unit;
import engine.game.world : World;
import engine.game.zones : layDown;

@safe:

/// The last tooth has just come, from this one.
package void fill(World world, ref Unit unit, const ref LessonDef row, UnitId by)
{
    if (!row.brimMs)
        return;
    unit.taughtBy = by;
    unit.brims = world.now + fromMs(row.brimMs);
}

/// Another blow of the same kind on a full ring: it is remembered for longer, and gets no tooth more.
package void hold(World world, ref Unit unit, SpellId learnt)
{
    AuraEffect[] effects;
    foreach (ref effect; world.rules.effectsOf(learnt))
        effects ~= AuraEffect(effect.id, effect.min);
    applyAura(world, unit.id, unit, world.rules.spell(learnt), effects, 0, 0);
}

/// In every step. When the time is up the ring goes, and what lies in it comes down on whoever taught it last.
package void updateBrim(World world, ref Unit unit)
{
    if (!unit.brims.number)
        return;
    const row = lessonOf(world, unit);
    const knows = learntBy(world, unit);
    const full = row && unit.alive && isFull(world, *row, knows);
    if (full && world.now < unit.brims)
        return;
    unit.brims = Tick.init;
    if (!full)
        return;                 // it was broken
    SpellId answer;
    foreach (ref kind; world.rules.tables.lessonKinds)
        if (kind.learnt == knows.spell)
            answer = kind.taught;
    const whom = answersTo(world, unit);
    removeAura(world, unit, knows.id, AuraEnd.removed);
    if (!whom)
        return;
    layDown(world, unit, answer, whom, unit.powers);
    world.emit(CastLaunched(unit.id, answer, whom));
}

/// Whoever is dead or gone teaches nothing any more: then it is the nearest.
private UnitId answersTo(const World world, const ref Unit unit)
{
    if (world.exists(unit.taughtBy) && mayAttack(unit, world.unit(unit.taughtBy)))
        return unit.taughtBy;
    UnitId near;
    float gap = float.infinity;
    foreach (ref other; world.units)
        if (mayAttack(unit, other) && distance(unit, other) < gap)
        {
            near = other.id;
            gap = distance(unit, other);
        }
    return near;
}

/// What the loader cannot see in the rows of whoever learns, because each row alone is fine.
package void checkLearning(Rules)(const Rules rules)
{
    import engine.game.rules : RulesException;
    import std.algorithm : all, any, canFind, count;
    import std.conv : text;

    void require(bool condition, lazy string message)
    {
        if (!condition)
            throw new RulesException(message);
    }
    foreach (ref row; rules.tables.lessons)
    {
        require(rules.tables.lessonKinds.all!((ref const kind) => row.teeth <= rules.spell(kind.learnt).maxStacks), text("lesson ", row.id, " has more teeth than the aura of a kind has stacks"));
        if (!row.brimMs)
            continue;
        require(rules.tables.lessonKinds.all!((ref const kind) => row.brimMs < rules.spell(kind.learnt).durationMs), text("lesson ", row.id, ": a full ring is remembered for longer than it waits"));
        foreach (ref kind; rules.tables.lessonKinds)
            require(kind.taught && rules.zonesOf(kind.taught).any!(z => z.start == ZoneStart.launched && z.place == ZonePlace.target && z.endSpell),
                text("lesson ", row.id, " strikes back, and kind ", kind.id.value, " has no place that goes off under somebody"));
    }
    foreach (ref row; rules.tables.spellStops)
        require(rules.spell(row.spell).castMs && row.kinds && row.kinds <= rules.tables.lessonKinds.length
            && rules.tables.spellStops.count!((ref const other) => other.spell == row.spell) == 1,
            text("spell_stops of spell ", row.spell.value, " needs a cast, and a number of kinds that there are"));
    foreach (ref row; rules.tables.zones)
        require(!row.turned || row.shape == ZoneShape.line && row.start == ZoneStart.launched && row.place != ZonePlace.path, text("spell_zones of spell ", row.spell.value, ": only lines that lie through a place are turned"));
}

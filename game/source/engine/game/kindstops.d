/// Ours. A cast that goes on through every stun and silence that its unit shakes off, but not through enough different kinds of attack.
module engine.game.kindstops;

import engine.game.cast_ : stopCast;
import engine.game.creaturedefs : SpellStopDef;
import engine.game.damage : Hit;
import engine.game.defs;
import engine.game.lessons : taughtBy;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : canFind;

@safe:

/// Null for a cast that no kind of attack stops.
const(SpellStopDef)* stopOf(const World world, SpellId spell)
{
    if (spell)
        foreach (i, ref row; world.rules.tables.spellStops)
            if (row.spell == spell)
                return &world.rules.tables.spellStops[i];
    return null;
}

/// After this blow has done its damage. Kinds are those that a ring learns, so what teaches nothing stops nothing.
void strike(World world, ref Unit unit, const ref Hit hit)
{
    const row = stopOf(world, unit.cast_.spell);
    if (!row)
        return;
    const kind = taughtBy(world, hit);
    if (!kind || unit.cast_.struck.canFind(kind))
        return;
    unit.cast_.struck ~= kind;
    if (unit.cast_.struck.length >= row.kinds)
        stopCast(world, unit, hit.source);
}

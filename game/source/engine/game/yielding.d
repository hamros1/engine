/// Fights that nobody dies of, after WoW's duel: whoever would fall kneels at 1 health and is out, and so is whoever gives up or stays too far from the middle.
module engine.game.yielding;

import engine.core.math : length;
import engine.core.time : fromMs, Tick;
import engine.game.damage : fall;
import engine.game.defs : MatchBorderDef, Yielded;
import engine.game.rounds : isBreak, modeOf;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;

@safe:

/// Says so by their player. Only where one yields: everywhere else one fights to the end.
struct GiveUp {}

package void giveUp(World world, ref Unit unit)
{
    if (!unit.alive || !modeOf(world).yields)
        return;
    unit.yielded = Yielded.gaveUp;
    fall(world, unit, UnitId.init);
}

/// The border of what is fought here, or an empty row.
MatchBorderDef borderOf(const World world)
{
    foreach (ref row; world.rules.tables.matchBorders)
        if (row.mode == world.mode)
            return row;
    return MatchBorderDef.init;
}

/// After everybody has moved, however they came there. WoW counts from the flag to the body's edge, we to its middle.
package void watchBorder(World world, ref Unit unit)
{
    const border = borderOf(world);
    if (!border.id || !unit.alive || isBreak(world))
        return;
    const away = length(unit.body_.position - world.middle);
    if (!unit.awayUntil.number)
    {
        if (away > border.leaveYards)
            unit.awayUntil = world.now + fromMs(border.awayMs);
    }
    else if (away <= border.returnYards)
        unit.awayUntil = Tick.init;
    else if (world.now >= unit.awayUntil)
    {
        unit.yielded = Yielded.fled;
        fall(world, unit, UnitId.init);
    }
}

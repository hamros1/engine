/// Coming back to life in groups, after the waves that Overwatch's developers describe (audit 22). The first of a side who falls starts a group, and nobody
/// waits longer because others fall later.
module engine.game.respawning;

import engine.core.time : fromMs, Tick;
import engine.game.presence : renew;
import engine.game.rounds : modeOf;
import engine.game.world : World;

@safe:

/// The latest group of one side.
struct Wave
{
    Tick closes;            /// the last step in which one can join it
    Tick returns;
}

/// Whoever has fallen and waits for nothing yet, at the end of a step.
package void callUp(World world)
{
    const mode = modeOf(world);
    if (!mode.waveMs)
        return;
    foreach (ref unit; world.units)
    {
        if (unit.alive || unit.gone || unit.returnsAt.number)
            continue;
        if (world.waves.length <= unit.side)
            world.waves.length = unit.side + 1;
        auto wave = &world.waves[unit.side];
        if (!wave.returns.number || world.now > wave.closes)
            *wave = Wave(world.now + fromMs(mode.joinMs), world.now + fromMs(mode.waveMs));
        unit.returnsAt = wave.returns;
    }
}

/// First in a step: those whose time has come stand where they began, as whom they have chosen to be.
package void comeBack(World world)
{
    foreach (ref unit; world.units)
        if (!unit.alive && !unit.gone && unit.returnsAt.number && unit.returnsAt <= world.now)
        {
            renew(world, unit, unit.start);
            world.returned ~= unit.id;
        }
}

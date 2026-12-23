/// Ours. What health somebody had a moment ago, for what turns it back.
module engine.game.past;

import engine.core.time : fromMs;
import engine.game.unit : Unit;
import engine.game.world : World;
import std.algorithm : max, min;

@safe:

enum uint pastEveryMs = 250;
enum uint longestPastMs = pastEveryMs * (Unit.past.length - 1);

/// At the end of a step.
void remember(World world, ref Unit unit)
{
    if (!unit.alive)
    {
        unit.pasts = 0;
        return;
    }
    if (unit.pasts && world.now.number % fromMs(pastEveryMs).count)
        return;
    foreach_reverse (i; 1 .. unit.past.length)
        unit.past[i] = unit.past[i - 1];
    unit.past[0] = unit.health;
    unit.pasts = cast(ubyte) min(unit.pasts + 1, unit.past.length);
}

/// So much health comes back to whoever had more then. Whoever has lived for less time has the health they began with.
int lostSince(const ref Unit unit, uint ms) pure nothrow @nogc
{
    return unit.pasts ? max(0, unit.past[min(ms / pastEveryMs, unit.pasts - 1)] - unit.health) : 0;
}

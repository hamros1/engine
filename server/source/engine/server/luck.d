/// What a player is told of their own count of luck, as often as it changes. Nobody else hears of it.
module engine.server.luck;

import engine.game.unit : Tally, Unit;
import engine.protocol : Counted, LuckCount, mostCounts;
import std.algorithm : map, min;
import std.array : array;

package struct LuckNews
{
    private Tally[] told;

    /// Is there something new? Then this is all that counts.
    bool changes(uint tick, const ref Unit unit, out LuckCount news) @safe
    {
        if (unit.tallies == told)
            return false;
        told = unit.tallies.dup;
        news = LuckCount(tick, told[0 .. min($, mostCounts)].map!(one => Counted(one.trigger.value, cast(ushort) min(one.count, ushort.max), cast(ushort) min(one.latest, ushort.max))).array);
        return true;
    }
}

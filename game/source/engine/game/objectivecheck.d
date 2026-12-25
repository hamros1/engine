/// What the loader cannot see in the rows of places to hold and of coming back to life.
module engine.game.objectivecheck;

import engine.game.defs;
import engine.game.rules : Rules, RulesException;
import std.algorithm : count, filter;
import std.conv : text;

package void checkObjectives(const Rules rules) @safe
{
    void require(bool condition, lazy string message)
    {
        if (!condition)
            throw new RulesException(message);
    }

    foreach (ref mode; rules.tables.matchModes)
    {
        const places = rules.tables.matchObjectives.count!((ref const row) => row.mode == mode.id);
        require(mode.ends == MatchEnd.hold ? places == 1 : !places,
            text("match mode ", mode.id.value, ": exactly one place is held where that wins, and none elsewhere"));
        require(mode.waveMs ? mode.ends == MatchEnd.hold && mode.joinMs < mode.waveMs && mode.waveMs <= ushort.max : !mode.joinMs,
            text("match mode ", mode.id.value, ": one comes back only where a place is held, in less than 66 s, and nobody joins a group that has gone"));
    }
    foreach (ref row; rules.tables.matchObjectives)
        require(row.place.length && row.radius > 0 && row.fastMs && row.fastMs <= row.takeMs && row.holdMs && row.mostMore
            && (row.mostMore > 1 || row.fastMs == row.takeMs),
            text("match_objectives ", row.id, " needs a place, a radius and times, and is not slower with more people"));
}

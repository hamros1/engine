/// A place that sides fight over: who is there, whose it is, and for how long each side has held it. TrinityCore's OutdoorPvP.cpp moves the bar by the
/// difference in people, with a highest speed. Times and what wins are ours.
module engine.game.holding;

import engine.core.math : length, Vec3;
import engine.core.time : fromMs;
import engine.game.auras : hasAura;
import engine.game.defs : AuraKind, MatchObjectiveDef;
import engine.game.rounds : isBreak;
import engine.game.unit : Unit;
import engine.game.world : World;
import std.algorithm : max, min;

@safe:

/// No side.
enum ubyte nobody = 255;

struct Holding
{
    Vec3 at;                    /// its middle. Set before the first step
    ubyte holder = nobody;      /// whose it is
    ubyte taker = nobody;       /// whose the bar is. The holder's until it is empty
    long bar;                   /// how much of it, see fullBar
    long[] held;                /// steps, by side, in this round

    /// For the next round.
    package void clear()
    {
        this = Holding(at);
    }
}

/// The row of what is held here, or null.
const(MatchObjectiveDef)* objectiveOf(const World world)
{
    foreach (i, ref row; world.rules.tables.matchObjectives)
        if (row.mode == world.mode)
            return &world.rules.tables.matchObjectives[i];
    return null;
}

/// Does this one count for the place?
bool isThere(const World world, const ref MatchObjectiveDef row, const ref Unit unit)
{
    return unit.alive && !unit.gone && length(unit.body_.position - world.holding.at) <= row.radius && !hasAura(world, unit, AuraKind.stealth);
}

/// A bar in parts so small that every speed is a whole number of them: takeMs at one more, fastMs at mostMore, and evenly between.
long fullBar(const ref MatchObjectiveDef row)
{
    return fromMs(row.takeMs).count * fromMs(row.fastMs).count * steps(row);
}

private long speed(const ref MatchObjectiveDef row, long more)
{
    const slow = fromMs(row.takeMs).count, fast = fromMs(row.fastMs).count;
    return fast * steps(row) + (min(more, row.mostMore) - 1) * (slow - fast);
}

private long steps(const ref MatchObjectiveDef row)
{
    return max(1, row.mostMore - 1);
}

/// How much of what wins the round this side has, in percent and rounded down. 99 while it only waits for the enemies to be gone.
ubyte percentOf(const World world, ubyte side)
{
    const row = objectiveOf(world);
    return row && side < world.holding.held.length ? cast(ubyte)(world.holding.held[side] * 100 / fromMs(row.holdMs).count) : 0;
}

/// Once in a step, after whoever fell in it. Gives the side that has held it for long enough, or nobody.
package ubyte hold(World world, const ref MatchObjectiveDef row)
{
    uint[] there;
    foreach (ref unit; world.units)
        if (isThere(world, row, unit))
        {
            if (there.length <= unit.side)
                there.length = unit.side + 1;
            there[unit.side]++;
        }
    auto place = &world.holding;
    // first what the holder has earned, and then whose it is from now on
    if (place.holder != nobody)
    {
        if (place.held.length <= place.holder)
            place.held.length = place.holder + 1;
        const enough = fromMs(row.holdMs).count;
        bool contested;
        foreach (side, number; there)
            contested |= number && side != place.holder;
        place.held[place.holder] = min(place.held[place.holder] + 1, contested ? enough - 1 : enough);
        if (place.held[place.holder] == enough)
            return place.holder;
    }
    uint most, second;
    ubyte strongest = nobody;
    foreach (side, number; there)
        if (number > most)
        {
            second = most;
            most = number;
            strongest = cast(ubyte) side;
        }
        else
            second = max(second, number);
    if (most == second)
        return nobody;                      // as many, or nobody at all
    const moves = speed(row, most - second), full = fullBar(row);
    if (place.taker == strongest || !place.bar)
    {
        place.taker = strongest;
        place.bar = min(full, place.bar + moves);
        if (place.bar == full)
            place.holder = strongest;
        return nobody;
    }
    place.bar = max(0, place.bar - moves);
    if (!place.bar)
        place.holder = nobody;
    return nobody;
}

/// Whoever has won most rounds, and of those with as many whoever has held the place for longer in this one. Nobody if two are equal in both.
ubyte[] ahead(const World world)
{
    const won = world.rounds.won, held = isBreak(world) ? null : world.holding.held;
    ubyte[] first;
    long rounds, longest = 1;
    foreach (side; 0 .. max(won.length, held.length))
    {
        const wins = side < won.length ? won[side] : 0, time = side < held.length ? held[side] : 0;
        if (wins > rounds || wins == rounds && time > longest || !first.length && (wins || time))
        {
            first = [cast(ubyte) side];
            rounds = wins;
            longest = time;
        }
        else if (wins == rounds && time == longest)
            first ~= cast(ubyte) side;
    }
    return first.length == 1 ? first : null;
}

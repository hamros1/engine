/// How good somebody is, as a number that is worked out from whom they beat. This is the Glicko system: Mark E. Glickman, "The Glicko system", step 2.
/// A pure function: it knows no database and no area.
module engine.server.characters.rating;

import engine.core.table : Key, Table;

/// One row. In data/server.
@Table("rating_rules") struct RatingRulesDef
{
    @Key uint id;
    uint start;                     /// the rating of whoever has never played for one
    uint startDeviation;            /// and how uncertain that is
    uint leastDeviation;            /// it never becomes more certain than this
    uint window;                    /// so far apart may those be who have just begun to look
    uint widenPerSecond;            /// and for each second that the oldest of them has waited so much more
    uint anyAfterMs;                /// then it may be anybody
}

struct RatingTables
{
    RatingRulesDef[] ratingRules;
}

/// Deviation: how uncertain the rating is. Two times that to each side holds the truth 95 times of 100.
struct Strength
{
    double rating = 0, deviation = 0;
}

/// What is kept of one person at one size of match. Nobody has it before their first rated match that somebody won.
struct Rating
{
    ubyte size;                     /// people on a side
    Strength now;
    double before = 0;              /// the rating before the match that this news is about, or the same as now
    uint played, won;               /// rated matches that somebody won
}

/// Somebody who was met, and how it went: 1 won, 0 lost.
struct Met
{
    Strength them;
    double score = 0;
}

/// After these games. The paper's formulas for r', RD', d², g and E.
Strength after(const Strength own, const Met[] met, double leastDeviation) pure nothrow @nogc @safe
{
    import std.algorithm : max;
    import std.math : LN10, PI, pow, sqrt;

    enum double q = double(LN10) / 400;
    double information = 0, surprise = 0;       // 1/d², and the sum of g (s - E)
    foreach (ref one; met)
    {
        const g = 1 / sqrt(1 + 3 * q * q * one.them.deviation * one.them.deviation / (double(PI) * PI));
        const expected = 1 / (1 + pow(10.0, -g * (own.rating - one.them.rating) / 400));
        information += q * q * g * g * expected * (1 - expected);
        surprise += g * (one.score - expected);
    }
    const certainty = 1 / (own.deviation * own.deviation) + information;
    return Strength(own.rating + q / certainty * surprise, max(sqrt(1 / certainty), leastDeviation));
}

/// Everybody after a match that this side won, in the same order. The paper is about two players. That each side counts as one player with the average of its
/// rating and of its deviation is ours. Whoever lost has met only the winner: how two who lost compare nobody knows.
Strength[] afterMatch(const Strength[] before, const ubyte[] sides, ubyte winner, double leastDeviation) pure @safe
in (before.length == sides.length)
{
    import std.algorithm : canFind;

    Strength[] averages;
    ubyte[] those;                              // the sides, each once
    foreach (side; sides)
        if (!those.canFind(side))
        {
            Strength sum;
            size_t count;
            foreach (i, ref one; before)
                if (sides[i] == side)
                {
                    sum.rating += one.rating;
                    sum.deviation += one.deviation;
                    count++;
                }
            those ~= side;
            averages ~= Strength(sum.rating / count, sum.deviation / count);
        }
    if (!those.canFind(winner))
        return before.dup;                      // nobody won
    Strength[] result;
    foreach (i, ref one; before)
    {
        Met[] met;
        foreach (j, other; those)
            if (other != sides[i] && (sides[i] == winner || other == winner))
                met ~= Met(averages[j], sides[i] == winner ? 1 : 0);
        result ~= after(one, met, leastDeviation);
    }
    return result;
}

version (unittest) private bool isNear(double a, double b, double within = 0.05) pure nothrow @nogc @safe
{
    return a - b < within && b - a < within;
}

@safe unittest // The example of the paper: 1500 with 200 beats 1400 with 30 and loses to 1550 with 100 and 1700 with 300. It gives 1464 and 151.4
{
    const now = after(Strength(1500, 200), [Met(Strength(1400, 30), 1), Met(Strength(1550, 100), 0), Met(Strength(1700, 300), 0)], 0);
    assert(isNear(now.rating, 1464, 0.5) && isNear(now.deviation, 151.4));
}

@safe unittest // Two new ones: g(350) = 0.6690 and E = 1/2, so 1/d² = q² 0.4476 / 4 = 3.708e-6. q / (1/350² + 1/d²) = 484.9, times 0.6690 / 2 = 162.2
{
    const now = afterMatch([Strength(1500, 350), Strength(1500, 350)], [0, 1], 0, 75);
    assert(isNear(now[0].rating, 1662.2) && isNear(now[1].rating, 1337.8));
    assert(isNear(now[0].deviation, 290.2) && isNear(now[1].deviation, 290.2));
    assert(afterMatch([Strength(1500, 350), Strength(1600, 80)], [0, 1], 255, 75) == [Strength(1500, 350), Strength(1600, 80)]);     // nobody won
}

@safe unittest // Two settled equals: g(75) = 0.9728, 1/d² = 7.84e-6, and q / (1/75² + 1/d²) = 31.0, times 0.9728 / 2 = 15.1. They get no more certain
{
    const now = afterMatch([Strength(1800, 75), Strength(1800, 75)], [1, 0], 1, 75);
    assert(isNear(now[0].rating, 1815.1) && isNear(now[1].rating, 1784.9) && now[0].deviation == 75 && now[1].deviation == 75);
}

@safe unittest // Two against two: each meets the average of the others, 1500 and 350, whoever stands beside them. The new one at 1500 wins 162.2 as above
{
    const Strength[] before = [Strength(1500, 350), Strength(1600, 300), Strength(1900, 75), Strength(1400, 400)];
    const now = afterMatch(before, [0, 1, 0, 1], 0, 75);
    assert(now[0] == after(before[0], [Met(Strength(1500, 350), 1)], 75) && isNear(now[0].rating, 1662.2));
    assert(now[1] == after(before[1], [Met(Strength(1700, 212.5), 0)], 75) && now[1].rating < 1600);
    assert(now[2].rating > 1900 && now[2].rating < now[0].rating + 1900 - 1500);        // more certain, and expected to win: it moves less
}

@safe unittest // Of three sides the two that lost have met the winner only
{
    const Strength[] before = [Strength(1500, 100), Strength(1500, 100), Strength(1500, 100)];
    const now = afterMatch(before, [0, 1, 2], 2, 75);
    assert(now[0] == now[1] && now[0] == after(before[0], [Met(before[2], 0)], 75) && now[2].rating > 1500);
}

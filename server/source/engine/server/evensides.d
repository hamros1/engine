/// Who meets whom for a rating: whole tickets on sides that are about as strong as each other. The longer the oldest has waited, the further one looks.
module engine.server.evensides;

import engine.server.characters.rating : RatingRulesDef;
import std.algorithm : canFind, filter, map, max, min, sort, sum, SwapStrategy;
import std.array : array;
import std.math : abs;
import std.range : iota, take;

/// People who stay together, as the search sees them.
package struct Looking
{
    size_t people;
    double rating = 0;              /// their average
    double since = 0;
}

/// The sides as places in the list, which begins with the oldest. Null when nobody can begin. Nobody is divided.
package size_t[][] evenSides(const Looking[] all, size_t perSide, size_t sides, const RatingRulesDef rules, double now) @safe
{
    foreach (oldest, ref one; all)
    {
        const waited = now - one.since, isOpen = waited * 1000 >= rules.anyAfterMs;
        const window = rules.window + rules.widenPerSecond * waited;
        double away(size_t i) { return abs(all[i].rating - one.rating); }
        // Only so many of each size can be of use, and the nearest are best
        size_t[] use;
        foreach (size; 1 .. perSide + 1)
            use ~= iota(oldest, all.length).filter!(i => all[i].people == size && (isOpen || away(i) <= window)).array
                .sort!((a, b) => away(a) < away(b), SwapStrategy.stable).take(perSide / size * sides).array;
        if (use.map!(i => all[i].people).sum < perSide * sides)
            continue;
        use.sort();
        if (auto found = nearest(all, use, perSide, sides, isOpen ? double.infinity : window))
            return found;
    }
    return null;
}

/// All ways to fill the sides from these with the first of them among them, and of those the one with the smallest difference between the averages. Null when that is more than most.
private size_t[][] nearest(const Looking[] all, const size_t[] use, size_t perSide, size_t sides, double most) @safe
in (use.length <= 32)
{
    static struct Side
    {
        uint who;                   /// bits: places in use
        double average = 0;
    }

    Side[] full;
    void fill(size_t next, uint who, size_t people, double strength)
    {
        if (people == perSide)
            full ~= Side(who, strength / perSide);
        else if (next < use.length && people < perSide)
        {
            const one = &all[use[next]];
            fill(next + 1, who | 1u << next, people + one.people, strength + one.rating * one.people);
            fill(next + 1, who, people, strength);
        }
    }
    fill(0, 0, 0, 0);

    auto chosen = new uint[](sides), best = new uint[](sides);
    double least = double.infinity;
    void choose(size_t side, size_t from, uint taken, double lowest, double highest)
    {
        if (highest - lowest >= least || highest - lowest > most)
            return;
        if (side == sides)
        {
            least = highest - lowest;
            best[] = chosen[];
            return;
        }
        foreach (i; from .. full.length)
            if (!(full[i].who & taken) && (side || full[i].who & 1))
            {
                chosen[side] = full[i].who;
                choose(side + 1, i + 1, taken | full[i].who, min(lowest, full[i].average), max(highest, full[i].average));
            }
    }
    choose(0, 0, 0, double.infinity, -double.infinity);
    if (least == double.infinity)
        return null;
    return best.map!(who => use.length.iota.filter!(i => who & 1u << i).map!(i => size_t(use[i])).array).array;
}

version (unittest)
{
    private enum RatingRulesDef rules = {start: 1500, startDeviation: 350, leastDeviation: 75, window: 150, widenPerSecond: 10, anyAfterMs: 60_000};
}

@safe unittest // 1500 and 1700 meet when the older has waited for 5 s: 150 + 5 * 10. 500 apart after 35 s, and 900 after 60 s though the window is only 750 then
{
    size_t[][] at(double other, double seconds) { return evenSides([Looking(1, 1500, 100), Looking(1, other, 100 + seconds / 2)], 1, 2, rules, 100 + seconds); }
    assert(!at(1700, 4.9).length && at(1700, 5) == [[0], [1]]);
    assert(!at(1000, 34.9).length && at(1000, 35).length && !at(2400, 59.9).length && at(2400, 60).length);
}

@safe unittest // The nearest rather than the oldest, and whoever finds nobody does not hold up those behind
{
    assert(evenSides([Looking(1, 1500), Looking(1, 1640), Looking(1, 1510)], 1, 2, rules, 0) == [[0], [2]]);
    assert(evenSides([Looking(1, 2500), Looking(1, 1640), Looking(1, 1510)], 1, 2, rules, 0) == [[1], [2]]);
}

@safe unittest // Four alone: 1600 and 1500 against 1560 and 1540 are 1550 each. With a pair of 1570 the others are 1560 and 1540, 20 lower, and not 1500
{
    assert(evenSides([Looking(1, 1600), Looking(1, 1560), Looking(1, 1540), Looking(1, 1500)], 2, 2, rules, 0) == [[0, 3], [1, 2]]);
    assert(evenSides([Looking(2, 1570), Looking(1, 1500), Looking(1, 1560), Looking(1, 1540)], 2, 2, rules, 0) == [[0], [2, 3]]);
    assert(!evenSides([Looking(2, 1500), Looking(1, 1500)], 2, 2, rules, 0).length);
}

@safe unittest // Each party is near the oldest, and the sides are not near each other. 1500 with a pair of 1650 is 1600 against three of 1350: 250 apart, so after 10 s
{
    size_t[][] three(double waited) { return evenSides([Looking(1, 1500), Looking(2, 1650), Looking(3, 1350)], 3, 2, rules, waited); }
    assert(!three(0).length && !three(9.9).length && three(10) == [[0, 1], [2]]);
    // five on a side: 1500 with four of 1650 is 1620 against 1350, and 270 apart takes 12 s
    size_t[][] five(double waited) { return evenSides([Looking(1, 1500), Looking(4, 1650), Looking(3, 1350), Looking(2, 1350)], 5, 2, rules, waited); }
    assert(!five(0).length && !five(11.9).length && five(12) == [[0, 1], [2, 3]]);
    // 900 apart is anybody's match after 60 s
    size_t[][] far(double waited) { return evenSides([Looking(3, 1500), Looking(3, 2400)], 3, 2, rules, waited); }
    assert(!far(59.9).length && far(60).length);
}

@safe unittest // Two sides of five out of parties of four, three and two and some alone. 500 parties of four that nobody can complete are answered at once
{
    const sides = evenSides([Looking(4, 1500), Looking(3, 1500), Looking(2, 1500), Looking(1, 1500)], 5, 2, rules, 0);
    assert(sides == [[0, 3], [1, 2]]);
    Looking[] many;
    foreach (i; 0 .. 500)
        many ~= Looking(4, 1500 + i);
    assert(!evenSides(many, 5, 2, rules, 100).length);
}

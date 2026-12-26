/// Whom the small frames show: everybody in sight on one's own side and on the other.
module engine.client.partyframes;

import engine.game.space : canSee;
import engine.game.unit : place, Unit;
import engine.game.world : World;
import engine.uimodel.views : ScreenView, UnitView;

/// The view of each unit, made once in a picture however often it is asked for, and always in the same memory.
package struct Once
{
    private UnitView[] seen;            /// by the place of the unit

    void begin(size_t units) @safe
    {
        seen.length = units + 1;
        foreach (ref one; seen)
            one.there = false;
    }

    UnitView of(const ref Unit unit, scope UnitView delegate(const ref Unit unit) @safe viewOf) @safe
    {
        auto known = &seen[unit.id.place];
        if (!known.there)
            *known = viewOf(unit);
        return *known;
    }
}

/// Whom a computer plays has no name, and is called by what it plays.
package void callByName(ref ScreenView screen, const string[] names) @safe
{
    void call(T)(ref T one)
    {
        if (names[one.unit - 1].length)
            one.name = names[one.unit - 1];
    }
    static foreach (one; ["player", "target", "focus"])
        if (__traits(getMember, screen, one).there)
            call(__traits(getMember, screen, one));
    static foreach (list; ["friends", "enemies", "plates"])
        foreach (ref one; __traits(getMember, screen, list))
            call(one);
}

package void listSides(const World world, const ref Unit own, ref UnitView[] friends, ref UnitView[] enemies,
    scope UnitView delegate(const ref Unit unit) @safe viewOf) @safe
{
    size_t against, beside;
    foreach (ref other; world.units)
        if (!other.apart)
            (other.side == own.side ? beside : against)++;
    if (!world.mode)
        return;
    friends.reserve(beside);
    if (against > 1)            // for one alone the target's frame is enough
        enemies.reserve(against);
    foreach (ref other; world.units)
        if (!other.apart && other.id != own.id && canSee(world, own, other))
        {
            auto view = viewOf(other);           // also of one alone: how long its cooldowns are is known from when they are first seen
            if (other.side == own.side)
                friends ~= view;
            else if (against > 1)
                enemies ~= view;
        }
}

/// Whom the small frames show: everybody in sight on one's own side and on the other.
module engine.client.partyframes;

import engine.game.space : canSee;
import engine.game.unit : place, Unit;
import engine.game.world : World;
import engine.uimodel.views : UnitView;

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

package void listSides(const World world, const ref Unit own, ref UnitView[] friends, ref UnitView[] enemies,
    scope UnitView delegate(const ref Unit unit) @safe viewOf) @safe
{
    friends.reserve(world.units.length);
    enemies.reserve(world.units.length);
    size_t against;
    foreach (ref other; world.units)
    {
        if (other.apart)
            continue;
        against += other.side != own.side;
        if (world.mode && other.id != own.id && canSee(world, own, other))
            (other.side == own.side ? friends : enemies) ~= viewOf(other);
    }
    if (against < 2)            // the target's frame is enough
        enemies = null;
}

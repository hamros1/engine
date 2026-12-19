/// Units are numbered without gaps among those who are seen, so their numbers change when somebody comes into sight or leaves it.
module engine.client.view.moves;

import engine.game.events : Damaged;
import engine.game.unit : UnitId;

struct Moves
{
    UnitId[] before;            /// by the new number, from 1: the old one, or none for a newcomer

    /// Keep each survivor's last frame in its new slot. Newcomers start with empty slots.
    package T[] arranged(T)(T[] values) const
    {
        auto result = new T[before.length];
        foreach (i, id; before)
            if (id)
                result[i] = values[id.value - 1];
        return result;
    }

@safe pure nothrow @nogc:

    /// The new number, or none for whoever left.
    UnitId now(UnitId old) const
    {
        if (old)
            foreach (i, id; before)
                if (id == old)
                    return UnitId(cast(uint) i + 1);
        return UnitId.init;
    }
}

package Damaged[] kept(Damaged[] blows, const Moves moves)
{
    Damaged[] result;
    foreach (blow; blows)
        if (moved(blow, moves))
            result ~= blow;
    return result;
}

/// Returns whether its target is still there to show it. Who struck may be gone.
package bool moved(ref Damaged blow, const Moves moves)
{
    blow.source = moves.now(blow.source);
    blow.target = moves.now(blow.target);
    return blow.target.value != 0;
}

@safe pure unittest // the first left, and somebody new comes before the old second
{
    const moves = Moves([UnitId.init, UnitId(2)]);
    assert(!moves.now(UnitId(1)) && moves.now(UnitId(2)) == UnitId(2) && !moves.now(UnitId.init));
    assert(Moves([UnitId(2)]).now(UnitId(2)) == UnitId(1));
}

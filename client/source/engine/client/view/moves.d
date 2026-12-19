/// Units are numbered without gaps among those who are seen, so their numbers change when somebody comes into sight or leaves it.
module engine.client.view.moves;

import engine.game.unit : UnitId;

struct Moves
{
    UnitId[] before;            /// by the new number, from 1: the old one, or none for a newcomer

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

@safe pure unittest // the first left, and somebody new comes before the old second
{
    const moves = Moves([UnitId.init, UnitId(2)]);
    assert(!moves.now(UnitId(1)) && moves.now(UnitId(2)) == UnitId(2) && !moves.now(UnitId.init));
    assert(Moves([UnitId(2)]).now(UnitId(2)) == UnitId(1));
}

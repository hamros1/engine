/// The colours of one worn piece, as one number for everybody who sees it. Any clothes can have them. A picture only: no rule ever asks for it.
module engine.game.colouring;

import engine.game.itemdefs : ItemPlace;

/// Each colour is a row of forge_colours, or 0: that area keeps the colour that its mesh brings.
struct Colouring
{
    ubyte cloth, edge;
    ubyte sign;                             /// a row of forge_signs, or 0
    ItemPlace place;                        /// where the piece is worn. One place has one piece, so nothing else has to be said

pure nothrow @nogc @safe:

    uint number() const
    {
        return cloth | edge << 8 | sign << 16 | place << 24;
    }

    static Colouring of(uint number)
    {
        return Colouring(number & 255, number >> 8 & 255, number >> 16 & 255, cast(ItemPlace)(number >> 24));
    }
}

unittest // cloth 4, edges 6, the fourth sign, on the back: 4 + 256 * 6 + 65,536 * 4 + 16,777,216 * 8
{
    const one = Colouring(4, 6, 4, ItemPlace.back);
    assert(one.number == 134_481_412 && Colouring.of(one.number) == one);
    assert(Colouring.of(Colouring(255, 255, 255, ItemPlace.head).number) == Colouring(255, 255, 255, ItemPlace.head));
}

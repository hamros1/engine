/// What the server says about what the player owns, wears and may show. Handlers of ClientState, which mixes them in.
module engine.client.goodsnews;

import engine.protocol;

/// All of it as last told. It stays from place to place.
struct OwnGoods
{
    const(ItemRow)[] items;
    uint waiting;                       /// so many piles found no room
    const(uint)[] looks;                /// theirs for good
    const(SetRow)[] sets;
    const(ForgedRow)[] forged;          /// more about some of the items
    const(uint)[] materials;            /// that they may forge with
    const(uint)[] learned;              /// those of them that are new since the first time they were told, until somebody has said so
    ForgeOffer offer;                   /// the last that somebody would forge for them. The question with its number asks about it
    const(ItemAnswer)[] answers;        /// to wishes, since somebody last looked, the oldest first
    uint told;                          /// how often something of this has changed

    /// The last piece that this one has forged, or null. Whoever has just come back does not know their things yet.
    const(ForgedRow)* newestOf(string maker) const return
    {
        const(ForgedRow)* newest;
        foreach (ref one; forged)
            if (one.maker == maker && (!newest || one.id > newest.id))
                newest = &one;
        return newest;
    }
}

unittest
{
    const OwnGoods own = {forged: [ForgedRow(4, DesignRow.init, "Bo"), ForgedRow(9, DesignRow.init, "Erna"), ForgedRow(7, DesignRow.init, "Erna"), ForgedRow(12, DesignRow.init, "Sten")]};
    assert(own.newestOf("Erna").id == 9 && !own.newestOf("Mira"));
}

package mixin template GoodsNews()
{
    OwnGoods goods;

    @Handles(State.afterLogin) void on(in Belongings m)
    {
        goods.items = m.items.dup;
        goods.waiting = m.waiting;
        const(ForgedRow)[] forged;
        foreach (ref one; m.forged)
            forged ~= ForgedRow(one.id, kept(one.design), one.maker.idup, one.isBlack);
        goods.forged = forged;
        goods.told++;
    }

    @Handles(State.afterLogin) void on(in ForgeKnown m)
    {
        import std.algorithm : canFind;

        if (goods.materials.length)
            foreach (one; m.materials)
                if (!goods.materials.canFind(one))
                    goods.learned ~= one;
        goods.materials = m.materials.dup;
        goods.told++;
    }

    @Handles(State.afterLogin) void on(in ForgeOffer m)
    {
        goods.offer = ForgeOffer(m.question, kept(m.design));
    }

    /// Its name lies in the packet until now.
    private static DesignRow kept(const DesignRow design)
    {
        return DesignRow(design.tupleof[0 .. $ - 1], design.name.idup);
    }

    @Handles(State.afterLogin) void on(in KnownLooks m)
    {
        goods.looks = m.looks.dup;
        goods.told++;
    }

    @Handles(State.afterLogin) void on(in EquipmentSets m)
    {
        const(SetRow)[] all;
        foreach (ref one; m.all)
            all ~= SetRow(one.number, one.name.idup, one.icon, one.pieces.dup, one.class_, one.inMatches.dup, one.onMissions.dup);
        goods.sets = all;
        goods.told++;
    }

    @Handles(State.afterLogin) void on(in ItemAnswer m)
    {
        goods.answers ~= m;
    }
}

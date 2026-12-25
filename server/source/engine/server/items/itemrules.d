/// The rows of items as the server asks for them, and what is given and taken by them.
module engine.server.items.itemrules;

import engine.game.itemdefs;
import engine.game.looks : LookId;
import engine.protocol.items;
import engine.server.characters.goods;
import engine.server.items.forging : ForgeRules;
import std.algorithm : canFind, min;

@safe:

/// The rows, by number.
final class ItemRules
{
    private ItemDef[ItemId] items;
    private QualityId[] single;         /// of which one person at a time has a piece
    const FirstItemDef[] firstItems;
    const ForgeRules forging;           /// or null

    this(const ItemTables rows, const ForgeRules forging = null)
    {
        this.forging = forging;
        import std.conv : text;
        void require(bool condition, lazy string message)
        {
            if (!condition)
                throw new Exception(message);
        }
        foreach (ref row; rows.items)
        {
            const isBag = row.place == ItemPlace.bag, isWorn = row.place != ItemPlace.none;
            require(row.most && (row.most == 1 || !isWorn), text("item ", row.id.value, ": only what is not worn can lie on a pile"));
            require(isBag == (row.room > 0) && row.room <= largestBag, text("item ", row.id.value, ": bags have room for 1 to ", largestBag, ", and nothing else has any"));
            require(!row.look || isWorn && !isBag && row.look.value, text("item ", row.id.value, ": only clothes have a look"));
            foreach (ref other; items)
                require(!row.look || other.look != row.look || other.place == row.place, text("look ", row.look.value, " is in two places"));
            items[row.id] = row;
        }
        firstItems = rows.firstItems.dup;
        foreach (ref row; rows.qualities)
            if (row.oneWearer)
                single ~= row.id;
    }

    /// Null if there is no such thing any more.
    const(ItemDef)* find(ItemId id) const
    {
        return id in items;
    }

    bool hasOneWearer(QualityId quality) const
    {
        return single.canFind(quality);
    }

    /// Where this look is worn, or none.
    ItemPlace placeOf(LookId look) const
    {
        foreach (ref row; items)
            if (look && row.look == look)
                return row.place;
        return ItemPlace.none;
    }

    /// What others see of somebody who owns this.
    uint[] wornLooks(const Goods goods) const
    {
        uint[] looks;
        foreach (slot; 0 .. wornPlaces)
            foreach (ref one; goods.items)
                if (one.spot == Spot(Box.worn, cast(ubyte) slot))
                {
                    const def = find(one.type);
                    if (const look = one.look ? one.look : one.made.design.shape && forging ? forging.lookOf(one.made.design) : def ? def.look : LookId.init)
                        looks ~= look.value;
                }
        return looks;
    }
}

/// So many of a kind for somebody, on as many piles as it needs. They wait for room, so it can be given to whoever is not here, and whatever they own.
/// The same reason and cause give once.
ItemChange gift(const ItemRules rules, ItemId type, uint count, Reason reason, ulong cause, Story story = Story.init)
in (rules.find(type) && count && cause)
{
    const def = rules.find(type);
    ItemLine[] lines;
    for (uint left = count; left;)
    {
        const n = cast(ushort) min(left, def.most);
        lines ~= ItemLine(Item.init, Item(0, type, n, Spot(Box.waiting), LookId.init, story));
        left -= n;
    }
    return ItemChange(reason, cause, lines, def.look ? [def.look] : null);
}

/// All that somebody has of a kind, to take it away. With a quality of which there is one wearer the look goes too.
Taking taking(const ItemRules rules, ItemId type)
in (rules.find(type))
{
    const def = rules.find(type);
    return Taking(type, rules.hasOneWearer(def.quality) ? def.look : LookId.init);
}

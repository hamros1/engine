/// What may be forged, made anew and melted. Like bags it works on a copy and saves nothing. Nothing here costs anything, and nothing can fail. PLANS.md, section 65.
module engine.server.items.forging;

import engine.game.colouring : Colouring;
import engine.game.forging;
import engine.game.itemdefs : ItemDef, ItemId, ItemPlace;
import engine.game.looks : LookId;
import engine.protocol.forge : DesignRow, isPieceName, mostForged;
import engine.protocol.items : Box, ItemResult, wornPlaces, Spot;
import engine.server.characters.goods : Forged, Goods, Item, Reason;
import engine.server.items.bags : Bags, ItemRules;
import std.algorithm : canFind, count, countUntil, find;
import std.conv : text;

@safe:

/// The rows, by number.
final class ForgeRules
{
    const ForgeTables rows;

    this(const ForgeTables rows)
    {
        this.rows = rows;
        void require(bool condition, lazy string message)
        {
            if (!condition)
                throw new Exception(message);
        }
        require(rows.rules.length == (rows.shapes.length ? 1 : 0), "forge_rules has one row, if anything can be forged");
        require(!rows.rules.length || rows.rules[0].most <= mostForged, text("nobody can be told of more than ", mostForged, " forged pieces"));
        foreach (ref shape; rows.shapes)
        {
            const kind = rows.items.find!((ref const one) => one.id == shape.item);
            require(kind.length && !kind[0].look && kind[0].most == 1 && kind[0].place != ItemPlace.none && kind[0].place != ItemPlace.bag, text("forge shape ", shape.id.value, " needs a kind of clothes without a look"));
            require(rows.shapes.count!((ref const one) => one.item == shape.item) == 1, text("forge shape ", shape.id.value, " shares its kind"));
            foreach (ref material; rows.materials)
                require(rows.looks.count!((ref const one) => one.shape == shape.id && one.material == material.id) == 1, text("forge shape ", shape.id.value, " needs one look in material ", material.id.value));
        }
        foreach (ref row; rows.looks)
            require(!rows.items.canFind!((ref const one) => one.look == row.look) && rows.looks.count!((ref const one) => one.look == row.look) == 1, text("look ", row.look.value, " belongs to more than one piece"));
        // One number says all of them: engine.game.colouring
        foreach (ref row; rows.colours)
            require(row.id.value <= 255, "there is no room for more than 255 colours");
        foreach (ref row; rows.signs)
            require(row.id.value <= 255, "there is no room for more than 255 signs");
    }

    /// How a forged piece looks. None if there is no such thing any more.
    LookId lookOf(const Design design) const
    {
        foreach (ref row; rows.looks)
            if (row.shape == design.shape && row.material == design.material)
                return row.look;
        return LookId.init;
    }

    /// The kind that pieces of this shape are, or none.
    ItemId kindOf(ShapeId shape) const
    {
        foreach (ref row; rows.shapes)
            if (row.id == shape)
                return row.item;
        return ItemId.init;
    }

    /// Whether somebody who knows these materials may have this. Which words nobody may use is known elsewhere.
    ItemResult answerTo(const Design design, const MaterialId[] known) const
    {
        if (!rows.rules.length || !kindOf(design.shape) || !known.canFind(design.material) || !lookOf(design)
            || !rows.colours.canFind!((ref const one) => one.id == design.cloth) || !rows.colours.canFind!((ref const one) => one.id == design.edge)
            || design.sign && !rows.signs.canFind!((ref const one) => one.id == design.sign))
            return ItemResult.notKnown;
        return isPieceName(design.name, rows.rules[0].shortestName, rows.rules[0].longestName) ? ItemResult.done : ItemResult.badName;
    }
}

Design designOf(const DesignRow row)
{
    return Design(ShapeId(row.shape), MaterialId(row.material), ColourId(row.cloth), ColourId(row.edge), SignId(row.sign), row.name);
}

DesignRow rowOf(const Design design)
{
    return DesignRow(design.shape.value, design.material.value, design.cloth.value, design.edge.value, design.sign.value, design.name);
}

/// One more, in a free place. Known: the materials of whoever gets it, for they are the ones who wear it.
ItemResult forge(ref Bags bags, const Forged made, const MaterialId[] known)
{
    const forging = bags.rules.forging;
    const answer = forging ? forging.answerTo(made.design, known) : ItemResult.notKnown;
    if (answer != ItemResult.done)
        return answer;
    if (bags.items.count!((ref const one) => one.made.design.shape) >= forging.rows.rules[0].most)
        return ItemResult.tooMany;
    const free = bags.firstFree(Box.none);
    if (free.box == Box.none)
        return ItemResult.noRoom;
    Item piece = {type: forging.kindOf(made.design.shape), count: 1, spot: free, made: made};
    piece.made.isWorn = false;
    bags.items ~= piece;
    bags.reason = Reason.forged;
    bags.cause = piece.type.value;
    return ItemResult.done;
}

/// The same piece with other choices. Its shape stays, and so does whoever made it.
ItemResult remake(ref Bags bags, ulong id, const Design design, const MaterialId[] known)
{
    const at = bags.indexOf(id);
    if (at < 0 || !bags.items[at].made.design.shape)
        return ItemResult.notThere;
    if (design.shape != bags.items[at].made.design.shape)
        return ItemResult.wrongPlace;
    const answer = bags.rules.forging ? bags.rules.forging.answerTo(design, known) : ItemResult.notKnown;
    if (answer != ItemResult.done)
        return answer;
    if (!bags.calm && bags.items[at].spot.box == Box.worn)
        return ItemResult.needsCalm;
    bags.items[at].made.design = design;
    bags.reason = Reason.forged;
    bags.cause = bags.items[at].type.value;
    return ItemResult.done;
}

/// Gone for good. It gives nothing back, for nothing was spent.
ItemResult melt(ref Bags bags, ulong id)
{
    import std.algorithm : remove;

    const at = bags.indexOf(id);
    if (at < 0 || !bags.items[at].made.design.shape)
        return ItemResult.notThere;
    if (!bags.calm && bags.items[at].spot.box == Box.worn)
        return ItemResult.needsCalm;
    bags.reason = Reason.melted;
    bags.cause = bags.items[at].type.value;
    bags.items = bags.items.remove(at);
    return ItemResult.done;
}

/// The colours of what somebody wears, for everybody who sees them: numbers of Colouring, by place. A piece that shows another look has none.
uint[] coloursOf(const Goods goods)
{
    uint[] all;
    foreach (ubyte slot; 0 .. wornPlaces)
        foreach (ref one; goods.items)
            if (one.spot == Spot(Box.worn, slot) && one.made.design.shape && !one.look)
                all ~= Colouring(cast(ubyte) one.made.design.cloth.value, cast(ubyte) one.made.design.edge.value, cast(ubyte) one.made.design.sign.value, cast(ItemPlace)(slot + ItemPlace.head)).number;
    return all;
}

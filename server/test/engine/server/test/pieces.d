/// The test pieces of data/items for those who test bags, clothes and sets. Real players do not get them.
module engine.server.test.pieces;

import engine.game.itemdefs : FirstItemDef, ItemTables;

/// Everybody begins with one of each, in the order of the rows: ten pieces of clothing, and then two bags and 25 jars of oil.
ItemTables withPieces(ItemTables rows)
{
    foreach (i, ref row; rows.items[0 .. 12])
        rows.firstItems ~= FirstItemDef(cast(uint) i + 1, row.id, i == 10 ? 2 : i == 11 ? 25 : 1);
    return rows;
}

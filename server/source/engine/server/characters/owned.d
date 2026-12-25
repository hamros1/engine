/// Goods in PostgreSQL. Everything here runs inside the transaction of its request.
module engine.server.characters.owned;

import engine.game.defs : ClassId;
import engine.game.forging;
import engine.game.itemdefs : ItemId;
import engine.game.looks : LookId;
import engine.protocol.items : Box, Spot;
import engine.server.characters.goods;
import engine.store;
import std.algorithm : canFind;
import std.conv : text;

/// Own: their number in this database.
package Goods goodsOf(Database database, ulong own)
{
    Goods goods;
    const rows = database.run("select i.id, item, count, box, coalesce(slot, 0), look, story, story_a, story_b, story_c, coalesce(shape, 0), material, cloth, edge, sign, f.name, auth_account, c.name, worn
        from items i left join forged f on item_id = i.id left join characters c on c.account = maker left join players p on p.account = maker where i.account = $1 order by i.id", own);
    foreach (i; 0 .. rows.length)
    {
        auto one = Item(rows.get!ulong(i, 0), ItemId(rows.get!uint(i, 1)), rows.get!ushort(i, 2), Spot(cast(Box) rows.get!int(i, 3), rows.get!ubyte(i, 4)), LookId(rows.get!uint(i, 5)),
            Story(rows.get!uint(i, 6), [rows.get!uint(i, 7), rows.get!uint(i, 8), rows.get!uint(i, 9)]));
        if (rows.get!uint(i, 10))
            one.made = Forged(Design(ShapeId(rows.get!uint(i, 10)), MaterialId(rows.get!uint(i, 11)), ColourId(rows.get!uint(i, 12)), ColourId(rows.get!uint(i, 13)), SignId(rows.get!uint(i, 14)), rows.get(i, 15)),
                rows.get!ulong(i, 16), rows.get(i, 17), rows.get(i, 18) == "t");
        goods.items ~= one;
    }
    const looks = database.run("select look from looks_known where account = $1 order by look", own);
    foreach (i; 0 .. looks.length)
        goods.looks ~= LookId(looks.get!uint(i, 0));
    const given = database.run("select reason, cause from item_transactions where account = $1 and reason not in (1, 3, 4, 5, 6) order by reason, cause", own);
    foreach (i; 0 .. given.length)
        goods.given ~= Given(cast(Reason) given.get!int(i, 0), given.get!ulong(i, 1));
    const sets = database.run("select number, name, icon, class from equipment_sets where account = $1 order by number", own);
    if (!sets.length)
        return goods;
    const pieces = database.run("select number, place, item_id, look from equipment_set_items where account = $1 order by number, place", own);
    const talents = database.run("select number, purpose, talent from equipment_set_talents where account = $1 order by number, purpose, position", own);
    foreach (i; 0 .. sets.length)
    {
        EquipmentSet set = {number: sets.get!ubyte(i, 0), name: sets.get(i, 1), icon: ItemId(sets.get!uint(i, 2)), class_: ClassId(sets.get!uint(i, 3))};
        foreach (j; 0 .. pieces.length)
            if (pieces.get!ubyte(j, 0) == set.number)
                set.pieces ~= EquipmentSet.Piece(pieces.get!ubyte(j, 1), pieces.get!ulong(j, 2), LookId(pieces.get!uint(j, 3)));
        foreach (j; 0 .. talents.length)
            if (talents.get!ubyte(j, 0) == set.number)
                (talents.get!int(j, 1) == 1 ? set.inMatches : set.onMissions) ~= talents.get!uint(j, 2);
        goods.sets ~= set;
    }
    return goods;
}

/// The steps of one request in its open transaction.
package final class OwnedWithin : ItemsWithin
{
    private Database database;
    private uint run;
    private ulong request;
    private ulong[] touched;                /// accounts, in the order of the steps

    this(Database database, uint run, ulong request)
    {
        this.database = database;
        this.run = run;
        this.request = request;
    }

    Result change(ulong account, const ItemChange change)
    {
        return changeItems(database, ownOf(account), run, request, change);
    }

    Result take(ulong account, const Taking what)
    {
        const own = ownOf(account);
        if (receiptOf(database, own, run, request, Reason.lost, what.type.value))
            return Result.already;
        // Also if there was nothing to take: asked again, it would take what the same request has given since
        const goods = goodsOf(database, own), change = loss(goods, what);
        const result = changeItems(database, own, run, request, change);
        return changesNothing(change, goods) ? Result.already : result;
    }

    void tell(ulong account)
    {
        ownOf(account);
    }

    const(GoodsOf)[] finish()
    {
        GoodsOf[] all;
        foreach (account; touched)
            all ~= GoodsOf(account, goodsOf(database, ownOf(account)));
        return all;
    }

    /// Their number in this database.
    private ulong ownOf(ulong account)
    {
        const own = database.run("select account from players join characters using (account) where auth_account = $1", account);
        if (!own.length)
            throw new StoreException(Trouble.refused, text("account ", account, " has no character"));
        if (!touched.canFind(account))
            touched ~= account;
        return own.get!ulong(0, 0);
    }
}

/// The number of the transaction in which this step was done, or 0.
private ulong receiptOf(Database database, ulong own, uint run, ulong request, Reason reason, ulong cause)
{
    const row = database.run("select id from item_transactions where run = $1::integer and request = $2 and account = $3 and reason = $4::integer and cause = $5", run, request, own, cast(int) reason, cause);
    return row.length ? row.get!ulong(0, 0) : 0;
}

/// All lines or none.
private Result changeItems(Database database, ulong own, uint run, ulong request, const ItemChange change)
{
    if (const problem = problemOf(change))
        throw new StoreException(Trouble.refused, problem);
    const row = database.run("insert into item_transactions (account, reason, cause, run, request) values ($1, $2::integer, $3, $4::integer, $5) on conflict do nothing returning id",
        own, cast(int) change.reason, change.cause, run, request);
    if (!row.length)
    {
        // This very step, or the same cause in another request. Anything else would be lost without a word
        const before = receiptOf(database, own, run, request, change.reason, change.cause);
        if (!before)
            return Result.already;
        const lines = database.run("select item, count_before, count_after from item_lines where transaction = $1 order by item, count_before, count_after", before);
        uint[3][] steps;
        foreach (i; 0 .. lines.length)
            steps ~= [lines.get!uint(i, 0), lines.get!uint(i, 1), lines.get!uint(i, 2)];
        if (steps != stepsOf(change))
            throw new StoreException(Trouble.refused, "another change with this receipt was done before");
        return Result.already;
    }
    const transaction = row.get!ulong(0, 0);
    static int slotOf(const Item item) { return item.spot.box == Box.waiting ? -1 : item.spot.slot; }
    foreach (ref line; change.lines)
    {
        const ref before = line.before, after = line.after;
        ulong id = before.id;
        if (!before.count)
            id = database.run("insert into items (account, item, count, box, slot, look, story, story_a, story_b, story_c)
                values ($1, $2::integer, $3::integer, $4::integer, nullif($5::integer, -1), $6::integer, $7::integer, $8, $9, $10) returning id",
                own, after.type.value, after.count, cast(int) after.spot.box, slotOf(after), after.look.value, after.story.text, after.story.numbers[0], after.story.numbers[1], after.story.numbers[2]).get!ulong(0, 0);
        else
        {
            enum same = " where id = $1 and account = $2 and item = $3::integer and count = $4::integer and box = $5::integer and slot is not distinct from nullif($6::integer, -1) and look = $7::integer";
            const done = after.count
                ? database.run("update items set count = $8::integer, box = $9::integer, slot = nullif($10::integer, -1), look = $11::integer" ~ same, id, own, before.type.value, before.count, cast(int) before.spot.box,
                    slotOf(before), before.look.value, after.count, cast(int) after.spot.box, slotOf(after), after.look.value)
                : database.run("delete from items" ~ same, id, own, before.type.value, before.count, cast(int) before.spot.box, slotOf(before), before.look.value);
            if (!done.changed)
                throw new StoreException(Trouble.refused, text("item ", id, " is not as it was said to be"));
        }
        if (after.count && after.made != before.made)
            keepForged(database, id, after.made);
        database.run("insert into item_lines (transaction, item_id, item, count_before, count_after, box, slot) values ($1, $2, $3::integer, $4::integer, $5::integer, nullif($6::integer, 0), nullif($7::integer, -1))",
            transaction, id, before.count ? before.type.value : after.type.value, before.count, after.count, after.count ? cast(int) after.spot.box : 0, after.count ? slotOf(after) : -1);
    }
    foreach (look; change.looks)
        database.run("insert into looks_known (account, look) values ($1, $2::integer) on conflict do nothing", own, look.value);
    if (!change.forgets)
        return Result.done;
    database.run("delete from looks_known where account = $1 and look = $2::integer", own, change.forgets.value);
    database.run("update equipment_set_items set look = 0 where account = $1 and look = $2::integer", own, change.forgets.value);
    foreach (ref line; change.lines)
        if (!line.after.count)
            database.run("delete from equipment_set_items where account = $1 and item_id = $2", own, line.before.id);
    return Result.done;
}

/// How a piece was forged, from now on. With the piece it goes too.
private void keepForged(Database database, ulong id, const Forged made)
{
    const design = &made.design;
    if (!database.run("insert into forged (item_id, maker, shape, material, cloth, edge, sign, name, worn)
        select $1, account, $3::integer, $4::integer, $5::integer, $6::integer, $7::integer, $8::text, $9::boolean from characters join players using (account) where auth_account = $2
        on conflict (item_id) do update set material = excluded.material, cloth = excluded.cloth, edge = excluded.edge, sign = excluded.sign, name = excluded.name, worn = excluded.worn",
        id, made.maker, design.shape.value, design.material.value, design.cloth.value, design.edge.value, design.sign.value, design.name, made.isWorn).changed)
        throw new StoreException(Trouble.refused, text("account ", made.maker, " has no character"));
}

/// The whole set at once, so that the second time nothing changes.
package void keepSet(Database database, ulong own, const EquipmentSet set)
{
    database.run("delete from equipment_sets where account = $1 and number = $2::integer", own, set.number);
    if (!set.name.length)
        return;
    database.run("insert into equipment_sets (account, number, name, icon, class) values ($1, $2::integer, $3, $4::integer, $5::integer)", own, set.number, set.name, set.icon.value, set.class_.value);
    foreach (ref piece; set.pieces)
        database.run("insert into equipment_set_items (account, number, place, item_id, look) values ($1, $2::integer, $3::integer, $4, $5::integer)", own, set.number, piece.place, piece.id, piece.look.value);
    foreach (purpose, all; [set.inMatches, set.onMissions])
        foreach (position, talent; all)
            database.run("insert into equipment_set_talents (account, number, purpose, position, talent) values ($1, $2::integer, $3::integer, $4::integer, $5::integer)",
                own, set.number, cast(int) purpose + 1, cast(int) position, talent);
}

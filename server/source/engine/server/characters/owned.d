/// Goods in PostgreSQL. Everything here runs inside the transaction of its request.
module engine.server.characters.owned;

import engine.game.defs : ClassId;
import engine.game.itemdefs : ItemId;
import engine.game.looks : LookId;
import engine.protocol.items : Box, Spot;
import engine.server.characters.goods;
import engine.store;
import std.conv : text;

/// Own: their number in this database.
package Goods goodsOf(Database database, ulong own)
{
    Goods goods;
    const rows = database.run("select id, item, count, box, coalesce(slot, 0), look, story, story_a, story_b, story_c from items where account = $1 order by id", own);
    foreach (i; 0 .. rows.length)
        goods.items ~= Item(rows.get!ulong(i, 0), ItemId(rows.get!uint(i, 1)), rows.get!ushort(i, 2), Spot(cast(Box) rows.get!int(i, 3), rows.get!ubyte(i, 4)), LookId(rows.get!uint(i, 5)),
            Story(rows.get!uint(i, 6), [rows.get!uint(i, 7), rows.get!uint(i, 8), rows.get!uint(i, 9)]));
    const looks = database.run("select look from looks_known where account = $1 order by look", own);
    foreach (i; 0 .. looks.length)
        goods.looks ~= LookId(looks.get!uint(i, 0));
    const firsts = database.run("select cause from item_transactions where account = $1 and reason = $2::integer order by cause", own, cast(int) Reason.first);
    foreach (i; 0 .. firsts.length)
        goods.firsts ~= firsts.get!ulong(i, 0);
    const sets = database.run("select number, name, icon, class from equipment_sets where account = $1 order by number", own);
    if (!sets.length)
        return goods;
    const pieces = database.run("select number, place, item_id, look from equipment_set_items where account = $1 order by number, place", own);
    const spirits = database.run("select number, purpose, spirit from equipment_set_spirits where account = $1 order by number, purpose, socket", own);
    foreach (i; 0 .. sets.length)
    {
        EquipmentSet set = {number: sets.get!ubyte(i, 0), name: sets.get(i, 1), icon: ItemId(sets.get!uint(i, 2)), class_: ClassId(sets.get!uint(i, 3))};
        foreach (j; 0 .. pieces.length)
            if (pieces.get!ubyte(j, 0) == set.number)
                set.pieces ~= EquipmentSet.Piece(pieces.get!ubyte(j, 1), pieces.get!ulong(j, 2), LookId(pieces.get!uint(j, 3)));
        foreach (j; 0 .. spirits.length)
            if (spirits.get!ubyte(j, 0) == set.number)
                (spirits.get!int(j, 1) == 1 ? set.inMatches : set.onMissions) ~= spirits.get!uint(j, 2);
        goods.sets ~= set;
    }
    return goods;
}

/// All lines or none. False: it was done before.
package bool changeItems(Database database, ulong own, uint run, ulong request, const ItemChange change)
{
    if (const problem = problemOf(change))
        throw new StoreException(Trouble.refused, problem);
    const row = database.run("insert into item_transactions (account, reason, cause, run, request) values ($1, $2::integer, nullif($3::bigint, 0), $4::integer, $5) on conflict do nothing returning id",
        own, cast(int) change.reason, change.cause, run, request);
    if (!row.length)
        return false;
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
        database.run("insert into item_lines (transaction, item_id, item, count_before, count_after, box, slot) values ($1, $2, $3::integer, $4::integer, $5::integer, nullif($6::integer, 0), nullif($7::integer, -1))",
            transaction, id, before.count ? before.type.value : after.type.value, before.count, after.count, after.count ? cast(int) after.spot.box : 0, after.count ? slotOf(after) : -1);
    }
    foreach (look; change.looks)
        database.run("insert into looks_known (account, look) values ($1, $2::integer) on conflict do nothing", own, look.value);
    return true;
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
        foreach (socket, spirit; all)
            database.run("insert into equipment_set_spirits (account, number, purpose, socket, spirit) values ($1, $2::integer, $3::integer, $4::integer, $5::integer)",
                own, set.number, cast(int) purpose + 1, cast(int) socket, spirit);
}

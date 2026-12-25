/// What may be done with what somebody owns. It works on a copy and gives the lines that lead there. Whoever asks for something impossible gets a reason,
/// and then the copy counts for nothing. Pure: it asks nobody and saves nothing.
module engine.server.items.bags;

import engine.game.itemdefs;
import engine.game.looks : LookId;
import engine.protocol.items;
import engine.server.characters.goods;
import engine.server.items.forging : ForgeRules;
import std.algorithm : any, canFind, countUntil, filter, max, min, remove, sort;
import std.array : array;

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

/// The box inside the bag that hangs in this place.
Box boxOf(size_t place)
in (place < bagPlaceCount)
{
    return cast(Box)(Box.bag1 + place);
}

struct Bags
{
    package const ItemRules rules;
    private const(Goods) old;
    package bool calm;
    package Item[] items;
    package Reason reason = Reason.moved;
    package ulong cause;                /// of the reason
    EquipmentSet changed;               /// with a number: this set, as it is from now on

    /// Calm: clothes may be changed.
    this(const ItemRules rules, const Goods goods, bool calm)
    {
        this.rules = rules;
        this.old = goods;
        this.calm = calm;
        items = goods.items.dup;
    }

    /// From what it was to what it is.
    ItemChange change() const
    {
        ItemLine[] lines;
        foreach (ref before; old.items)
        {
            const at = items.countUntil!(one => one.id == before.id);
            Item after = at < 0 ? Item.init : items[at];
            after.made.isWorn |= after.made.design.shape && after.spot.box == Box.worn;
            if (after != before)
                lines ~= ItemLine(before, after);
        }
        foreach (ref one; items)
            if (!one.id)
                lines ~= ItemLine(Item.init, one);
        return ItemChange(reason, cause, lines);
    }

    /// So many places there are in a box now.
    uint roomOf(Box box) const
    {
        final switch (box)
        {
        case Box.none:
        case Box.waiting:
            return 0;
        case Box.worn:
            return wornPlaces;
        case Box.bagPlaces:
            return bagPlaceCount;
        case Box.backpack:
            return backpackRoom;
        case Box.bag1, Box.bag2, Box.bag3, Box.bag4:
            const at = indexAt(Spot(Box.bagPlaces, cast(ubyte)(box - Box.bag1)));
            const def = at < 0 ? null : rules.find(items[at].type);
            return def ? def.room : 0;
        }
    }

    // ---- wishes

    /// Dragged to there. Onto the same kind it fills the pile, onto another they change places. Count 0 is all.
    ItemResult move(ulong id, Spot to, ushort count)
    {
        const at = indexOf(id);
        if (at < 0)
            return ItemResult.notThere;
        const item = items[at], from = item.spot, there = indexAt(to);
        const def = rules.find(item.type);
        if (!def || there >= 0 && !rules.find(items[there].type))
            return ItemResult.notKnown;
        if (from == to)
            return ItemResult.done;
        if (!calm && (from.box == Box.worn || to.box == Box.worn))
            return ItemResult.needsCalm;
        if (!fits(*def, to))
            return ItemResult.wrongPlace;
        const some = count && count < item.count ? count : item.count;
        if (there >= 0 && def.most > 1 && isSame(items[there], item))
        {
            const n = cast(ushort) min(some, def.most - min(def.most, items[there].count));
            items[there].count += n;
            items[at].count -= n;
            if (!items[at].count)
                items = items.remove(at);
            return ItemResult.done;
        }
        if (some < item.count)
        {
            if (there >= 0)
                return ItemResult.wrongPlace;
            items[at].count -= some;
            items ~= Item(0, item.type, some, to, item.look, item.story);
            return ItemResult.done;
        }
        if (there >= 0 && !fits(*rules.find(items[there].type), from))
            return ItemResult.wrongPlace;
        if (from.box == Box.bagPlaces && to.box == Box.bagPlaces)
        {
            // what is in them goes along
            const one = boxOf(from.slot), other = boxOf(to.slot);
            foreach (ref inside; items)
                if (inside.spot.box == one || inside.spot.box == other)
                    inside.spot.box = inside.spot.box == one ? other : one;
        }
        else if (from.box == Box.bagPlaces || to.box == Box.bagPlaces)
        {
            // one comes and one goes, or only one of the two. What was in the old one has to fit into the new one
            const isGone = from.box == Box.bagPlaces;
            const box = boxOf(isGone ? from.slot : to.slot), outside = isGone ? to : from;
            const next = isGone ? there : at;
            if (outside.box == box)
                return ItemResult.wrongPlace;           // into itself
            const room = next < 0 ? 0 : rules.find(items[next].type).room;
            if (items.any!((ref const one) => one.spot.box == box && one.spot.slot >= room))
                return ItemResult.bagNotEmpty;
        }
        if (there >= 0)
            items[there].spot = from;
        items[at].spot = to;
        return ItemResult.done;
    }

    /// The right click: put on what one has, and take off what one wears.
    ItemResult use(ulong id)
    {
        const at = indexOf(id);
        if (at < 0)
            return ItemResult.notThere;
        const from = items[at].spot;
        const def = rules.find(items[at].type);
        if (!def)
            return ItemResult.notKnown;
        Spot to;
        if (from.box == Box.worn || from.box == Box.bagPlaces)
        {
            to = firstFree(from.box == Box.bagPlaces ? boxOf(from.slot) : Box.none);
            if (to.box == Box.none)
                return ItemResult.noRoom;
        }
        else if (def.place == ItemPlace.bag)
        {
            foreach (ubyte slot; 0 .. bagPlaceCount)
                if (to.box == Box.none && indexAt(Spot(Box.bagPlaces, slot)) < 0)
                    to = Spot(Box.bagPlaces, slot);
            if (to.box == Box.none)
                return ItemResult.noRoom;
        }
        else if (def.place == ItemPlace.none)
            return ItemResult.wrongPlace;
        else
            to = Spot(Box.worn, slotOf(def.place));
        return move(id, to, 0);
    }

    /// Everything on as few piles as it needs, what was hardest to earn first. What is unknown stays where it is.
    ItemResult sorted()
    {
        Item[] mine, others;
        foreach (ref one; items)
            (isInside(one.spot.box) && rules.find(one.type) ? mine : others) ~= one;
        bool before(const ref Item a, const ref Item b)
        {
            const one = rules.find(a.type), other = rules.find(b.type);
            return one.quality != other.quality ? one.quality.value > other.quality.value
                : one.place != other.place ? one.place < other.place
                : a.type != b.type ? a.type.value < b.type.value
                : a.count != b.count ? a.count > b.count : a.id < b.id;
        }
        mine.sort!before;
        Item[] piles;
        foreach (ref one; mine)
        {
            const most = rules.find(one.type).most;
            auto left = one;
            foreach (ref pile; piles)
                if (most > 1 && isSame(pile, one) && pile.count < most)
                {
                    const n = cast(ushort) min(left.count, most - pile.count);
                    pile.count += n;
                    left.count -= n;
                }
            if (left.count)
                piles ~= left;
        }
        size_t next;
        foreach (spot; insides)
            if (next < piles.length && !others.any!((ref const one) => one.spot == spot))
                piles[next++].spot = spot;
        if (next < piles.length)
            return ItemResult.noRoom;                   // some bag has less room than it had
        items = others ~ piles;
        return ItemResult.done;
    }

    /// From now on it shows this look, or its own: none.
    ItemResult show(ulong id, LookId look)
    {
        const at = indexOf(id);
        if (at < 0)
            return ItemResult.notThere;
        const def = rules.find(items[at].type);
        if (!def)
            return ItemResult.notKnown;
        if (!calm && items[at].spot.box == Box.worn)
            return ItemResult.needsCalm;
        if (!mayShow(*def, look))
            return ItemResult.wrongPlace;
        items[at].look = look == def.look ? LookId.init : look;
        return ItemResult.done;
    }

    /// What is worn now, under this number. Keeps: the clothes of the set that is there stay, and whose it is. Without a name the set is gone.
    ItemResult save(ubyte number, string name, ItemId icon, EquipmentSet other, bool keeps = false)
    {
        import std.uni : toLower;
        import std.utf : count;
        enum longest = 16;                              // WoW's
        if (number < 1 || number > mostSets)
            return ItemResult.notThere;
        EquipmentSet set = {number: number};
        if (name.length)
        {
            if (name.count > longest)
                return ItemResult.badName;
            if (old.sets.any!((ref const one) => one.number != number && one.name.toLower == name.toLower))
                return ItemResult.twice;
            if (icon && !rules.find(icon))
                return ItemResult.notKnown;
            set = other;
            set.number = number;
            set.name = name;
            set.icon = icon;
            set.pieces = null;
            const there = keeps ? old.sets.countUntil!((ref const one) => one.number == number) : -1;
            if (there >= 0)
            {
                set.pieces = old.sets[there].pieces;
                set.class_ = old.sets[there].class_;
            }
            else foreach (ubyte slot; 0 .. wornPlaces)
            {
                const at = indexAt(Spot(Box.worn, slot));
                if (at >= 0)
                    set.pieces ~= EquipmentSet.Piece(slot, items[at].id, items[at].look);
            }
        }
        changed = set;
        return ItemResult.done;
    }

    /// All of it or nothing. A place that it does not name is empty then.
    ItemResult wear(ubyte number)
    {
        const which = old.sets.countUntil!((ref const one) => one.number == number);
        if (which < 0)
            return ItemResult.notThere;
        if (!calm)
            return ItemResult.needsCalm;
        const pieces = old.sets[which].pieces;
        foreach (ref piece; pieces)
        {
            const at = indexOf(piece.id);
            const def = at < 0 ? null : rules.find(items[at].type);
            if (!def || !fits(*def, Spot(Box.worn, piece.place)) || !mayShow(*def, piece.look))
                return ItemResult.notWhole;
            items[at].look = piece.look;
            const result = move(piece.id, Spot(Box.worn, piece.place), 0);
            if (result != ItemResult.done)
                return result;
        }
        foreach (ref one; items)
            if (one.spot.box == Box.worn && !pieces.any!((ref const piece) => piece.id == one.id))
            {
                const to = firstFree(Box.none);
                if (to.box == Box.none)
                    return ItemResult.noRoom;
                one.spot = to;
            }
        return ItemResult.done;
    }

    // ---- what waits

    /// What waits, as far as there is room now.
    void collect()
    {
        for (size_t at; at < items.length;)
        {
            const def = rules.find(items[at].type);
            if (items[at].spot.box != Box.waiting || !def)
            {
                at++;
                continue;
            }
            stow(at, *def);
            if (items[at].count)
                at++;
            else
                items = items.remove(at);
        }
    }

    /// As much of it as fits goes onto piles and into free places. What is left stays in it, and it goes to a free place itself if it can.
    private void stow(size_t at, const ItemDef def)
    {
        if (def.most > 1)
            foreach (i, ref pile; items)
                if (i != at && isSame(pile, items[at]) && isInside(pile.spot.box) && pile.count < def.most)
                {
                    const n = cast(ushort) min(items[at].count, def.most - pile.count);
                    pile.count += n;
                    items[at].count -= n;
                }
        while (items[at].count)
        {
            const free = firstFree(Box.none);
            if (free.box == Box.none)
                return;
            const n = min(items[at].count, def.most);
            if (items[at].id && n == items[at].count)
            {
                items[at].spot = free;
                return;
            }
            items ~= Item(0, def.id, n, free, items[at].look, items[at].story);
            items[at].count -= n;
        }
    }

    // ---- places

    /// They may lie on one pile.
    private static bool isSame(const ref Item one, const ref Item other)
    {
        return one.type == other.type && one.story == other.story;
    }

    private static bool isInside(Box box)
    {
        return box == Box.backpack || box >= Box.bag1 && box <= Box.bag4;
    }

    private static ubyte slotOf(ItemPlace place)
    {
        return cast(ubyte)(place - ItemPlace.head);
    }

    /// Every place in the bags, in their order.
    private Spot[] insides() const
    {
        Spot[] all;
        foreach (box; [Box.backpack, Box.bag1, Box.bag2, Box.bag3, Box.bag4])
            foreach (slot; 0 .. roomOf(box))
                all ~= Spot(box, cast(ubyte) slot);
        return all;
    }

    package Spot firstFree(Box but) const
    {
        foreach (spot; insides)
            if (spot.box != but && indexAt(spot) < 0)
                return spot;
        return Spot.init;
    }

    private bool fits(const ItemDef def, Spot to) const
    {
        if (to.slot >= roomOf(to.box))
            return false;
        return to.box == Box.worn ? def.place != ItemPlace.none && def.place != ItemPlace.bag && slotOf(def.place) == to.slot
            : to.box != Box.bagPlaces || def.place == ItemPlace.bag;
    }

    private bool mayShow(const ItemDef def, LookId look) const
    {
        return !look || look == def.look || old.looks.canFind(look) && rules.placeOf(look) == def.place;
    }

    /// What waits is not in anybody's hands yet.
    package ptrdiff_t indexOf(ulong id) const
    {
        return id ? items.countUntil!((ref const one) => one.id == id && one.spot.box != Box.waiting) : -1;
    }

    private ptrdiff_t indexAt(Spot spot) const
    {
        return items.countUntil!((ref const one) => one.spot == spot);
    }
}

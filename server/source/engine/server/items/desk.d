/// Where players ask for what is theirs: one change of each at a time, saved before anybody hears of it. It tells them all they own when they come and whenever it changes.
module engine.server.items.desk;

import engine.game.itemdefs : ItemId, ItemPlace;
import engine.game.looks : LookId;
import engine.game.defs : TalentId;
import engine.game.talents : isCalm;
import engine.protocol;
import engine.server.areamaker : Running;
import engine.server.characters : Characters, EquipmentSet, Given, Goods, Reason, Storage, Story;
import engine.server.items.bags;
import engine.server.items.forging : coloursOf, rowOf;
import engine.server.travel : Person;
import engine.server.whereabouts : Whereabouts;
import engine.server.wholes : playing, wear;
import std.algorithm : canFind, filter, map, remove;
import std.array : array;

final class Desk
{
    private enum size_t mostWishes = 20;        // ours: so many wait behind the one that is being saved

    private static struct Wish
    {
        uint request;                           /// the client's, or 0
        ItemResult delegate(ref Bags) act;
        void delegate(ItemResult) then;         /// once it is over. Done: and saved if there was something to save
        bool forOthers;                         /// somebody else waits to hear of it, so it is told even when whoever wished for it has gone
    }

    private static struct Left { ulong saving; Wish wish; }

    private static struct Counter
    {
        ulong saving;                           /// the change that has no answer yet
        Wish[] wishes;                          /// the first one is that change, if there is one
        const(ulong)[] black;                   /// forged pieces that had not been worn when they were told last
    }

    private Whereabouts all;
    private const ItemRules rules;
    private Counter[ulong] counters;            /// by account, of those who are in the world
    private Left[] left;                        /// what is still being saved for those who have gone, if others wait for it
    private Running[ulong] dressed;             /// by account: the area in which their body wears what is theirs now. Not that of a match before its end

    this(Whereabouts all, const ItemRules rules)
    {
        this.all = all;
        this.rules = rules;
    }

    /// So many of a kind for an account that has a character, wherever they are. The reason and the cause are the receipt: however often it is asked for, it is given once.
    /// It is saved in one transaction, or it stands in the log. If they are here it goes into their bags as far as there is room, and the rest waits for them.
    void give(ulong account, ItemId type, uint count, Reason reason, ulong cause, Story story = Story.init)
    {
        all.characters.give(account, gift(rules, type, count, reason, cause, story));
    }

    // ---- wishes

    void on(Person person, const MoveItem m)
    {
        ask(person, m.request, (ref Bags bags) => bags.move(m.id, m.to, m.count));
    }

    void on(Person person, const UseItem m)
    {
        ask(person, m.request, (ref Bags bags) => bags.use(m.id));
    }

    void on(Person person, const SortBags m)
    {
        ask(person, m.request, (ref Bags bags) => bags.sorted);
    }

    void on(Person person, const ShowLook m)
    {
        ask(person, m.request, (ref Bags bags) => bags.show(m.id, LookId(m.look)));
    }

    void on(Person person, const SaveSet m)
    {
        // 0 is an empty socket. So is a talent that is in no row, gone or invented: the database would refuse some of those as if it were a fault of ours
        uint known(uint talent) { return person.where.area.state.rules.findTalent(TalentId(talent)) ? talent : 0; }
        EquipmentSet set = {class_: all.playing(person), inMatches: m.inMatches.map!known.array, onMissions: m.onMissions.map!known.array};
        const name = tidyLine(m.name), number = m.number, icon = ItemId(m.icon);
        const keeps = m.keeps;
        ask(person, m.request, (ref Bags bags) => m.name.length && !name.length ? ItemResult.badName : bags.save(number, name, icon, set, keeps));
    }

    void on(Person person, const WearSet m)
    {
        const number = m.number;
        ask(person, m.request, (ref Bags bags) => bags.wear(number), (result)
        {
            if (result != ItemResult.done)
                return;
            foreach (ref set; all.characters.of(person.account).goods.sets)
                if (set.number == number)
                    all.wear(person, set);
        });
    }

    /// Whoever keeps what found no room gives them as much as fits now.
    void collect(Person person)
    {
        ask(person, 0, (ref Bags bags) { bags.collect(); return ItemResult.done; });
    }

    /// Request: 0 if nobody waits for an ItemAnswer.
    package void ask(Person person, uint request, ItemResult delegate(ref Bags) act, void delegate(ItemResult) then = null, bool forOthers = false)
    {
        auto counter = person.account in counters;
        if (!counter || counter.wishes.length >= mostWishes || all.characters.storage == Storage.away)
        {
            if (then)
                then(ItemResult.cannotSave);
            return tell(person.account, request, ItemResult.cannotSave);
        }
        counter.wishes ~= Wish(request, act, then, forOthers);
        next(person, *counter);
    }

    // ---- between them and the records

    /// Once in every step, after everybody is where they are and was told so.
    void step()
    {
        foreach (ref one; all.characters.changed)
        {
            if (auto body_ = one.account in all.people)
                if (one.isSaved)
                {
                    dressed.remove(one.account);
                    dress(*body_);              // also while nobody plays it
                }
            foreach (ref other; left.filter!((ref const other) => other.saving == one.request))
                other.wish.then(one.isSaved ? ItemResult.done : ItemResult.cannotSave);
            left = left.remove!(other => other.saving == one.request);
            auto counter = one.account in counters;
            if (!counter)
                continue;                       // they come later, and are told everything then
            auto person = all.people[one.account];
            if (one.isSaved)
                show(person, false);
            if (counter.saving != one.request)
            {
                if (one.isSaved)
                    collect(person);            // a gift
                continue;
            }
            const wish = counter.wishes[0];
            counter.saving = 0;
            counter.wishes = counter.wishes[1 .. $];
            if (wish.then)
                wish.then(one.isSaved ? ItemResult.done : ItemResult.cannotSave);
            tell(one.account, wish.request, one.isSaved ? ItemResult.done : ItemResult.cannotSave);
            next(person, *counter);
        }
        foreach (person; all.people)
            if (!person.loading && person.where && dressed.get(person.account, null) !is person.where && !holds(person.where))
                dress(person);
        foreach (person; all.present)
            if (!person.loading && person.where && person.account !in counters)
            {
                counters[person.account] = Counter.init;
                const goods = all.characters.of(person.account).goods;
                show(person, true);
                foreach (ref one; goods.items)
                    if (!rules.find(one.type))
                        all.characters.warn(person.account, one);
                foreach (ref row; rules.firstItems)
                    if (!goods.given.canFind(Given(Reason.first, row.id)))
                        give(person.account, row.item, row.count, Reason.first, row.id);
                collect(person);                // what came while they were away
            }
    }

    /// The first wish that is possible, on what is theirs now.
    private void next(Person person, ref Counter counter)
    {
        while (!counter.saving && counter.wishes.length)
        {
            const wish = counter.wishes[0];
            auto bags = bagsOf(person);
            const result = wish.act(bags);
            if (result == ItemResult.done && bags.changed.number)
                counter.saving = all.characters.change(person.account, bags.changed);
            else if (result == ItemResult.done)
            {
                const change = bags.change;
                if (change.lines.length)
                    counter.saving = all.characters.change(person.account, change);
            }
            if (counter.saving)
                return;
            counter.wishes = counter.wishes[1 .. $];
            if (wish.then)
                wish.then(result);
            tell(person.account, wish.request, result);
        }
    }

    /// What is theirs now, to try something with it.
    package Bags bagsOf(const Person person) const
    {
        const isThere = person.where && !person.loading;
        return Bags(rules, all.characters.of(person.account).goods, isThere && isCalm(person.where.area.state, person.where.area.state.unit(person.unit)));
    }

    private void tell(ulong account, uint request, ItemResult result)
    {
        if (request)
            all.presence.send(account, ItemAnswer(request, result));
    }

    /// Everything that is theirs. New: they have just come.
    private void show(Person person, bool isNew)
    {
        const character = all.characters.of(person.account);
        const goods = character.goods;
        if (isNew && !goods.items.length && !goods.looks.length && !goods.sets.length)
            return;                             // their client begins with nothing
        Belongings own;
        foreach (ref one; goods.items)
            if (one.spot.box == Box.waiting)
                own.waiting++;
            else if (own.items.length < 255)
            {
                own.items ~= ItemRow(one.id, one.type.value, one.count, one.spot, one.look.value, one.story.text, one.story.numbers);
                if (one.made.design.shape && own.forged.length < mostForged)
                    own.forged ~= ForgedRow(one.id, rowOf(one.made.design), one.made.makerName, !one.made.isWorn);
            }
        counters[person.account].black = own.forged.filter!((ref const one) => one.isBlack).map!((ref const one) => one.id).array;
        all.presence.send(person.account, own);
        all.presence.send(person.account, KnownLooks(goods.looks.map!(look => uint(look.value)).array));
        SetRow[] sets;
        foreach (ref set; goods.sets)
            sets ~= SetRow(set.number, set.name, set.icon.value, set.pieces.map!(one => SetPiece(one.place, one.id, one.look.value)).array, set.class_.value, set.inMatches.dup, set.onMissions.dup);
        all.presence.send(person.account, EquipmentSets(sets));
    }

    /// Clothes stay as they are there.
    private static bool holds(const Running where)
    {
        return where.row.kind.ends && !where.area.isOver;
    }

    /// Every body that stands somewhere for them wears what they wear now, whether anybody plays it or not. Nobody is told twice. Only in what has an end it stays
    /// as it is until then: whoever loses a piece in the middle of a fight looks the same to the end of it, and nobody can change there anyway.
    private void dress(Person person)
    {
        const character = all.characters.of(person.account);
        if (!character.number)
            return;                             // it is not known yet whom they have
        const looks = all.maker.looksOf(character), colours = coloursOf(character.goods);
        if (person.where && !holds(person.where))
        {
            person.where.area.wear(person.unit, looks, colours, risingOf(person.account, character.goods));
            dressed[person.account] = person.where;
        }
        if (person.goal)
            person.goal.area.wear(person.seat, looks, colours);
    }

    /// The place of a forged piece that they have just put on for the first time, or 0.
    private ubyte risingOf(ulong account, const Goods goods) const
    {
        if (const counter = account in counters)
            foreach (ref one; goods.items)
                if (one.spot.box == Box.worn && counter.black.canFind(one.id))
                    return cast(ubyte)(one.spot.slot + ItemPlace.head);
        return 0;
    }

    /// Their line is gone, or another one has come. What is being saved is saved, and what waited behind it is forgotten.
    void lose(ulong account)
    {
        if (const counter = account in counters)
            foreach (i, ref wish; counter.wishes)
            {
                if (!wish.forOthers)
                    continue;
                if (!i && counter.saving)
                    left ~= Left(counter.saving, Wish(0, null, wish.then));
                else
                    wish.then(ItemResult.tooFar);
            }
        counters.remove(account);
    }

    /// Nobody remembers them any more.
    void forget(ulong account)
    {
        counters.remove(account);
        dressed.remove(account);
    }
}

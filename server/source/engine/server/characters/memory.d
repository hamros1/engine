/// Records that are gone when the server stops. They can be given to a second Characters, as a database is to a second start.
module engine.server.characters.memory;

import engine.game.defs : ClassId;
import engine.game.itemdefs : ItemId;
import engine.game.looks : LookId;
import engine.game.talks : MissionDone, MissionId, TalkId;
import engine.protocol.items : Box;
import engine.protocol.social : SocialResult;
import engine.server.characters.matches : countsForRating;
import engine.server.characters.rating : afterMatch;
import engine.server.characters.deedmemory;
import engine.server.characters.levelmemory;
import engine.server.characters.records;
import engine.server.characters.relations;
import engine.server.characters.worlds : WorldMemory;
import engine.store : StoreException, Trouble;
import std.algorithm : canFind, count, countUntil, filter, find, map, remove, sort;
import std.array : array;
import std.conv : text;
import std.uni : toLower;

final class Memory : Records
{
    private uint runs;
    private ulong lastCharacter;
    private ulong[string] names;            /// accounts, by the name in small letters
    private Character[ulong] characters;    /// by account
    private static struct Receipt
    {
        RunArea area;
        ulong account;
    }

    private static struct Pair
    {
        ulong account, other;
    }

    private bool[Receipt] receipts;
    private Rating[ubyte][ulong] ratings;   /// by account and size
    private const(Rating)[][RunArea] rated; /// what followed from each match, in the order of those who took part
    private RunArea[][MissionId][ulong] done; /// where each account did it, the first time first
    private Bond[Pair] bonds;
    private uint[3][][Step] changes;        /// receipts of items, and what they did
    private ulong lastItem;
    private static struct Report
    {
        uint run;
        ulong number;
    }

    private bool[Report] reported;
    private Request[] reports_;
    private Answer[] fresh, due;            /// asked since the last taking began, and before it
    private bool taking;
    private WorldMemory worlds;

    private DeedMemory deeds;
    package(engine.server) LevelMemory levels;

    this()
    {
        deeds = new DeedMemory(characters, runs);
        levels = new LevelMemory(characters);
    }

    /// A character without asking for it. For tests also with the name of another one.
    void add(ulong account, string name, ClassId class_ = ClassId.init)
    in (account)
    {
        characters[account] = Character(name, class_, 0, ++lastCharacter);
        names.require(name.toLower, account);
    }

    /// For tests: somebody has played for it before.
    void rate(ulong account, const Rating rating)
    {
        ratings.require(account)[rating.size] = rating;
    }

    const(Request)[] reports() const
    {
        return reports_;
    }

    private Tie tieOf(ulong account, ulong other) const
    {
        return Tie(bonds.get(Pair(account, other), Bond.none), bonds.get(Pair(other, account), Bond.none));
    }

    private Known[] knownBy(ulong account) const
    {
        Known[] all;
        foreach (other, ref character; characters)
            if (tieOf(account, other) != Tie.init)
                all ~= Known(other, character.name, tieOf(account, other));
        all.sort!((a, b) => a.name.toLower < b.name.toLower);
        return all;
    }

    private void relate(const Request request, ref Answer answer)
    {
        const account = request.account, other = names.get(request.name.toLower, 0);
        if (!other || other == account)
        {
            answer.social = other ? SocialResult.yourself : SocialResult.notFound;
            return;
        }
        auto tie = tieOf(account, other);
        auto mine = bonds.byKeyValue.filter!(one => one.key.account == account);
        answer.social = decide(request.wish, tie, Crowd(mine.count!(one => one.value == Bond.asks || one.value == Bond.friend), mine.count!(one => one.value == Bond.ignores),
            bonds.byKeyValue.count!(one => one.key.other == other && one.value == Bond.asks)));
        bonds[Pair(account, other)] = tie.mine;
        bonds[Pair(other, account)] = tie.theirs;
        answer.known = [Known(other, characters[other].name, tie)];
    }

    /// The sets with this one, or without the one that had its number.
    private static const(EquipmentSet)[] with_(const(EquipmentSet)[] sets, const EquipmentSet set)
    {
        const(EquipmentSet)[] all;
        foreach (ref one; sets)
            if (one.number < set.number)
                all ~= one;
        if (set.name.length)
            all ~= set;
        foreach (ref one; sets)
            if (one.number > set.number)
                all ~= one;
        return all;
    }

    private static struct Step
    {
        uint run;
        ulong request, account;
        Reason reason;
        ulong cause;
    }

    /// As in the database: nothing counts before finish.
    private final class Within : ItemsWithin
    {
        private ulong request, last;
        private ulong[] touched;
        private Goods[ulong] goods;             /// by account
        private uint[3][][Step] steps;

        this(ulong request)
        {
            this.request = request;
            last = lastItem;
        }

        private ref Goods of(ulong account)
        {
            if (account !in characters)
                throw new StoreException(Trouble.refused, text("account ", account, " has no character"));
            if (!touched.canFind(account))
                touched ~= account;
            return goods.require(account, characters[account].goods);
        }

        private const(uint[3][])* before(Step step)
        {
            const found = step in steps;
            return found ? found : step in changes;
        }

        Result change(ulong account, const ItemChange change)
        {
            auto own = &of(account);
            if (const problem = problemOf(change))
                throw new StoreException(Trouble.refused, problem);
            const step = Step(runs, request, account, change.reason, change.cause);
            if (const same = before(step))
            {
                if (*same != stepsOf(change))
                    throw new StoreException(Trouble.refused, "another change with this receipt was done before");
                return Result.already;
            }
            if (isOnce(change.reason) && own.given.canFind(Given(change.reason, change.cause)))
                return Result.already;
            Item[] items = own.items.dup;
            foreach (ref line; change.lines)
            {
                const at = line.before.count ? items.countUntil(line.before) : -1;
                if (line.before.count && at < 0)
                    throw new StoreException(Trouble.refused, text("item ", line.before.id, " is not as it was said to be"));
                if (at < 0)
                    items ~= Item(++last, line.after.tupleof[1 .. $]);
                else if (line.after.count)
                    items[at] = line.after;
                else
                    items = items.remove(at);
            }
            own.items = items;
            const(LookId)[] looks = own.looks;
            foreach (look; change.looks)
                if (!looks.canFind(look))
                    looks ~= look;
            own.looks = looks.dup.sort!((a, b) => a.value < b.value).release;
            if (change.forgets)
            {
                own.looks = own.looks.filter!(look => look != change.forgets).array;
                EquipmentSet[] sets = own.sets.dup;
                foreach (ref set; sets)
                {
                    set.pieces = set.pieces.filter!((ref const piece) => !change.lines.canFind!((ref const line) => line.before.id == piece.id && !line.after.count))
                        .map!((ref const piece) => EquipmentSet.Piece(piece.place, piece.id, piece.look == change.forgets ? LookId.init : piece.look)).array;
                }
                own.sets = sets;
            }
            if (isOnce(change.reason))
                own.given = (own.given.dup ~ Given(change.reason, change.cause)).sort!((a, b) => a.reason != b.reason ? a.reason < b.reason : a.cause < b.cause).release;
            steps[step] = stepsOf(change);
            return Result.done;
        }

        Result take(ulong account, const Taking what)
        {
            const own = &of(account);
            const all = loss(*own, what);
            if (before(Step(runs, request, account, all.reason, all.cause)))
                return Result.already;
            const none = changesNothing(all, *own);         // the receipt stays all the same: asked again, it would take what the same request has given since
            const result = change(account, all);
            return none ? Result.already : result;
        }

        void tell(ulong account)
        {
            of(account);
        }

        const(GoodsOf)[] finish()
        {
            GoodsOf[] all;
            foreach (account; touched)
            {
                const items = goods[account].items;
                foreach (i, ref one; items)
                    foreach (ref other; items[0 .. i])
                        if (one.spot == other.spot && one.spot.box != Box.waiting)
                            throw new StoreException(Trouble.refused, text("items ", other.id, " and ", one.id, " are in the same place"));
                all ~= GoodsOf(account, goods[account]);
            }
            foreach (ref one; all)
                characters[one.account].goods = goods[one.account];
            foreach (step, lines; steps)
                changes[step] = lines;
            lastItem = last;
            return all;
        }
    }

    /// For another request that gives and takes, by its number.
    package ItemsWithin within(ulong request)
    {
        return new Within(request);
    }

    void ask(const Request request)
    {
        Answer answer = {request: request};
        final switch (request.kind)
        {
        case Request.Kind.run:
            answer.run = ++runs;
            break;
        case Request.Kind.look:
            answer.character = characters.get(request.account, Character.init);
            answer.character.deeds = deeds.book(request.account);
            answer.character.levels = levels.levels(request.account);
            answer.known = knownBy(request.account);
            Rating[] own;
            foreach (rating; ratings.get(request.account, null))
                own ~= Rating(rating.size, rating.now, rating.now.rating, rating.played, rating.won);
            own.sort!((a, b) => a.size < b.size);
            answer.ratings = own;
            break;
        case Request.Kind.relate:
        case Request.Kind.report:
            if (request.account !in characters)
                answer.fault = text("account ", request.account, " has no character");
            else if (request.kind == Request.Kind.relate)
                relate(request, answer);
            else
                reported.require(Report(runs, request.number), { reports_ ~= request; return true; }());
            break;
        case Request.Kind.create:
            const key = request.name.toLower, owner = names.get(key, 0);
            if (request.account in characters)
                answer.made = owner == request.account ? Made.done : Made.hasOne;
            else if (owner)
                answer.made = Made.nameTaken;
            else
                add(request.account, request.name, request.class_);
            answer.character = characters.get(request.account, Character.init);
            break;
        case Request.Kind.deeds:
            ulong nobody;
            auto given = within(request.number);
            try
            {
                answer.deed = settle(deeds, given, request.account, request.number, request.deed, nobody);
                if (nobody)
                    answer.fault = text("account ", nobody, " has no character");
                answer.goods = given.finish;
            }
            catch (StoreException problem)
                answer.fault = problem.msg;
            break;
        case Request.Kind.play:
            if (auto character = request.account in characters)
                character.class_ = request.class_;
            else
                answer.fault = text("account ", request.account, " has no character");
            break;
        case Request.Kind.keep:
            if (auto character = request.account in characters)
            {
                character.kept = request.kept;
                character.worn = request.worn;
            }
            else
                answer.fault = text("account ", request.account, " has no character");
            break;
        case Request.Kind.heard:
            if (auto character = request.account in characters)
            {
                if (!character.heard.canFind(request.talk))
                    character.heard = (character.heard.dup ~ request.talk).sort!((a, b) => a.value < b.value).release;
            }
            else
                answer.fault = text("account ", request.account, " has no character");
            break;
        case Request.Kind.world:
            if (request.account in characters)
                answer.world = worlds.answer(request.world, (ulong account) => characters[account].name);
            else
                answer.fault = text("account ", request.account, " has no character");
            break;
        case Request.Kind.items:
        case Request.Kind.deal:
            auto within = within(request.number);
            try
            {
                if (request.kind == Request.Kind.items)
                    answer.result = within.change(request.account, request.change);
                foreach (ref deal; request.deals)
                    deal.takes.type ? within.take(deal.account, deal.takes) : within.change(deal.account, deal.change);
                answer.goods = within.finish;
            }
            catch (StoreException problem)
                answer.fault = problem.msg;
            break;
        case Request.Kind.set:
            if (auto character = request.account in characters)
            {
                character.goods.sets = with_(character.goods.sets, request.set);
                answer.goods = [GoodsOf(request.account, character.goods)];
            }
            else
                answer.fault = text("account ", request.account, " has no character");
            break;
        case Request.Kind.earned:
            break;
        case Request.Kind.levels:
            answer.earned.levels = [LevelsOf(request.account, levels.levels(request.account))];
            break;
        case Request.Kind.missionWon:
        case Request.Kind.matchEnded:
            const stranger = request.end.parts.find!(part => part.account !in characters);
            if (stranger.length)
            {
                answer.fault = text("account ", stranger[0].account, " has no character");
                break;
            }
            if (request.kind == Request.Kind.missionWon)
            {
                foreach (ref part; request.end.parts)
                {
                    auto own = &done.require(part.account);
                    auto wins = &(*own).require(request.mission);
                    if (!(*wins).canFind(request.end.area))
                        *wins ~= request.end.area;
                    auto character = part.account in characters;
                    character.done = counted(character.done, request.mission, cast(uint) wins.length);
                    answer.isNew ~= (*wins)[0] == request.end.area;
                    answer.times ~= cast(uint) wins.length;
                }
                break;
            }
            answer.result = Result.already;
            foreach (ref part; request.end.parts)
            {
                auto character = part.account in characters;
                const receipt = Receipt(request.end.area, part.account);
                if (receipt !in receipts)
                {
                    receipts[receipt] = true;
                    character.played++;
                    answer.result = Result.done;
                }
                answer.played ~= character.played;
            }
            if (countsForRating(request.end))
                answer.ratings = rated.require(request.end.area, rate(request));
            break;
        }
        if (request.earned.takers.length && !answer.fault.length)
        {
            ulong nobody;
            answer.earned = earn(levels, request.earned, nobody);
            if (nobody)
                answer.fault = text("account ", nobody, " has no character");
        }
        fresh ~= answer;
    }

    private const(Rating)[] rate(const Request request)
    {
        const end = request.end;
        Strength[] before;
        foreach (ref part; end.parts)
        {
            const known = end.size in ratings.get(part.account, null);
            before ~= known ? known.now : Strength(request.rules.start, request.rules.startDeviation);
        }
        const now = afterMatch(before, end.parts.map!(part => part.side).array, end.winner, request.rules.leastDeviation);
        const(Rating)[] all;
        foreach (i, ref part; end.parts)
        {
            auto own = &ratings.require(part.account).require(end.size, Rating(end.size));
            *own = Rating(end.size, now[i], before[i].rating, own.played + 1, own.won + (part.side == end.winner));
            all ~= *own;
        }
        return all;
    }

    bool next(out Answer answer)
    {
        if (!taking)
        {
            taking = true;
            due = fresh;
            fresh = null;
        }
        if (!due.length)
            return taking = false;
        answer = due[0];
        due = due[1 .. $];
        return true;
    }
}

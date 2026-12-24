/// Records that are gone when the server stops. They can be given to a second Characters, as a database is to a second start.
module engine.server.characters.memory;

import engine.game.defs : ClassId;
import engine.game.looks : LookId;
import engine.game.talks : MissionId;
import engine.protocol.items : Box;
import engine.protocol.social : SocialResult;
import engine.server.characters.records;
import engine.server.characters.relations;
import std.algorithm : canFind, count, countUntil, filter, find, remove, sort;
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
    private RunArea[MissionId][ulong] done; /// where each account did it first
    private Bond[Pair] bonds;
    private bool[Report] changes;           /// receipts of items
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

    /// A character without asking for it. For tests also with the name of another one.
    void add(ulong account, string name, ClassId class_ = ClassId.init)
    in (account)
    {
        characters[account] = Character(name, class_, 0, ++lastCharacter);
        names.require(name.toLower, account);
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

    /// All lines or none, as the database does it.
    private Result change(ref Goods goods, const Request request, ref string fault)
    {
        const receipt = Report(runs, request.number);
        const asked = &request.change;
        if (receipt in changes || asked.cause && goods.firsts.canFind(asked.cause))
            return Result.already;
        fault = problemOf(*asked);
        Item[] items = goods.items.dup;
        ulong last = lastItem;
        foreach (ref line; asked.lines)
        {
            const at = line.before.count ? items.countUntil(line.before) : -1;
            if (line.before.count && at < 0)
                fault = text("item ", line.before.id, " is not as it was said to be");
            if (fault.length)
                return Result.already;
            if (at < 0)
                items ~= Item(++last, line.after.tupleof[1 .. $]);
            else if (line.after.count)
                items[at] = line.after;
            else
                items = items.remove(at);
        }
        foreach (i, ref one; items)
            foreach (ref other; items[0 .. i])
                if (one.spot == other.spot && one.spot.box != Box.waiting)
                    fault = text("items ", other.id, " and ", one.id, " are in the same place");
        if (fault.length)
            return Result.already;
        lastItem = last;
        changes[receipt] = true;
        goods.items = items;
        const(LookId)[] looks = goods.looks;
        foreach (look; asked.looks)
            if (!looks.canFind(look))
                looks ~= look;
        goods.looks = looks.dup.sort!((a, b) => a.value < b.value).release;
        if (asked.cause)
            goods.firsts = (goods.firsts.dup ~ asked.cause).sort.release;
        return Result.done;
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
            answer.known = knownBy(request.account);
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
        case Request.Kind.play:
            if (auto character = request.account in characters)
                character.class_ = request.class_;
            else
                answer.fault = text("account ", request.account, " has no character");
            break;
        case Request.Kind.keep:
            if (auto character = request.account in characters)
                character.kept = request.kept;
            else
                answer.fault = text("account ", request.account, " has no character");
            break;
        case Request.Kind.items:
        case Request.Kind.set:
            if (auto character = request.account in characters)
            {
                if (request.kind == Request.Kind.set)
                    character.goods.sets = with_(character.goods.sets, request.set);
                else
                    answer.result = change(character.goods, request, answer.fault);
                answer.character = *character;
            }
            else
                answer.fault = text("account ", request.account, " has no character");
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
                    if (request.mission !in *own)
                    {
                        (*own)[request.mission] = request.end.area;
                        characters[part.account].done ~= request.mission;
                    }
                    answer.isNew ~= (*own)[request.mission] == request.end.area;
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
            break;
        }
        fresh ~= answer;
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

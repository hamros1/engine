/// Records that are gone when the server stops. They can be given to a second Characters, as a database is to a second start.
module engine.server.characters.memory;

import engine.game.defs : ClassId;
import engine.game.talks : MissionDone, MissionId;
import engine.protocol.social : SocialResult;
import engine.server.characters.matches : countsForRating;
import engine.server.characters.rating : afterMatch;
import engine.server.characters.records;
import engine.server.characters.relations;
import engine.server.characters.worlds : WorldMemory;
import std.algorithm : canFind, count, filter, find, map, sort;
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
        case Request.Kind.world:
            if (request.account in characters)
                answer.world = worlds.answer(request.world, (ulong account) => characters[account].name);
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

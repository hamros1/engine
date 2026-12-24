/// The end of a match in PostgreSQL: the match, who was in it, how many each has played, and their ratings. All of it in the transaction of whoever calls.
module engine.server.characters.matches;

import engine.server.characters.records;
import engine.server.characters.rating : afterMatch;
import engine.store;
import std.algorithm : makeIndex, map;
import std.array : array;
import std.conv : text;
import std.format : format;

package enum ubyte noSide = 255;                // the winner of a match that nobody won

/// Whether anybody's rating follows from it.
package bool countsForRating(const AreaEnd end) @safe
{
    return end.rated && end.winner != noSide;
}

package StoreException nobody(ulong account)
{
    return new StoreException(Trouble.refused, text("account ", account, " has no character"));
}

/// Every size that they have one for.
package Rating[] ratingsOf(Database database, ulong account)
{
    const rows = database.run("select size, rating, deviation, played, won from ratings join players using (account) where auth_account = $1 order by size", account);
    Rating[] all;
    foreach (i; 0 .. rows.length)
    {
        const rating = rows.get!double(i, 1);
        all ~= Rating(rows.get!ubyte(i, 0), Strength(rating, rows.get!double(i, 2)), rating, rows.get!uint(i, 3), rows.get!uint(i, 4));
    }
    return all;
}

/// Told again it writes nothing, and gives the same answer.
package void saveMatch(Database database, const Request request, ref Answer answer)
{
    const end = request.end;
    const run = end.area.run, area = end.area.area;
    answer.result = Result.already;
    answer.played = null;
    answer.ratings = null;
    const isNew = database.run("insert into matches (run, area, size, rated, winner) values ($1, $2, $3, $4, nullif($5::integer, 255)) on conflict do nothing",
        run, area, end.size, end.rated, end.winner).changed > 0;
    foreach (ref part; end.parts)
    {
        const isFirst = database.run("insert into receipts (run, area, account) select $1::integer, $2::integer, account from players where auth_account = $3 on conflict do nothing",
            run, area, part.account).changed > 0;
        if (isFirst)
        {
            answer.result = Result.done;
            database.run("insert into match_players (run, area, account, side, class) select $1::integer, $2::integer, account, $4::smallint, $5::integer from players where auth_account = $3",
                run, area, part.account, part.side, part.class_.value);
        }
        const rows = isFirst ? database.run("update characters set matches_played = matches_played + 1 where account = (select account from players where auth_account = $1) returning matches_played", part.account)
            : database.run("select matches_played from characters join players using (account) where auth_account = $1", part.account);
        if (!rows.length)
            throw nobody(part.account);
        answer.played ~= rows.get!uint(0, 0);
    }
    if (isNew && end.rated)
        rate(database, request);
    if (countsForRating(end))
        foreach (ref part; end.parts)
        {
            const rows = database.run("select r.rating, deviation, played, won, coalesce(rating_before, r.rating) from ratings r join players using (account)
                left join match_players m on m.account = r.account and run = $3::integer and area = $4::integer where auth_account = $1 and size = $2::smallint", part.account, end.size, run, area);
            answer.ratings ~= Rating(end.size, Strength(rows.get!double(0, 0), rows.get!double(0, 1)), rows.get!double(0, 4), rows.get!uint(0, 2), rows.get!uint(0, 3));
        }
}

/// All are read before any is written, and their rows locked in the order of the accounts.
private void rate(Database database, const Request request)
{
    const end = request.end;
    auto order = new size_t[](end.parts.length);
    end.parts.makeIndex!((ref a, ref b) => a.account < b.account)(order);
    auto before = new Strength[](end.parts.length);
    foreach (i; order)
    {
        const rows = database.run("select rating, deviation from ratings join players using (account) where auth_account = $1 and size = $2::smallint for update of ratings", end.parts[i].account, end.size);
        before[i] = rows.length ? Strength(rows.get!double(0, 0), rows.get!double(0, 1)) : Strength(request.rules.start, request.rules.startDeviation);
    }
    const now = afterMatch(before, end.parts.map!(part => part.side).array, end.winner, request.rules.leastDeviation);
    foreach (i; order)
    {
        const account = end.parts[i].account;
        database.run("update match_players set rating_before = $4::double precision, rating_after = $5::double precision
            where run = $1 and area = $2 and account = (select account from players where auth_account = $3)", end.area.run, end.area.area, account, exact(before[i].rating), exact(now[i].rating));
        if (countsForRating(end))
            database.run("insert into ratings (account, size, rating, deviation, played, won) select account, $2::smallint, $3::double precision, $4::double precision, 1, $5::integer from players where auth_account = $1
                on conflict (account, size) do update set rating = excluded.rating, deviation = excluded.deviation, played = ratings.played + 1, won = ratings.won + excluded.won",
                account, end.size, exact(now[i].rating), exact(now[i].deviation), end.parts[i].side == end.winner ? 1 : 0);
    }
}

/// With every digit that it has, so that it is read back as it was.
private string exact(double number)
{
    return format!"%.17g"(number);
}

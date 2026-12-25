/// Levels in PostgreSQL. Everything here runs inside the transaction of its request.
module engine.server.characters.leveltables;

import engine.game.defs : ClassId;
import engine.server.characters.levels;
import engine.server.characters.records : RunArea;
import engine.server.levelrows : ExperienceSourceId;
import engine.store;
import std.algorithm : map;
import std.conv : text;

final class LevelTables : LevelShelf
{
    private Database database;
    private ulong[ulong] numbers;           /// in this database, by account

    this(Database database)
    {
        this.database = database;
    }

    bool isThere(ulong account)
    {
        const own = database.run("select account from characters join players using (account) where auth_account = $1 for update of characters", account);
        if (own.length)
            numbers[account] = own.get!ulong(0, 0);
        return own.length > 0;
    }

    const(ClassLevel)[] levels(ulong account)
    {
        return levelsOf(database, numbers[account]);
    }

    /// Own: their number in this database.
    static const(ClassLevel)[] levelsOf(Database database, ulong own)
    {
        ClassLevel[] all;
        const rows = database.run("select class, experience, rest, floor(extract(epoch from greatest(now() - at, interval '0')) / 3600)::integer from class_levels where account = $1 order by class", own);
        foreach (i; 0 .. rows.length)
            all ~= ClassLevel(ClassId(rows.get!uint(i, 0)), rows.get!uint(i, 1), rows.get!uint(i, 2), rows.get!uint(i, 3));
        return all;
    }

    bool receipt(RunArea area, ulong account, out Earned before)
    {
        const row = database.run("select base, less, second, rested, rival, helping, before, after, rest from experience_gained where run = $1::integer and area = $2::integer and account = $3",
            area.run, area.area, numbers[account]);
        if (!row.length)
            return false;
        before.base = row.get!uint(0, 0);
        before.less = cast(Less) row.get!ubyte(0, 1);
        foreach (i, ref extra; before.extras)
            extra = row.get!uint(0, 2 + i);
        before.before = row.get!uint(0, 6);
        before.after = row.get!uint(0, 7);
        before.rest = row.get!uint(0, 8);
        return true;
    }

    void keepReceipt(RunArea area, ExperienceSourceId source, const Taker taker, const Earned earned)
    {
        database.run("insert into experience_gained (run, area, account, source, class, side, won, base, less, second, rested, rival, helping, before, after, rest)
            values ($1::integer, $2::integer, $3, $4::integer, $5::integer, $6::integer, $7::boolean, $8::integer, $9::integer, $10::integer, $11::integer, $12::integer, $13::integer, $14::integer, $15::integer, $16::integer)",
            area.run, area.area, numbers[taker.account], source.value, taker.class_.value, taker.side, taker.isWon, earned.base, cast(int) earned.less,
            earned.extras[Extra.second], earned.extras[Extra.rested], earned.extras[Extra.rival], earned.extras[Extra.helping], earned.before, earned.after, earned.rest);
    }

    void keep(ulong account, ClassId class_, uint experience, uint rest)
    {
        database.run("insert into class_levels (account, class, experience, rest) values ($1, $2::integer, $3::integer, $4::integer)
            on conflict (account, class) do update set experience = excluded.experience, rest = excluded.rest, at = now()", numbers[account], class_.value, experience, rest);
    }

    const(Met)[] met(ulong account, const ulong[] others, ExperienceSourceId source, uint hours)
    {
        const rows = database.run("select auth_account, count(mine.run) filter (where mine.source = $3::integer and mine.at > now() - make_interval(hours => $4::integer)),
                coalesce((array_agg(theirs.won order by mine.at desc, mine.run desc, mine.area desc) filter (where theirs.won <> mine.won))[1], false)
            from players p left join experience_gained theirs on theirs.account = p.account left join experience_gained mine
                on mine.run = theirs.run and mine.area = theirs.area and mine.side <> theirs.side and mine.account = $1
            where auth_account = any ($2::bigint[]) group by auth_account order by auth_account",
            numbers[account], text("{", others.map!(one => one.text).joined, "}"), source.value, hours);
        Met[] all;
        foreach (i; 0 .. rows.length)
            all ~= Met(rows.get!ulong(i, 0), rows.get!uint(i, 1), rows.get(i, 2) == "t");
        return all;
    }

    uint wins(ulong account, ClassId class_, const ExperienceSourceId[] sources, uint hours)
    {
        return database.run("select count(*) from experience_gained where account = $1 and class = $2::integer and won and base > 0 and source = any ($3::integer[]) and at > now() - make_interval(hours => $4::integer)",
            numbers[account], class_.value, text("{", sources.map!(one => one.value.text).joined, "}"), hours).get!uint(0, 0);
    }
}

private string joined(R)(R words)
{
    import std.array : join;
    return words.join(",");
}

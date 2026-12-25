/// Deeds in PostgreSQL. Everything here runs inside the transaction of its request.
module engine.server.characters.deedtables;

import engine.game.deeds : FormFight, FormKey, FormStanding;
import engine.game.talks : MissionId;
import engine.server.characters.deeds;
import engine.server.characters.records : RunArea;
import engine.store;

final class DeedTables : DeedShelf
{
    private Database database;
    private const uint run;
    private ulong[ulong] numbers;           /// in this database, by account

    /// Run: the number of this start, for what is bought.
    this(Database database, uint run)
    {
        this.database = database;
        this.run = run;
    }

    /// Nobody else changes anything of them until the transaction is over.
    bool isThere(ulong account)
    {
        const own = database.run("select account from characters join players using (account) where auth_account = $1 for update of characters", account);
        if (own.length)
            numbers[account] = own.get!ulong(0, 0);
        return own.length > 0;
    }

    /// Also of somebody who was not asked for by isThere: whoever loses a piece.
    ulong numberOf(ulong account)
    {
        if (account !in numbers && !isThere(account))
            throw new StoreException(Trouble.refused, "a holder has no character");
        return numbers[account];
    }

    DeedBook book(ulong account)
    {
        return bookOf(database, numberOf(account));
    }

    /// Own: their number in this database.
    static DeedBook bookOf(Database database, ulong own)
    {
        DeedBook book;
        const forms = database.run("select mission, form, w.account is not null, coalesce(golden, false), coalesce(best_ms, 0), coalesce(friends, 0), coalesce(marks, 0)
            from (select * from forms_won where account = $1) w full join (select * from deed_marks where account = $1) m using (mission, form) order by mission, form", own);
        foreach (i; 0 .. forms.length)
            book.forms ~= FormStanding(keyIn(forms, i, 0), isTrue(forms, i, 2), isTrue(forms, i, 3), forms.get!uint(i, 4), forms.get!ubyte(i, 5), forms.get!uint(i, 6));
        const titles = database.run("select title, mission, form, friends from titles_known where account = $1 order by title", own);
        const vows = database.run("select title, vow, friends from title_vows where account = $1 order by title, at, vow", own);
        foreach (i; 0 .. titles.length)
        {
            TitleKnown one = {title: titles.get!uint(i, 0), key: keyIn(titles, i, 1), friends: titles.get!ubyte(i, 3)};
            foreach (j; 0 .. vows.length)
                if (vows.get!uint(j, 0) == one.title)
                    one.vows ~= VowKnown(vows.get!uint(j, 1), vows.get!ubyte(j, 2));
            book.titles ~= one;
        }
        book.items = numbersIn(database.run("select item from deed_items where account = $1 order by item", own));
        const worn = database.run("select title, vow, shadow, sign from deeds_worn where account = $1", own);
        if (worn.length)
            book.worn = WornDeeds(worn.get!uint(0, 0), worn.get!uint(0, 1), worn.get!uint(0, 2), worn.get!uint(0, 3));
        return book;
    }

    const(FormRecord)[] records()
    {
        FormRecord[] all;
        const rows = database.run("select mission, form, coalesce(auth_account, 0), coalesce(c.name, ''), coalesce(ms, 0)
            from first_wins full join sole_holders h using (mission, form) left join characters c on c.account = h.account left join players p on p.account = h.account order by mission, form");
        const names = database.run("select mission, form, name from first_winners join characters using (account) order by mission, form, name_key");
        foreach (i; 0 .. rows.length)
        {
            FormRecord one = {key: keyIn(rows, i, 0), holder: rows.get!ulong(i, 2), holderName: rows.get(i, 3), holderMs: rows.get!uint(i, 4)};
            foreach (j; 0 .. names.length)
                if (keyIn(names, j, 0) == one.key)
                    one.first ~= names.get(j, 2);
            all ~= one;
        }
        return all;
    }

    bool receipt(RunArea area, ulong account, out Fought before)
    {
        const row = database.run("select marks, for_helping, is_new, is_golden, is_better, is_best, is_first, is_done, coalesce(auth_account, 0),
            (select count(*) from missions_done d where d.account = f.account and d.mission = f.mission)
            from form_fights f left join players p on p.account = f.loser where run = $1::integer and area = $2::integer and f.account = $3",
            area.run, area.area, numberOf(account));
        if (!row.length)
            return false;
        before.gain.marks = row.get!uint(0, 0);
        before.gain.forHelping = row.get!uint(0, 1);
        before.gain.isNew = isTrue(row, 0, 2);
        before.gain.isGolden = isTrue(row, 0, 3);
        before.gain.isBetter = isTrue(row, 0, 4);
        before.isBest = isTrue(row, 0, 5);
        before.isFirst = isTrue(row, 0, 6);
        before.isDone = isTrue(row, 0, 7);
        before.loser = row.get!ulong(0, 8);
        before.times = row.get!uint(0, 9);
        return true;
    }

    void keepReceipt(RunArea area, ulong account, const FormFight how, const Fought fought)
    {
        const gain = fought.gain;
        database.run("insert into form_fights (run, area, account, mission, form, won, took_ms, players, marks, for_helping, is_new, is_golden, is_better, is_best, is_first, is_done, loser)
            values ($1::integer, $2::integer, $3, $4::integer, $5::integer, $6::boolean, $7::integer, $8::integer, $9::integer, $10::integer, $11::boolean, $12::boolean, $13::boolean, $14::boolean, $15::boolean, $16::boolean, nullif($17::bigint, 0))",
            area.run, area.area, numberOf(account), how.key.mission.value, how.key.form, how.isWon, how.tookMs, how.players, gain.marks, gain.forHelping,
            gain.isNew, gain.isGolden, gain.isBetter, fought.isBest, fought.isFirst, fought.isDone, fought.loser ? numberOf(fought.loser) : 0);
    }

    void keep(ulong account, const FormStanding one, RunArea area)
    {
        const own = numberOf(account), mission = one.key.mission.value;
        if (one.isWon)
            database.run("insert into forms_won (account, mission, form, golden, best_ms, friends, run, area) values ($1, $2::integer, $3::integer, $4::boolean, nullif($5::integer, 0), $6::integer, $7::integer, $8::integer)
                on conflict (account, mission, form) do update set golden = excluded.golden, best_ms = excluded.best_ms", own, mission, one.key.form, one.withVow, one.bestMs, one.friends, area.run, area.area);
        database.run("insert into deed_marks (account, mission, form, marks) values ($1, $2::integer, $3::integer, $4::integer) on conflict (account, mission, form) do update set marks = excluded.marks",
            own, mission, one.key.form, one.marks);
    }

    void keepTitle(ulong account, uint title, FormKey key, ubyte friends)
    {
        database.run("insert into titles_known (account, title, mission, form, friends) values ($1, $2::integer, $3::integer, $4::integer, $5::integer) on conflict do nothing",
            numberOf(account), title, key.mission.value, key.form, friends);
    }

    void keepVow(ulong account, uint title, const VowKnown vow, RunArea area)
    {
        database.run("insert into title_vows (account, title, vow, friends, run, area) values ($1, $2::integer, $3::integer, $4::integer, $5::integer, $6::integer) on conflict do nothing",
            numberOf(account), title, vow.vow, vow.friends, area.run ? area.run : run, area.area);
    }

    const(uint)[] vowsFrom(ulong account, RunArea area)
    {
        return numbersIn(database.run("select distinct vow from title_vows where account = $1 and run = $2::integer and area = $3::integer order by vow", numberOf(account), area.run, area.area));
    }

    void keepWorn(ulong account, const WornDeeds worn)
    {
        database.run("insert into deeds_worn (account, title, vow, shadow, sign) values ($1, $2::integer, $3::integer, $4::integer, $5::integer)
            on conflict (account) do update set title = excluded.title, vow = excluded.vow, shadow = excluded.shadow, sign = excluded.sign",
            numberOf(account), worn.title, worn.vow, worn.shadow, worn.sign);
    }

    bool keepItem(ulong account, uint item, RunArea area, ulong request)
    {
        return database.run("insert into deed_items (account, item, run, area, request) values ($1, $2::integer, $3::integer, nullif($4::integer, 0), nullif($5::bigint, 0)) on conflict do nothing",
            numberOf(account), item, area.run ? area.run : run, area.area, request).changed > 0;
    }

    void dropItem(ulong account, uint item)
    {
        database.run("delete from deed_items where account = $1 and item = $2::integer", numberOf(account), item);
    }

    const(uint)[] itemsFrom(ulong account, RunArea area)
    {
        return numbersIn(database.run("select item from deed_items where account = $1 and run = $2::integer and area = $3::integer order by item", numberOf(account), area.run, area.area));
    }

    bool isBoughtBy(ulong account, uint item, ulong request)
    {
        return database.run("select 1 from deed_items where account = $1 and item = $2::integer and run = $3::integer and request = $4::bigint", numberOf(account), item, run, request).length > 0;
    }

    bool keepDone(ulong account, MissionId mission, RunArea area, out uint times)
    {
        const own = numberOf(account);
        times = database.run("select count(*) from missions_done where account = $1 and mission = $2::integer", own, mission.value).get!uint(0, 0) + 1;
        database.run("insert into missions_done (account, mission, run, area) values ($1, $2::integer, $3::integer, $4::integer) on conflict do nothing", own, mission.value, area.run, area.area);
        return times == 1;
    }

    bool isFirst(FormKey key, RunArea area, const ulong[] accounts)
    {
        // Whoever else inserts it at this moment is waited for, and then this one is not the first
        if (!database.run("insert into first_wins (mission, form, run, area) values ($1::integer, $2::integer, $3::integer, $4::integer) on conflict do nothing",
            key.mission.value, key.form, area.run, area.area).changed)
            return false;
        foreach (account; accounts)
            database.run("insert into first_winners (mission, form, account) values ($1::integer, $2::integer, $3)", key.mission.value, key.form, numberOf(account));
        return true;
    }

    bool becomesHolder(FormKey key, RunArea area, ulong account, uint ms, out ulong before)
    {
        const own = numberOf(account);
        if (database.run("insert into sole_holders (mission, form, account, ms, run, area) values ($1::integer, $2::integer, $3, $4::integer, $5::integer, $6::integer) on conflict do nothing",
            key.mission.value, key.form, own, ms, area.run, area.area).changed)
            return true;
        // There is one, and from here on nobody else can change who it is
        const old = database.run("select auth_account, ms from sole_holders join players using (account) where mission = $1::integer and form = $2::integer for update of sole_holders",
            key.mission.value, key.form);
        if (ms >= old.get!uint(0, 1))
            return false;
        before = old.get!ulong(0, 0);
        database.run("update sole_holders set account = $3, ms = $4::integer, run = $5::integer, area = $6::integer, at = now() where mission = $1::integer and form = $2::integer",
            key.mission.value, key.form, own, ms, area.run, area.area);
        return true;
    }

    bool isHolder(FormKey key, ulong account)
    {
        return database.run("select 1 from sole_holders where mission = $1::integer and form = $2::integer and account = $3 for update", key.mission.value, key.form, numberOf(account)).length > 0;
    }

    bool pay(ulong account, FormKey key, uint marks)
    {
        return database.run("update deed_marks set marks = marks - $4::integer where account = $1 and mission = $2::integer and form = $3::integer and marks >= $4::integer",
            numberOf(account), key.mission.value, key.form, marks).changed > 0;
    }

    Census census()
    {
        Census all = {people: database.run("select count(*) from characters").get!ulong(0, 0)};
        const forms = database.run("select mission, form, count(*), count(*) filter (where golden) from forms_won group by mission, form order by mission, form");
        foreach (i; 0 .. forms.length)
            all.forms ~= FormCount(keyIn(forms, i, 0), forms.get!ulong(i, 2), forms.get!ulong(i, 3));
        all.titles = counted(database.run("select title, count(*) from titles_known group by title order by title"));
        all.golden = counted(database.run("select title, count(distinct account) from title_vows group by title order by title"));
        all.items = counted(database.run("select item, count(*) from deed_items group by item order by item"));
        return all;
    }
}

/// PostgreSQL writes t and f.
private bool isTrue(const Rows rows, size_t row, size_t column)
{
    return rows.get(row, column) == "t";
}

private FormKey keyIn(const Rows rows, size_t row, size_t column)
{
    return FormKey(MissionId(rows.get!uint(row, column)), rows.get!ubyte(row, column + 1));
}

private uint[] numbersIn(const Rows rows)
{
    uint[] all;
    foreach (i; 0 .. rows.length)
        all ~= rows.get!uint(i, 0);
    return all;
}

private ThingCount[] counted(const Rows rows)
{
    ThingCount[] all;
    foreach (i; 0 .. rows.length)
        all ~= ThingCount(rows.get!uint(i, 0), rows.get!ulong(i, 1));
    return all;
}

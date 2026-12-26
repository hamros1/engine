/// Records in PostgreSQL. Each change is one transaction, on the thread of its store.
module engine.server.characters.tables;

import engine.core.log : Log;
import engine.game.defs : ClassId, TalentId;
import engine.game.spiritdefs : Ground;
import engine.game.spirits : Worn;
import engine.game.talks : MissionDone, MissionId, TalkId;
import engine.protocol.social : SocialResult;
import engine.server.characters.deedtables;
import engine.server.characters.matches : nobody, ratingsOf, saveMatch;
import engine.server.characters.leveltables;
import engine.server.characters.owned : goodsOf, keepSet, OwnedWithin;
import engine.server.characters.records;
import engine.server.characters.relations;
import engine.server.characters.worlds : answerWorld;
import engine.store;
import std.uni : toLower;

package(engine.server) immutable SchemaStep[] schema = [SchemaStep(1, import("0001_first.sql")), SchemaStep(2, import("0002_logins.sql")), SchemaStep(3, import("0003_vows.sql")),
    SchemaStep(4, import("0004_relations.sql")), SchemaStep(5, import("0005_missions.sql")), SchemaStep(6, import("0006_kept.sql")),
    SchemaStep(7, import("0007_matches.sql")), SchemaStep(8, import("0008_each_win.sql")), SchemaStep(9, import("0009_worlds.sql")),
    SchemaStep(10, import("0010_items.sql")), SchemaStep(11, import("0011_deeds.sql")), SchemaStep(12, import("0012_choices.sql")),
    SchemaStep(13, import("0013_levels.sql")), SchemaStep(14, import("0014_forge.sql")), SchemaStep(15, import("0015_heard.sql"))];

final class Tables : Records
{
    private Store!(const Request, Answer) store;
    private ulong asked, given, upTo;       /// requests, answers, and the requests that may be answered in this taking
    private bool taking;
    // on the other thread, or before there is one
    private bool begun;
    private uint run;
    private int serving;                /// the process at the other end of the last connection that had the lock, and when that began
    private string servingSince;

    /// Throws when there is no such database, when it does not fit this program, or when another server has it.
    this(const Address address, const Log log, Tap tap = null)
    {
        store = new Store!(const Request, Answer)(address, &prepare, &answered, log, tap);
    }

    void ask(const Request request)
    {
        asked++;
        store.give(request);
    }

    /// Throws when another server has taken the database over, also when nothing was asked.
    bool next(out Answer answer)
    {
        if (!taking)
        {
            taking = true;
            upTo = asked;
        }
        if (given == upTo)
        {
            taking = false;
            store.check();
            return false;
        }
        if (!store.take(answer))
            return taking = false;
        given++;
        return true;
    }

    /// The last thing that is done with it. False if the database did not let go in time.
    bool close()
    {
        return store.close();
    }

    private void prepare(Database database)
    {
        if (!database.lock("engine server"))
        {
            if (!begun)
                throw new StoreException(Trouble.over, "another server is running on this database");
            checkNewest(database);
            // On a line that went silent PostgreSQL may not know for hours that nobody is there. Its number alone could be somebody else's by now
            database.run("select pg_terminate_backend(pid) from pg_stat_activity where pid = $1 and backend_start::text = $2", serving, servingSince);
            throw new StoreException(Trouble.lost, "the old connection still has the lock");
        }
        serving = database.process;
        servingSince = database.run("select backend_start::text from pg_stat_activity where pid = pg_backend_pid()").get(0, 0);
        bringUp(database, schema);
        checkNewest(database);
        begun = true;
    }

    private void checkNewest(Database database)
    {
        if (run && database.run("select max(run) from server_runs").get!uint(0, 0) != run)
            throw new StoreException(Trouble.over, "another server has taken this database over");
    }

    private Answer answered(Database database, const Request request)
    {
        Answer answer = {request: request};
        try
            database.transaction({
                checkNewest(database);
                if (request.earned.takers.length)
                {
                    ulong stranger;
                    answer.earned = earn(new LevelTables(database), request.earned, stranger);
                    if (stranger)
                        throw nobody(stranger);
                }
                final switch (request.kind)
                {
                case Request.Kind.earned:
                    break;
                case Request.Kind.levels:
                    answer.earned.levels = [LevelsOf(request.account, LevelTables.levelsOf(database, ownOf(database, request.account)))];
                    break;
                case Request.Kind.run:
                    answer.run = database.run("insert into server_runs default values returning run").get!uint(0, 0);
                    break;
                case Request.Kind.look:
                    answer.character = characterOf(database, request.account);
                    answer.known = knownBy(database, request.account);
                    answer.ratings = ratingsOf(database, request.account);
                    break;
                case Request.Kind.relate:
                    relate(database, request, answer);
                    break;
                case Request.Kind.report:
                    if (!database.run("insert into reports (account, other, lines, run, request) select a.account, o.account, $3::text, $4::integer, $5::bigint from players a, players o
                            where a.auth_account = $1 and o.auth_account = $2 on conflict do nothing", request.account, request.other, request.lines, run, request.number).changed
                        && !database.run("select 1 from reports where run = $1::integer and request = $2::bigint", run, request.number).length)
                        throw nobody(request.account);
                    break;
                case Request.Kind.deeds:
                    ulong none;
                    auto given = new OwnedWithin(database, run, request.number);
                    answer.deed = settle(new DeedTables(database, run), given, request.account, request.number, request.deed, none);
                    if (none)
                        throw nobody(none);
                    answer.goods = given.finish;
                    break;
                case Request.Kind.create:
                    answer.made = create(database, request);
                    answer.character = characterOf(database, request.account);
                    break;
                case Request.Kind.play:
                    if (!database.run("update characters set class = $2, last_seen_at = now() where account = (select account from players where auth_account = $1)", request.account, request.class_.value).changed)
                        throw nobody(request.account);
                    break;
                case Request.Kind.keep:
                    keep(database, request);
                    break;
                case Request.Kind.heard:
                    if (!database.run("insert into talks_heard (account, talk) select account, $2::integer from players join characters using (account) where auth_account = $1
                            on conflict (account, talk) do update set talk = excluded.talk", request.account, request.talk.value).changed)
                        throw nobody(request.account);
                    break;
                case Request.Kind.items:
                case Request.Kind.deal:
                    auto within = new OwnedWithin(database, run, request.number);
                    if (request.kind == Request.Kind.items)
                        answer.result = within.change(request.account, request.change);
                    foreach (ref deal; request.deals)
                        deal.takes.type ? within.take(deal.account, deal.takes) : within.change(deal.account, deal.change);
                    answer.goods = within.finish;
                    break;
                case Request.Kind.set:
                    const own = ownOf(database, request.account);
                    keepSet(database, own, request.set);
                    answer.goods = [GoodsOf(request.account, goodsOf(database, own))];
                    break;
                case Request.Kind.matchEnded:
                    saveMatch(database, request, answer);
                    break;
                case Request.Kind.world:
                    answer.world = answerWorld(database, request.world);
                    break;
                case Request.Kind.missionWon:
                    keepDone(database, request, answer);
                    break;
                }
            });
        catch (StoreException problem)
        {
            if (problem.trouble != Trouble.refused)
                throw problem;
            Answer refused = {request: request, fault: problem.msg};
            return refused;
        }
        if (request.kind == Request.Kind.run)
            run = answer.run;
        return answer;
    }
}

private Character characterOf(Database database, ulong account)
{
    const rows = database.run("select name, class, id, matches_played, account from characters join players using (account) where auth_account = $1", account);
    if (!rows.length)
        return Character.init;
    auto character = Character(rows.get(0, 0), ClassId(rows.get!uint(0, 1)), 0, rows.get!ulong(0, 2), rows.get!uint(0, 3));
    const kept = database.run("select talent from talents_kept join players using (account) where auth_account = $1 order by talent", account);
    foreach (i; 0 .. kept.length)
        character.kept ~= TalentId(kept.get!uint(i, 0));
    const worn = database.run("select class, ground, talent from choices_kept join players using (account) where auth_account = $1 order by class, ground, talent", account);
    Worn[] choices;
    foreach (i; 0 .. worn.length)
    {
        const class_ = ClassId(worn.get!uint(i, 0)), ground = cast(Ground) worn.get!uint(i, 1);
        if (!choices.length || choices[$ - 1].class_ != class_ || choices[$ - 1].ground != ground)
            choices ~= Worn(class_, ground);
        choices[$ - 1].all ~= TalentId(worn.get!uint(i, 2));
    }
    character.worn = choices;
    const done = database.run("select mission, count(*) from missions_done join players using (account) where auth_account = $1 group by mission order by min(at), mission", account);
    foreach (i; 0 .. done.length)
        character.done ~= MissionDone(MissionId(done.get!uint(i, 0)), done.get!uint(i, 1));
    const heard = database.run("select talk from talks_heard where account = $1 order by talk", rows.get!ulong(0, 4));
    foreach (i; 0 .. heard.length)
        character.heard ~= TalkId(heard.get!uint(i, 0));
    character.goods = goodsOf(database, rows.get!ulong(0, 4));
    character.deeds = DeedTables.bookOf(database, rows.get!ulong(0, 4));
    character.levels = LevelTables.levelsOf(database, rows.get!ulong(0, 4));
    return character;
}

/// The whole choice at once, so that the second time nothing changes.
private void keep(Database database, const Request request)
{
    const own = database.run("select account from players join characters using (account) where auth_account = $1", request.account);
    if (!own.length)
        throw nobody(request.account);
    database.run("delete from talents_kept where account = $1", own.get!ulong(0, 0));
    foreach (id; request.kept)
        database.run("insert into talents_kept (account, talent) values ($1, $2::integer)", own.get!ulong(0, 0), id.value);
    database.run("delete from choices_kept where account = $1", own.get!ulong(0, 0));
    foreach (ref one; request.worn)
        foreach (id; one.all)
            database.run("insert into choices_kept (account, class, ground, talent) values ($1, $2::integer, $3::integer, $4::integer)", own.get!ulong(0, 0), one.class_.value, uint(one.ground), id.value);
}

/// One row for each win. The first time is the earliest, also when the same news comes twice.
private void keepDone(Database database, const Request request, ref Answer answer)
{
    answer.isNew = null;
    answer.times = null;
    foreach (ref part; request.end.parts)
    {
        const own = database.run("select account from players join characters using (account) where auth_account = $1", part.account);
        if (!own.length)
            throw nobody(part.account);
        database.run("insert into missions_done (account, mission, run, area) values ($1, $2::integer, $3::integer, $4::integer) on conflict do nothing",
            own.get!ulong(0, 0), request.mission.value, request.end.area.run, request.end.area.area);
        const wins = database.run("select run, area from missions_done where account = $1 and mission = $2::integer order by at, run, area", own.get!ulong(0, 0), request.mission.value);
        answer.isNew ~= RunArea(wins.get!uint(0, 0), wins.get!uint(0, 1)) == request.end.area;
        answer.times ~= cast(uint) wins.length;
    }
}

private Made create(Database database, const Request request)
{
    const key = request.name.toLower;
    const known = database.run("select name_key from characters join players using (account) where auth_account = $1", request.account);
    if (known.length)
        return known.get(0, 0) == key ? Made.done : Made.hasOne;
    database.run("insert into players (auth_account) values ($1) on conflict do nothing", request.account);
    return database.run("insert into characters (account, name, name_key, class) select account, $2::text, $3::text, $4::integer from players where auth_account = $1 on conflict (name_key) do nothing",
        request.account, request.name, key, request.class_.value).changed ? Made.done : Made.nameTaken;
}

/// Everybody to whom there is a row in either direction.
private Known[] knownBy(Database database, ulong account)
{
    const rows = database.run("with me as (select account from players where auth_account = $1),
        others as (select other as account from relations where account = (select account from me) union select account from relations where other = (select account from me))
        select auth_account, name, coalesce(mine.kind, 0), coalesce(theirs.kind, 0) from others join players using (account) join characters using (account)
        left join relations mine on mine.account = (select account from me) and mine.other = others.account
        left join relations theirs on theirs.other = (select account from me) and theirs.account = others.account order by name_key", account);
    Known[] all;
    foreach (i; 0 .. rows.length)
        all ~= Known(rows.get!ulong(i, 0), rows.get(i, 1), Tie(cast(Bond) rows.get!int(i, 2), cast(Bond) rows.get!int(i, 3)));
    return all;
}

private void relate(Database database, const Request request, ref Answer answer)
{
    const own = database.run("select account from players join characters using (account) where auth_account = $1", request.account);
    if (!own.length)
        throw nobody(request.account);
    const found = database.run("select account, auth_account, name from characters join players using (account) where name_key = $1", request.name.toLower);
    if (!found.length || found.get!ulong(0, 1) == request.account)
    {
        answer.social = found.length ? SocialResult.yourself : SocialResult.notFound;
        return;
    }
    const me = own.get!ulong(0, 0), other = found.get!ulong(0, 0);
    Bond bond(ulong from, ulong to)
    {
        const row = database.run("select kind from relations where account = $1 and other = $2", from, to);
        return row.length ? cast(Bond) row.get!int(0, 0) : Bond.none;
    }
    void keep(ulong from, ulong to, Bond before, Bond after)
    {
        if (after == before)
            return;
        if (after == Bond.none)
            database.run("delete from relations where account = $1 and other = $2", from, to);
        else
            database.run("insert into relations (account, other, kind) values ($1, $2, $3::integer) on conflict (account, other) do update set kind = excluded.kind, since = now()", from, to, cast(int) after);
    }
    const crowd = database.run("select count(*) filter (where account = $1 and kind in (1, 2)), count(*) filter (where account = $1 and kind = 3), count(*) filter (where other = $2 and kind = 1)
        from relations where account = $1 or other = $2", me, other);
    const before = Tie(bond(me, other), bond(other, me));
    Tie tie = before;
    answer.social = decide(request.wish, tie, Crowd(crowd.get!ulong(0, 0), crowd.get!ulong(0, 1), crowd.get!ulong(0, 2)));
    keep(me, other, before.mine, tie.mine);
    keep(other, me, before.theirs, tie.theirs);
    answer.known = [Known(found.get!ulong(0, 1), found.get(0, 2), tie)];
}

/// Their number in this database.
private ulong ownOf(Database database, ulong account)
{
    const own = database.run("select account from players join characters using (account) where auth_account = $1", account);
    if (!own.length)
        throw nobody(account);
    return own.get!ulong(0, 0);
}

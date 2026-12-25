/// What goes wrong around it: the database, the line, and people who mean harm.
module engine.apps.auth.test.troubles;

import engine.apps.auth.test.support;
import engine.net;
import engine.protocol.authmessages;
import engine.store : StoreException, Trouble;
import std.algorithm : canFind;
import std.conv : text;

unittest // the answer of the database is lost after each commit, so everything is done twice, and comes out the same
{
    import core.atomic : atomicLoad, atomicOp;

    shared int commits;
    shared bool breaks;
    auto office = Office.opened((string sql, bool done) {
        if (sql == "commit" && done && atomicLoad(breaks) && atomicOp!"+="(commits, 1) % 2)
            throw new StoreException(Trouble.lost, "cut by the test");
    });
    if (!office)
        return;
    scope (exit)
        office.close();
    breaks = true;
    const first = made(office, "erna@example.org"), account = office.accountOf(first);
    assert(account);
    const second = ask(office, Login("erna@example.org", good));
    const third = ask(office, Resume(second.session.token));
    assert(third.result == AuthResult.done && office.accountOf(third.session) == account);
    ask(office, Forgot("erna@example.org"));
    assert(ask(office, SetPassword("erna@example.org", "another long password", office.code)).result == AuthResult.done);
    assert(office.look.run("select count(*) from accounts").get(0, 0) == "1" && office.look.run("select count(*) from sessions").get(0, 0) == "1");
    assert(office.mails.length == 2);
}

private bool isAboutCodes;          // of the transaction on this thread

unittest // the answer is lost only after a code was saved, each time once. It is one code and one mail all the same, so the three of an hour are three
{
    import core.atomic : atomicOp;

    shared int lost;
    auto office = Office.opened((string sql, bool done) {
        if (sql == "begin")
            isAboutCodes = false;
        else if (sql.canFind("insert into mail_codes"))
            isAboutCodes = true;
        else if (sql == "commit" && done && isAboutCodes)
        {
            atomicOp!"+="(lost, 1);
            throw new StoreException(Trouble.lost, "cut by the test");
        }
    });
    if (!office)
        return;
    scope (exit)
        office.close();
    made(office, "erna@example.org");
    foreach (_; 0 .. 2)
        assert(ask(office, Forgot("erna@example.org")).result == AuthResult.codeSent);
    assert(ask(office, Forgot("erna@example.org")).result == AuthResult.wait);
    assert(office.mails.length == 3 && lost == 3 && office.look.run("select count(*) from mail_codes").get(0, 0) == "3");
    assert(ask(office, SetPassword("erna@example.org", "another long password", office.code)).result == AuthResult.done);
    // for an address that nobody has it is the same, but for the mail
    foreach (_; 0 .. 3)
        assert(ask(office, Forgot("nobody@example.org")).result == AuthResult.codeSent);
    assert(ask(office, Forgot("nobody@example.org")).result == AuthResult.wait && office.mails.length == 3 && lost == 6);
}

unittest // the line is cut at each moment of a login. Nothing of it stays, and the next try works
{
    auto office = Office.opened;
    if (!office)
        return;
    scope (exit)
        office.close();
    made(office, "erna@example.org");
    foreach (steps; [0, 1, 2, 3, 5, 8, 13, 21, 34, 55, 89])
    {
        auto link = office.connect();
        link.send(Channel.reliable, AuthOpcode.login, bodyOf(Login("erna@example.org", good)));
        foreach (_; 0 .. steps)
        {
            link.flush();
            office.step();
        }
        link.close();
        if (steps == 21)
            office.later();
    }
    office.later();
    assert(ask(office, Login("erna@example.org", good)).result == AuthResult.done);
    foreach (_; 0 .. 100)
        office.step();
    assert(office.door.count == 0);
}

unittest // twenty tries a minute and five new accounts a day from one place
{
    auto office = Office.opened;
    if (!office)
        return;
    scope (exit)
        office.close();
    foreach (i; 0 .. 5)
        assert(ask(office, Register(text("n", i, "@example.org"), good)).result == AuthResult.codeSent);
    const day = ask(office, Register("n5@example.org", good));
    assert(day.result == AuthResult.wait && day.waitMs > 86_300_000 && day.waitMs <= 86_400_000);
    office.later();
    foreach (i; 0 .. 20)
        assert(ask(office, Login(text("m", i, "@example.org"), good)).result == AuthResult.wrongLogin);
    const minute = ask(office, Login("m@example.org", good));
    assert(minute.result == AuthResult.wait && minute.waitMs > 0 && minute.waitMs <= 60_000);
    office.later();
    assert(ask(office, Login("m@example.org", good)).result == AuthResult.wrongLogin);
}

unittest // no password, code, token or ticket is in the log or readable in the database
{
    import std.digest : LetterCase, toHexString;

    auto office = Office.opened;
    if (!office)
        return;
    scope (exit)
        office.close();
    const session = made(office, "erna@example.org");
    const code = office.code;
    ask(office, Login("erna@example.org", "not the password"));
    string all = text(office.lines);
    foreach (table; ["accounts", "passwords", "sessions", "mail_codes", "failed_logins", "audit_log"])
    {
        const rows = office.look.run("select t::text from " ~ table ~ " t");
        assert(rows.length || table == "failed_logins");
        foreach (i; 0 .. rows.length)
            all ~= rows.get(i, 0) ~ "\n";
    }
    foreach (secret; [good, "not the password", code, session.token.toHexString!(LetterCase.lower).idup])
        assert(!all.canFind(secret), secret);
    assert(all.canFind("wrong password") && all.canFind("127.0.0.1"));
}

unittest // what is no request ends the line, and so does saying nothing. A thousand of those keep nobody out for long
{
    import core.sys.posix.sys.resource : getrlimit, rlimit, RLIMIT_NOFILE, setrlimit;

    auto office = Office.opened;
    if (!office)
        return;
    scope (exit)
        office.close();
    bool ends(ushort op, const(ubyte)[] body_)
    {
        auto link = office.connect();
        link.send(Channel.reliable, op, body_);
        foreach (_; 0 .. 2000)
        {
            link.flush();
            office.step();
            Packet packet;
            link.receive(packet);
            if (link.state == LinkState.closed)
                return true;
        }
        return false;
    }
    assert(ends(0, null) && ends(AuthOpcode.session, new ubyte[200]) && ends(99, null) && ends(AuthOpcode.login, [1, 2, 3])
        && ends(AuthOpcode.resume, new ubyte[33]) && ends(AuthOpcode.login, new ubyte[5000]));

    // four files for each of them, two on either side
    rlimit files;
    assert(getrlimit(RLIMIT_NOFILE, &files) == 0);
    const count = files.rlim_max >= 5000 ? 1000 : 200;
    files.rlim_cur = files.rlim_max < 5000 ? files.rlim_max : 5000;
    assert(setrlimit(RLIMIT_NOFILE, &files) == 0);
    Connection[] silent;
    office.still = true; // or the first are gone before the last has come, where a thousand take more than 5 s
    foreach (_; 0 .. count)
    {
        silent ~= office.connect();
        office.step();
    }
    while (office.door.count < count)
        office.step();
    office.skipped += 5.1;
    office.step();
    office.step();
    office.still = false;
    assert(office.door.count == 0, text(office.door.count));
    assert(ask(office, Login("erna@example.org", good)).result == AuthResult.wrongLogin);
    foreach (link; silent)
        link.close();
}

unittest // a second auth on the same database does not begin
{
    import engine.apps.auth.rows : AuthTables, commonPasswords;
    import engine.assets.content : Content;
    import engine.auth;
    import engine.core.log : Log;
    import std.exception : collectException;

    auto office = Office.opened;
    if (!office)
        return;
    scope (exit)
        office.close();
    const problem = collectException!StoreException(new Desk(office.base.address, Content.named("../..", "free").load!AuthTables.limits[0], commonPasswords, newTicketKey, gate,
        (const Mail mail) {}, Log.init));
    assert(problem && problem.trouble == Trouble.over);
}

/// Several requests about one address at the same moment, and what must not stop auth for everybody.
module engine.apps.auth.test.several;

import core.atomic : atomicLoad, atomicStore;
import engine.apps.auth.test.support;
import engine.net;
import engine.protocol.authmessages;
import engine.protocol.codec : decode;
import engine.store : StoreException, Trouble;
import std.algorithm : canFind, startsWith;
import std.conv : text;

unittest // four right logins at once, right after a wrong one: all four get in
{
    auto office = Office.opened;
    if (!office)
        return;
    scope (exit)
        office.close();
    made(office, "b@example.org");
    foreach (round; 0 .. 5)
    {
        assert(ask(office, Login("b@example.org", "not the password")).result == AuthResult.wrongLogin);
        foreach (i; 0 .. 4)
            office.desk.ask(1000 + i, "10.0.0.1", AuthOpcode.login, bodyOf(Login("b@example.org", good)), 1000 * round);
        size_t sessions;
        while (sessions < 4)
            foreach (said; office.desk.step(1000 * round))
            {
                assert(said.isSession, text(said.answer));
                sessions++;
            }
        office.later();
    }
}

unittest // the old password is being checked while its owner sets a new one: that login does not outlive it
{
    import core.thread : Thread;
    import core.time : msecs;

    shared bool slow;
    auto office = Office.opened((string sql, bool done) {
        if (atomicLoad(slow) && done && sql.startsWith("select id, hash"))
            Thread.sleep(300.msecs);
    });
    if (!office)
        return;
    scope (exit)
        office.close();
    made(office, "a@example.org");
    ask(office, Forgot("a@example.org"));
    atomicStore(slow, true);
    office.desk.ask(1, "10.0.0.1", AuthOpcode.login, bodyOf(Login("a@example.org", good)), 0);
    Thread.sleep(150.msecs);
    office.desk.ask(2, "10.0.0.2", AuthOpcode.setPassword, bodyOf(SetPassword("a@example.org", "another long password", office.code)), 0);
    Session[3] sessions;
    foreach (_; 0 .. 2)
    {
        typeof(office.desk.step(0)) all;
        while (!all.length)
            all = office.desk.step(0);
        foreach (said; all)
        {
            assert(said.isSession);
            sessions[said.visitor] = said.session;
        }
        if (sessions[1] != Session.init && sessions[2] != Session.init)
            break;
    }
    atomicStore(slow, false);
    assert(ask(office, Resume(sessions[1].token)).result == AuthResult.noSession && ask(office, Resume(sessions[2].token)).result == AuthResult.done);
}

unittest // the sign for kelvin looks like a K and has the same small letter, and is another address
{
    auto office = Office.opened;
    if (!office)
        return;
    scope (exit)
        office.close();
    made(office, "Kate@example.org");
    const mails = office.mails.length;
    assert(ask(office, Forgot("\xE2\x84\xAAate@example.org")).result == AuthResult.codeSent && office.mails.length == mails);
    // written in another way it goes to the address with which the account was made
    assert(ask(office, Forgot("kATE@example.org")).result == AuthResult.codeSent && office.mails[$ - 1].to == "Kate@example.org");
}

unittest // what the database refuses, and a mail that cannot be sent, are the trouble of one request
{
    shared bool refuses;
    auto office = Office.opened((string sql, bool done) {
        if (atomicLoad(refuses) && !done && sql.startsWith("select id, hash"))
            throw new StoreException(Trouble.refused, "refused by the test");
    });
    if (!office)
        return;
    scope (exit)
        office.close();
    made(office, "a@example.org");
    atomicStore(refuses, true);
    assert(ask(office, Login("a@example.org", good)).result == AuthResult.noStorage && office.lines.canFind!(line => line.canFind("refused by the test")));
    atomicStore(refuses, false);
    office.postIsBroken = true;
    assert(ask(office, Forgot("a@example.org")).result == AuthResult.codeSent && office.lines.canFind!(line => line.canFind("broken by the test")));
    assert(ask(office, Login("a@example.org", good)).result == AuthResult.done);
}

unittest // while the database is away 200 requests are taken and no more. When it is back nothing is done for whoever has gone, and it works again
{
    import core.thread : Thread;
    import core.time : MonoTime, msecs, seconds;

    shared bool away;
    auto office = Office.opened((string sql, bool done) {
        if (atomicLoad(away))
            throw new StoreException(Trouble.lost, "away by the test");
    });
    if (!office)
        return;
    scope (exit)
        office.close();
    const session = made(office, "a@example.org");
    size_t late;
    foreach (said; office.desk.step(0))
        assert(false);
    while (office.look.run("select count(*) from sessions").get(0, 0) != "1") {}
    atomicStore(away, true);
    size_t taken, refused;
    foreach (i; 0 .. 205)
        office.desk.ask(i, "10.0.0.1", AuthOpcode.resume, bodyOf(Resume(session.token)), 0);
    foreach (said; office.desk.step(0))
        refused += said.answer == AuthAnswer(AuthResult.wait, 5000);
    assert(refused >= 5 && refused <= 6, text(refused));      // the tidying of the first step may still be open
    foreach (said; office.desk.step(5.1))
        late += said.answer.result == AuthResult.noStorage;
    assert(late == 205 - refused);
    office.desk.ask(300, "10.0.0.1", AuthOpcode.resume, bodyOf(Resume(session.token)), 5.2);
    assert(office.desk.step(5.2)[0].answer.result == AuthResult.wait);         // those that nobody waits for are still there
    Thread.sleep(5.seconds);
    atomicStore(away, false);
    const until = MonoTime.currTime + 20.seconds;
    AuthResult result;
    while (result != AuthResult.done && MonoTime.currTime < until)
    {
        Thread.sleep(50.msecs);
        result = ask(office, Resume(session.token)).result;                 // the token is still the one that the client has
    }
    assert(result == AuthResult.done);
}

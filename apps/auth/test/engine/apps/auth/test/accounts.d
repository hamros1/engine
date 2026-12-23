/// Making an account, logging in, coming back and forgetting the password, through TLS and PostgreSQL.
module engine.apps.auth.test.accounts;

import engine.apps.auth.test.support;
import engine.protocol.authmessages;
import std.algorithm : canFind;
import std.array : replicate;
import std.conv : text;

unittest // an account, step by step
{
    auto office = Office.opened;
    if (!office)
        return;
    scope (exit)
        office.close();
    assert(ask(office, Register("nobody", good)).result == AuthResult.badEmail);
    assert(ask(office, Register("erna@example.org", "elevensigns")).result == AuthResult.badPassword);
    assert(ask(office, Register("erna@example.org", "x".replicate(129))).result == AuthResult.badPassword);
    assert(ask(office, Register("erna@example.org", "1QAZ2wsx3edc")).result == AuthResult.commonPassword);
    assert(ask(office, Register("erna@example.org", "my erna@example.org")).result == AuthResult.commonPassword);
    assert(!office.mails.length);
    assert(ask(office, Register("Erna@Example.org", good)).result == AuthResult.codeSent);
    assert(office.mails.length == 1 && office.mails[0].to == "Erna@Example.org" && office.mails[0].text.canFind(office.code));
    // nobody can log in before the code was typed
    assert(ask(office, Login("erna@example.org", good)).result == AuthResult.wrongLogin);
    const wrong = office.code == "00000000" ? "00000001" : "00000000";
    assert(ask(office, Confirm("erna@example.org", good, wrong)).result == AuthResult.wrongCode);
    assert(ask(office, Confirm("erna@example.org", good ~ "!", office.code)).result == AuthResult.wrongCode);
    const first = ask(office, Confirm("erna@example.org", good, office.code));
    assert(first.result == AuthResult.done && first.session.gate == gate);
    const account = office.accountOf(first.session);
    assert(account);
    assert(ask(office, Confirm("erna@example.org", good, office.code)).result == AuthResult.wrongCode);     // a code works once
    // small and large letters: the same in the address, and not in the password
    const again = ask(office, Login("ERNA@example.org", good));
    assert(again.result == AuthResult.done && office.accountOf(again.session) == account && again.session.token != first.session.token);
    assert(ask(office, Login("erna@example.org", "A quite long password")).result == AuthResult.wrongLogin);
    assert(office.look.run("select count(*) from accounts").get(0, 0) == "1");
}

unittest // a code bears five mistakes and thirty minutes, and an address three mails in an hour and ten in a day
{
    auto office = Office.opened;
    if (!office)
        return;
    scope (exit)
        office.close();
    assert(ask(office, Register("a@example.org", good)).result == AuthResult.codeSent);
    const code = office.code, wrong = code == "00000000" ? "00000001" : "00000000";
    foreach (_; 0 .. 5)
        assert(ask(office, Confirm("a@example.org", good, wrong)).result == AuthResult.wrongCode);
    assert(ask(office, Confirm("a@example.org", good, code)).result == AuthResult.wrongCode);
    assert(ask(office, Register("a@example.org", good)).result == AuthResult.codeSent);
    office.age("31 minutes");
    assert(ask(office, Confirm("a@example.org", good, office.code)).result == AuthResult.wrongCode);
    assert(ask(office, Register("a@example.org", good)).result == AuthResult.codeSent);
    const much = ask(office, Register("a@example.org", good));
    assert(much.result == AuthResult.wait && much.waitMs > 28 * 60_000 && much.waitMs <= 29 * 60_000, text(much));     // the first is 31 minutes old
    assert(office.mails.length == 3);
    office.later();
    foreach (i; 3 .. 10)
    {
        office.age("61 minutes");
        assert(ask(office, Forgot("a@example.org")).result == AuthResult.codeSent);
    }
    office.age("61 minutes");
    const day = ask(office, Forgot("a@example.org"));
    assert(day.result == AuthResult.wait && day.waitMs > 14 * 3_600_000, text(day));
    assert(office.mails.length == 3);                                               // there was never an account to have forgotten one
}

unittest // whoever has no account is told the same as whoever has one, also about waiting, and it takes as long
{
    import core.time : MonoTime;

    auto office = Office.opened;
    if (!office)
        return;
    scope (exit)
        office.close();
    made(office, "known@example.org");
    const mails = office.mails.length;
    assert(ask(office, Register("known@example.org", good ~ "!")) == ask(office, Register("unknown@example.org", good ~ "!")));
    assert(office.mails.length == mails + 2 && office.mails[mails].title == "You already have an account" && !office.mails[mails].text.canFind("code"));
    assert(ask(office, Confirm("known@example.org", good ~ "!", "00000000")) == ask(office, Confirm("nobody@example.org", good ~ "!", "00000000")));
    assert(ask(office, Forgot("known@example.org")) == ask(office, Forgot("nobody@example.org")) && office.mails.length == mails + 3);
    assert(ask(office, SetPassword("known@example.org", good, "00000000")) == ask(office, SetPassword("nobody@example.org", good, "00000000")));
    office.later();
    long[2] took;
    foreach (i; 1 .. 9)
    {
        Got[2] got;
        foreach (j, email; ["known@example.org", "nobody@example.org"])
        {
            const from = MonoTime.currTime;
            got[j] = ask(office, Login(email, "not the password"));
            took[j] += (MonoTime.currTime - from).total!"usecs";
        }
        assert(got[0] == got[1] && got[0].result == AuthResult.wrongLogin, text(got));
        assert(got[0].waitMs == (i <= 5 ? 0 : 2000 << (i - 6)), text(i, got));
        if (i == 6)
        {
            // even the right one has to wait now, and is not looked at
            const early = ask(office, Login("known@example.org", good));
            assert(early.result == AuthResult.wait && early.waitMs > 0 && early.waitMs <= 2000);
        }
        office.forgive();
    }
    assert(took[0] < 2 * took[1] && took[1] < 2 * took[0], text(took));
    office.later();
    assert(ask(office, Login("known@example.org", good)).result == AuthResult.done);
    assert(ask(office, Login("known@example.org", "not the password")).waitMs == 0);        // they are forgotten when one has logged in
}

unittest // somebody asks for my address with a password of theirs while I make my account: theirs does not get into it
{
    auto office = Office.opened;
    if (!office)
        return;
    scope (exit)
        office.close();
    ask(office, Register("me@example.org", "my own long password"));
    ask(office, Register("me@example.org", "their long password"));
    assert(ask(office, Confirm("me@example.org", "my own long password", office.code)).result == AuthResult.wrongCode);
    ask(office, Register("me@example.org", "my own long password"));
    assert(ask(office, Confirm("me@example.org", "my own long password", office.code)).result == AuthResult.done);
}

unittest // coming back: each token works until the next one was used, until its time is over or somebody logs out
{
    auto office = Office.opened;
    if (!office)
        return;
    scope (exit)
        office.close();
    const first = made(office, "erna@example.org"), account = office.accountOf(first);
    const second = ask(office, Resume(first.token));
    assert(second.result == AuthResult.done && office.accountOf(second.session) == account && second.session.endsMs == first.endsMs);
    // the answer with the second was lost on the way: the first still opens, and then the second is worth nothing
    const third = ask(office, Resume(first.token));
    assert(third.result == AuthResult.done && ask(office, Resume(second.session.token)).result == AuthResult.noSession);
    const fourth = ask(office, Resume(third.session.token));
    assert(ask(office, Resume(first.token)).result == AuthResult.noSession && office.look.run("select count(*) from sessions").get(0, 0) == "1");
    const long_ = ask(office, Login("erna@example.org", good, true)).session;
    assert(long_.endsMs - first.endsMs > 28L * 24 * 3_600_000 && long_.endsMs - first.endsMs < 30L * 24 * 3_600_000);
    assert(ask(office, Logout(fourth.session.token)).result == AuthResult.loggedOut);
    assert(ask(office, Resume(fourth.session.token)).result == AuthResult.noSession && ask(office, Resume(third.session.token)).result == AuthResult.noSession);
    office.look.run("update sessions set expires_at = now()");
    assert(ask(office, Resume(long_.token)).result == AuthResult.noSession);
}

unittest // a new password ends all sessions, and the waiting for whoever had forgotten the old one
{
    auto office = Office.opened;
    if (!office)
        return;
    scope (exit)
        office.close();
    const first = made(office, "erna@example.org"), account = office.accountOf(first);
    foreach (_; 0 .. 6)
        ask(office, Login("erna@example.org", "not the password"));
    ask(office, Forgot("erna@example.org"));
    const changed = ask(office, SetPassword("erna@example.org", "another long password", office.code));
    assert(changed.result == AuthResult.done && office.accountOf(changed.session) == account);
    assert(ask(office, Resume(first.token)).result == AuthResult.noSession);
    assert(ask(office, Login("erna@example.org", good)).result == AuthResult.wrongLogin);
    assert(ask(office, Login("erna@example.org", "another long password")).result == AuthResult.done);
    assert(ask(office, SetPassword("erna@example.org", good, office.code)).result == AuthResult.wrongCode);
    // a code that makes an account cannot change a password
    office.age("2 hours");
    ask(office, Register("olaf@example.org", good));
    const code = office.code;
    assert(ask(office, SetPassword("olaf@example.org", good, code)).result == AuthResult.wrongCode);
}

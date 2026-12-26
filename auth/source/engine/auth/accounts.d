/// What auth keeps, on the thread of its database. Every request is one transaction. It takes as long for an address without an account as for one with it.
module engine.auth.accounts;

import engine.auth.limits;
import engine.auth.requests;
import engine.auth.sodium;
import engine.protocol.authmessages : AuthResult;
import engine.platform.clock : unixMs;
import engine.store : Database, SchemaStep, StoreException, Trouble;
import std.conv : text;

package immutable SchemaStep[] schema = [SchemaStep(1, import("0001_first.sql"))];

final class Accounts
{
    private const LimitsDef limits;
    private const Cost cost;
    private const string codeKey;       /// without it nobody can try all codes against their digests
    private const string nobodys;       /// the hash of a password that nobody knows

    this(const LimitsDef limits, string codeKey)
    {
        this.limits = limits;
        this.codeKey = codeKey;
        cost = Cost(limits.passes, size_t(limits.memoryKiB) * 1024);
        nobodys = hashPassword(digest(random!32), cost);
    }

    /// Called again with the same when nobody knows whether the first time was saved.
    Reply answer(Database database, const Ask ask)
    {
        Reply reply = {number: ask.number};
        try
            database.transaction({ reply = Reply(ask.number); answer(database, ask, reply); });
        catch (StoreException problem)
        {
            if (problem.trouble != Trouble.refused)
                throw problem;
            // one request that cannot be done is no reason to answer nobody any more
            reply = Reply(ask.number, AuthResult.noStorage);
            reply.fault = problem.msg;
        }
        return reply;
    }

    private void answer(Database database, const Ask ask, ref Reply reply)
    {
        // the second time, when the first was saved after all
        if (isThere(database, ask, reply))
            return;
        if (ask.untilMs && unixMs > ask.untilMs)
        {
            reply.result = AuthResult.noStorage;        // whoever asked has been told so, and may have asked again
            return;
        }
        const tries = ask.email.length ? triesOf(database, ask.email) : Tries.init;
        final switch (ask.kind)
        {
        case Ask.Kind.register:
            register(database, ask, reply);
            break;
        case Ask.Kind.confirm:
            confirm(database, ask, reply);
            break;
        case Ask.Kind.login:
            login(database, ask, tries, reply);
            break;
        case Ask.Kind.resume:
            resume(database, ask, reply);
            break;
        case Ask.Kind.forgot:
            forgot(database, ask, reply);
            break;
        case Ask.Kind.setPassword:
            setPassword(database, ask, reply);
            break;
        case Ask.Kind.logout:
            const whose = database.run("delete from sessions where $1 in (token_hash, previous_hash) returning account", digest(ask.token));
            if (whose.length)
                note(database, whose.get!ulong(0, 0), "logged out", ask);
            reply.result = AuthResult.loggedOut;
            break;
        case Ask.Kind.clean:
            clean(database);
            break;
        }
    }

    private void register(Database database, const Ask ask, ref Reply reply)
    {
        const hash = hashPassword(ask.password, cost);
        const known = accountOf(database, ask.email);
        if (!sendCode(database, ask, "confirm", known.id != 0, hash, reply))
            return;
        reply.mail = known.id ? Mail(known.email, "You already have an account", "Somebody, probably you, tried to make an account with this address. There is one already.\n"
            ~ "If you do not know its password any more, choose Forgot password in the game.\n")
            : codeMail(ask.email, ask, "for your new account", "do nothing.");
    }

    private void confirm(Database database, const Ask ask, ref Reply reply)
    {
        const row = codeOf(database, ask, "confirm");
        const isRight = isPassword(row.passwordHash.length ? row.passwordHash : nobodys, ask.password);
        if (!row.isRight || !isRight || accountOf(database, ask.email).id)
            return wrongCode(database, row, ask, reply);
        database.run("update mail_codes set used_at = now() where id = $1", row.id);
        const account = database.run("insert into accounts (email, email_key) values ($1, $2) returning id", row.email, keyOf(ask.email)).get!ulong(0, 0);
        database.run("insert into passwords (account, hash) values ($1, $2)", account, row.passwordHash);
        note(database, account, "made the account", ask);
        begin(database, account, ask, reply);
    }

    private void login(Database database, const Ask ask, const Tries tries, ref Reply reply)
    {
        const key = keyOf(ask.email);
        reply.waitMs = tries.waitMs;
        if (reply.waitMs)
        {
            reply.result = AuthResult.wait;
            return;
        }
        const known = database.run("select id, hash from accounts join passwords on account = id where email_key = $1", key);
        const isRight = isPassword(known.length ? known.get(0, 1) : nobodys, ask.password);
        if (!known.length || !isRight)
        {
            const mistakes = tries.mistakes + 1;
            reply.result = AuthResult.wrongLogin;
            reply.waitMs = waitAfter(limits, mistakes);
            database.run("update failed_logins set mistakes = $2, free_at = clock_timestamp() + $3 * interval '1 millisecond' where email_key = $1", key, mistakes, reply.waitMs);
            note(database, known.length ? known.get!ulong(0, 0) : 0, "wrong password", ask);
            return;
        }
        const account = known.get!ulong(0, 0);
        database.run("delete from failed_logins where email_key = $1", key);
        if (isOutdated(known.get(0, 1), cost))
            database.run("update passwords set hash = $2 where account = $1", account, hashPassword(ask.password, cost));
        note(database, account, "logged in", ask);
        begin(database, account, ask, reply);
    }

    private void resume(Database database, const Ask ask, ref Reply reply)
    {
        database.run("update sessions set token_hash = $2, previous_hash = $1, used_at = now() where $1 in (token_hash, previous_hash) and expires_at > now()", digest(ask.token), digest(ask.newToken));
        if (!isThere(database, ask, reply))
            reply.result = AuthResult.noSession;
    }

    private bool isThere(Database database, const Ask ask, ref Reply reply)
    {
        const rows = database.run("select account, (extract(epoch from expires_at) * 1000)::bigint from sessions where token_hash = $1", digest(ask.newToken));
        if (!rows.length)
            return false;
        reply.result = AuthResult.done;
        reply.account = rows.get!ulong(0, 0);
        reply.endsMs = rows.get!long(0, 1);
        reply.token = ask.newToken;
        return true;
    }

    private void forgot(Database database, const Ask ask, ref Reply reply)
    {
        const known = accountOf(database, ask.email);
        if (sendCode(database, ask, "password", !known.id, null, reply) && known.id)
            reply.mail = codeMail(known.email, ask, "for a new password", "do nothing: your password stays as it is.");
    }

    private Mail codeMail(string to, const Ask ask, string what, string otherwise) const
    {
        return Mail(to, "Your code: " ~ ask.newCode, text("The code ", what, " is\n\n    ", ask.newCode, "\n\nIt is good for ", limits.codeMs / 60_000,
            " minutes. Type it into the game, and tell it to nobody.\nIf you did not ask for it, ", otherwise, "\n"));
    }

    private void setPassword(Database database, const Ask ask, ref Reply reply)
    {
        const hash = hashPassword(ask.password, cost);
        const row = codeOf(database, ask, "password");
        const account = accountOf(database, ask.email).id;
        if (!row.isRight || !account)
            return wrongCode(database, row, ask, reply);
        database.run("update mail_codes set used_at = now() where id = $1", row.id);
        database.run("update passwords set hash = $2, changed_at = now() where account = $1", account, hash);
        database.run("delete from sessions where account = $1", account);
        database.run("delete from failed_logins where email_key = $1", keyOf(ask.email));
        note(database, account, "changed the password", ask);
        begin(database, account, ask, reply);
    }

    private void begin(Database database, ulong account, const Ask ask, ref Reply reply)
    {
        database.run("insert into sessions (token_hash, account, expires_at) values ($1, $2, now() + $3 * interval '1 hour')", digest(ask.newToken), account, ask.stays ? limits.stayHours : limits.sessionHours);
        isThere(database, ask, reply);
    }

    /// Keeps the code, or in vain one that nobody has. Too many for this address: nothing, and how long to wait.
    private bool sendCode(Database database, const Ask ask, string purpose, bool inVain, string passwordHash, ref Reply reply)
    {
        const key = keyOf(ask.email);
        const code = inVain ? digest(ask.newToken) : ask.newCode;
        // the second time, when the first was saved after all: that is one mail and not two, or the limit would keep back the only one
        if (database.run("select 1 from mail_codes where email_key = $1 and purpose = $2 and code_hash = $3 and used_at is null", key, purpose, digestOf(key, code)).length)
        {
            reply.result = AuthResult.codeSent;
            return true;
        }
        const sent = database.run("select count(*) filter (where made_at > now() - interval '1 hour'), count(*), "
            ~ "coalesce(ceil(extract(epoch from min(made_at) filter (where made_at > now() - interval '1 hour') + interval '1 hour' - now()) * 1000), 0)::bigint, "
            ~ "coalesce(ceil(extract(epoch from min(made_at) + interval '1 day' - now()) * 1000), 0)::bigint from mail_codes where email_key = $1 and made_at > now() - interval '1 day'", key);
        const isDay = sent.get!uint(0, 1) >= limits.mailsPerDay;
        if (isDay || sent.get!uint(0, 0) >= limits.mailsPerHour)
        {
            reply.result = AuthResult.wait;
            reply.waitMs = sent.get!uint(0, isDay ? 3 : 2);
            return false;
        }
        database.run("insert into mail_codes (email_key, email, purpose, code_hash, password_hash) values ($1, $2, $3, $4, nullif($5, ''))", key, ask.email, purpose, digestOf(key, code), passwordHash);
        reply.result = AuthResult.codeSent;
        return true;
    }

    private static struct Code
    {
        ulong id;                   /// 0: there is none that still counts
        string passwordHash, email;
        bool isRight;
    }

    /// Only the newest counts.
    private Code codeOf(Database database, const Ask ask, string purpose)
    {
        const key = keyOf(ask.email);
        const rows = database.run("select id, code_hash, coalesce(password_hash, ''), email, tries < $3 and used_at is null and made_at > now() - $4 * interval '1 millisecond' "
            ~ "from mail_codes where email_key = $1 and purpose = $2 order by id desc limit 1 for update", key, purpose, limits.codeTries, limits.codeMs);
        if (!rows.length || rows.get(0, 4) != "t")
            return Code.init;
        return Code(rows.get!ulong(0, 0), rows.get(0, 2), rows.get(0, 3), isSame(rows.get(0, 1), digestOf(key, ask.code)));
    }

    private void wrongCode(Database database, const Code row, const Ask ask, ref Reply reply)
    {
        database.run("update mail_codes set tries = tries + 1 where id = $1", row.id);
        note(database, 0, "wrong code", ask);
        reply.result = AuthResult.wrongCode;
    }

    private void note(Database database, ulong account, string what, const Ask ask)
    {
        database.run("insert into audit_log (account, what, address) values (nullif($1::bigint, 0), $2, $3)", account, what, ask.place);
    }

    private void clean(Database database)
    {
        database.run("delete from sessions where expires_at <= now()");
        database.run("delete from mail_codes where made_at <= now() - interval '1 day'");
        database.run("delete from failed_logins where free_at <= now() - interval '1 day'");
        database.run("delete from audit_log where at <= now() - $1 * interval '1 day'", limits.keepDays);
    }

    private static struct Known
    {
        ulong id;                   /// 0: nobody
        string email;               /// as they wrote it when they made the account. Mail goes nowhere else
    }

    private Known accountOf(Database database, string email)
    {
        const rows = database.run("select id, email from accounts where email_key = $1", keyOf(email));
        return rows.length ? Known(rows.get!ulong(0, 0), rows.get(0, 1)) : Known.init;
    }

    private static struct Tries
    {
        uint mistakes, waitMs;
    }

    /// Also keeps everybody else who asks something about this address waiting until this request is done.
    private Tries triesOf(Database database, string email)
    {
        const rows = database.run("insert into failed_logins (email_key) values ($1) on conflict (email_key) do update set email_key = excluded.email_key "
            ~ "returning mistakes, greatest(0, ceil(extract(epoch from free_at - clock_timestamp()) * 1000))::bigint", keyOf(email));
        return Tries(rows.get!uint(0, 0), rows.get!uint(0, 1));
    }

    private string digestOf(string key, string code) const
    {
        return digest(cast(const(ubyte)[]) text(key, " ", code), cast(const(ubyte)[]) codeKey[0 .. 32]);
    }
}

/// Only a to z: elsewhere two letters that look alike can have the same small one, and be two addresses.
private string keyOf(string email)
{
    import std.ascii : toLower;
    import std.utf : byChar;
    import std.algorithm : map;
    import std.array : array;

    return email.byChar.map!(letter => cast(immutable char) toLower(letter)).array;
}

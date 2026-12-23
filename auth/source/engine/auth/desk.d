/// Takes what clients ask, checks what can be checked at once, gives the rest to the threads with the database, and says what came of it.
module engine.auth.desk;

import engine.auth.accounts : Accounts, schema;
import engine.auth.limits;
import engine.auth.requests;
import engine.auth.sodium : digest, random, randomCode;
import engine.auth.tickets : TicketSigner;
import engine.auth.wishes;
import engine.core.log : Log;
import engine.platform.clock : unixMs;
import engine.protocol.authmessages;
import engine.store;

/// To one client.
struct Said
{
    uint visitor;
    AuthAnswer answer;
    bool isSession;                 /// then that, and not the answer
    Session session;
}

final class Desk
{
    /// Ours. So many can have their password checked at the same time, each with the memory that this takes, and so many wait.
    private enum threads = 4, mostWaiting = 200;
    private enum answerSeconds = 5.0, cleanSeconds = 3600.0;

    private static struct Waiting
    {
        uint visitor;
        double since;
    }

    private alias Keeper = Store!(const Ask, Reply);

    private const LimitsDef limits;
    private const Common common;
    private const TicketSigner signer;
    private const string gate;
    private void delegate(const Mail) post;
    private Keeper[] keepers;
    private bool begun;             /// the first connection had the lock
    private size_t turn;
    private Waiting[ulong] waiting; /// by the number of the request
    private size_t open;            /// requests that the threads have, also those for which nobody waits any more
    private const(Mail)[] mails;    /// sent in the next step, after the answers: how long it takes tells nobody whose address is known
    private Log log;
    private Said[] ready;
    private ulong last;
    private double cleanedAt;       /// not a number until the first time
    private Counted logins, accounts;

    /// Throws when there is no such database, or another auth has it. Post is given each mail once, after what it is about was saved.
    this(const Address address, const LimitsDef limits, string commonPasswords, string ticketKey, string gate, void delegate(const Mail) post, Log log, Tap tap = null)
    {
        this.limits = limits;
        this.gate = gate;
        this.post = post;
        this.log = log;
        common = Common(commonPasswords);
        signer = new TicketSigner(ticketKey, gate);
        logins = Counted(60, limits.loginsPerMinute);
        accounts = Counted(24 * 3600, limits.accountsPerDay);
        auto work = new Accounts(limits, digest(cast(const(ubyte)[]) ("codes " ~ ticketKey)));
        scope (failure)
            close();
        // the first has the lock for all of them
        foreach (i; 0 .. threads)
            keepers ~= new Keeper(address, i ? &nothing : &prepare, &work.answer, log, tap);
    }

    /// Throws a WireException when it is no message of ours.
    void ask(uint visitor, string address, AuthOpcode op, const(ubyte)[] body_, double now)
    {
        Ask ask = read(op, body_);
        ask.place = placeOf(address);
        ask.password = normal(ask.password);
        uint waitMs;
        const fault = faultOf(ask, now, waitMs);
        if (fault != AuthResult.done)
        {
            say(visitor, AuthAnswer(fault, waitMs));
            return;
        }
        ask.newToken = random!32;
        ask.newCode = randomCode;
        ask.number = ++last;
        ask.untilMs = unixMs + cast(long)(answerSeconds * 1000);
        waiting[last] = Waiting(visitor, now);
        give(ask);
    }

    /// Once in every step. Throws when nothing can be kept any more.
    Said[] step(double now)
    {
        send();
        if (!(now - cleanedAt < cleanSeconds))
        {
            cleanedAt = now;
            Ask clean = {kind: Ask.Kind.clean};
            give(clean);
            logins.forget(now);
            accounts.forget(now);
        }
        foreach (keeper; keepers)
        {
            Reply reply;
            while (keeper.take(reply))
            {
                open--;
                if (reply.fault.length)
                    log.error!"the database refused a request: %s"(reply.fault);
                if (reply.mail.to.length)
                    mails ~= reply.mail;
                if (const one = reply.number in waiting)
                {
                    tell(one.visitor, reply);
                    waiting.remove(reply.number);
                }
            }
            keeper.check();
        }
        foreach (number; waiting.keys)
            if (now - waiting[number].since > answerSeconds)
            {
                say(waiting[number].visitor, AuthAnswer(AuthResult.noStorage));
                waiting.remove(number);
            }
        auto result = ready;
        ready = null;
        return result;
    }

    /// The last thing that is done with it.
    void close()
    {
        foreach (keeper; keepers)
            keeper.close();
        keepers = null;
        send();
    }

    private void send()
    {
        foreach (mail; mails)
            try
                post(mail);
            catch (Exception problem)
                log.error!"a mail was not sent: %s"(problem.msg);
        mails = null;
    }

    private static Ask read(AuthOpcode op, const(ubyte)[] body_)
    {
        import engine.protocol.codec : decode;

        Ask ask;
        void take(T)(Ask.Kind kind)
        {
            const message = decode!T(body_);
            ask.kind = kind;
            static foreach (name; __traits(allMembers, T))
                __traits(getMember, ask, name) = __traits(getMember, message, name);
        }
        final switch (op)
        {
        case AuthOpcode.register:
            take!Register(Ask.Kind.register);
            break;
        case AuthOpcode.confirm:
            take!Confirm(Ask.Kind.confirm);
            break;
        case AuthOpcode.login:
            take!Login(Ask.Kind.login);
            break;
        case AuthOpcode.resume:
            take!Resume(Ask.Kind.resume);
            break;
        case AuthOpcode.forgot:
            take!Forgot(Ask.Kind.forgot);
            break;
        case AuthOpcode.setPassword:
            take!SetPassword(Ask.Kind.setPassword);
            break;
        case AuthOpcode.logout:
            take!Logout(Ask.Kind.logout);
            break;
        case AuthOpcode.authAnswer:
        case AuthOpcode.session:
            assert(false, "the door lets nobody send these");
        }
        return ask;
    }

    private AuthResult faultOf(const Ask ask, double now, ref uint waitMs)
    {
        import std.algorithm : among, canFind;
        import std.uni : toLower;

        const kind = ask.kind;
        if (open >= mostWaiting)
        {
            waitMs = cast(uint)(answerSeconds * 1000);
            return AuthResult.wait;
        }
        if (kind.among(Ask.Kind.resume, Ask.Kind.logout))
            return AuthResult.done;
        if (!isEmail(ask.email))
            return kind == Ask.Kind.login ? AuthResult.wrongLogin : AuthResult.badEmail;
        if (kind.among(Ask.Kind.register, Ask.Kind.setPassword))
        {
            if (!fits(limits, ask.password))
                return AuthResult.badPassword;
            if (common.has(ask.password) || ask.password.toLower.canFind(ask.email.toLower))
                return AuthResult.commonPassword;
        }
        double seconds = logins.wait(ask.place, now);
        if (seconds == 0 && kind == Ask.Kind.register)
            seconds = accounts.wait(ask.place, now);
        waitMs = cast(uint)(seconds * 1000);
        return seconds ? AuthResult.wait : AuthResult.done;
    }

    private void give(const Ask ask)
    {
        open++;
        keepers[turn++ % $].give(ask);
    }

    private void tell(uint visitor, const Reply reply)
    {
        if (!reply.account)
        {
            say(visitor, AuthAnswer(reply.result, reply.waitMs));
            return;
        }
        ready ~= Said(visitor, AuthAnswer.init, true, Session(reply.token, reply.endsMs, gate, signer.sign(reply.account, unixMs).dup));
    }

    private void say(uint visitor, AuthAnswer answer)
    {
        ready ~= Said(visitor, answer);
    }

    private void nothing(Database database) {}

    private void prepare(Database database)
    {
        if (!database.lock("engine auth"))
            throw new StoreException(begun ? Trouble.lost : Trouble.over, begun ? "the old connection still has the lock" : "another auth is running on this database");
        begun = true;
        bringUp(database, schema);
    }
}

/// Sells tickets as auth does, for a gate that believes it.
module engine.apps.server.test.booth;

import engine.auth.tickets : newTicketKey, publicHalf, TicketChecker, TicketSigner;
import engine.platform.clock : unixMs;

private enum gate = "the gate of the tests";

struct Booth
{
    private string key;

    static Booth opened()
    {
        return Booth(newTicketKey);
    }

    TicketChecker checker() const
    {
        return new TicketChecker(publicHalf(key), gate, unixMs);
    }

    immutable(ubyte)[] ticket(ulong account) const
    {
        return new TicketSigner(key, gate).sign(account, unixMs);
    }
}

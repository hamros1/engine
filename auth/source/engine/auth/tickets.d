/// Signed tickets: auth makes them, and a gate checks them without asking anybody. This is the only part of auth that a gate uses. Audit 8, section 5.3.
module engine.auth.tickets;

import engine.auth.sodium : isSignedBy, KeyPair, random;
import engine.core.bytes : ByteReader, ByteWriter, WireException;

private enum ubyte format = 1;
private enum maxGate = 64, signatureBytes = 64;

/// How long one can be used. Ours.
enum ticketMs = 60_000;

/// 32 random bytes in hexadecimal letters, for a file that only auth can read.
string newTicketKey()
{
    return toHex(random!32);
}

/// Of a key: what every gate may know.
string publicHalf(string key)
{
    return toHex(KeyPair(fromHex(key)).open);
}

final class TicketSigner
{
    private const KeyPair pair;
    private const string gate;

    /// The gate is the address that clients connect to.
    this(string key, string gate)
    in (gate.length && gate.length <= maxGate)
    {
        pair = KeyPair(fromHex(key));
        this.gate = gate;
    }

    /// The time in milliseconds since 1970.
    immutable(ubyte)[] sign(ulong account, long nowMs) const
    {
        ByteWriter writer;
        writer.put(format);
        writer.raw(pair.open[0 .. 4]);          // which key it is
        writer.raw(random!16);
        writer.put(account);
        writer.put(nowMs);
        writer.put(nowMs + ticketMs);
        writer.text!ubyte(gate);
        const signed = writer.bytes.idup;
        return signed ~ pair.sign(signed)[].idup;
    }
}

/// Bad: nobody signed it for this gate. Old: it was good, but its time is over, or it was used, or it is older than this start of the gate.
enum TicketFault { none, bad, old }

final class TicketChecker
{
    private const ubyte[32] open;
    private const string gate;
    private const long startedMs;
    private long[immutable(ubyte)[]] used;      /// until when it would be good

    this(string publicKey, string gate, long startedMs)
    {
        open = fromHex(publicKey);
        this.gate = gate;
        this.startedMs = startedMs;
    }

    /// One that is good is used by this, and never good again.
    TicketFault use(const(ubyte)[] ticket, long nowMs, out ulong account)
    {
        if (ticket.length <= signatureBytes)
            return TicketFault.bad;
        const signed = ticket[0 .. $ - signatureBytes];
        const ubyte[signatureBytes] signature = ticket[$ - signatureBytes .. $];
        if (!isSignedBy(open, signature, signed))
            return TicketFault.bad;
        try
        {
            auto reader = ByteReader(signed);
            if (reader.get!ubyte != format)
                return TicketFault.bad;
            reader.take(4);
            const id = reader.take(16).idup;
            const whose = reader.get!ulong;
            const issued = reader.get!long, ends = reader.get!long;
            if (reader.text!ubyte(maxGate) != gate)
                return TicketFault.bad;
            reader.finish();
            forget(nowMs);
            if (nowMs >= ends || issued < startedMs || id in used)
                return TicketFault.old;
            used[id] = ends;
            account = whose;
            return TicketFault.none;
        }
        catch (WireException)
            return TicketFault.bad;
    }

    private void forget(long nowMs)
    {
        foreach (id; used.keys)
            if (used[id] <= nowMs)
                used.remove(id);
    }
}

private string toHex(const ubyte[32] bytes)
{
    import std.digest : LetterCase, toHexString;

    return bytes.toHexString!(LetterCase.lower).idup;
}

private ubyte[32] fromHex(string text)
{
    import std.algorithm : all;
    import std.ascii : isHexDigit;
    import std.conv : to;
    import std.exception : enforce;
    import std.string : strip;

    const digits = text.strip;
    enforce(digits.length == 64 && digits.all!isHexDigit, "the key of the tickets must have 64 hexadecimal digits");
    ubyte[32] bytes;
    foreach (i, ref one; bytes)
        one = digits[2 * i .. 2 * i + 2].to!ubyte(16);
    return bytes;
}

unittest // it works once, for 60 s, at its own gate, and not after a new start of the gate. A change of any byte makes it bad
{
    const key = newTicketKey;
    const signer = new TicketSigner(key, "here:1");
    auto gate = new TicketChecker(publicHalf(key), "here:1", 1_000_000);
    ulong account;
    const ticket = signer.sign(77, 1_000_000);
    assert(ticket.length <= 256);
    assert(new TicketChecker(publicHalf(key), "here:2", 0).use(ticket, 1_000_000, account) == TicketFault.bad);
    assert(new TicketChecker(publicHalf(newTicketKey), "here:1", 0).use(ticket, 1_000_000, account) == TicketFault.bad);
    foreach (i; 0 .. ticket.length)
    {
        auto wrong = ticket.dup;
        wrong[i] ^= 1;
        assert(gate.use(wrong, 1_000_000, account) == TicketFault.bad && !account);
        assert(gate.use(ticket[0 .. i], 1_000_000, account) == TicketFault.bad);
    }
    assert(gate.use(ticket, 1_059_999, account) == TicketFault.none && account == 77);
    assert(gate.use(ticket, 1_059_999, account) == TicketFault.old && !account);
    assert(gate.use(ticket, 1_060_001, account) == TicketFault.old);            // also when the gate has forgotten that it was used
    assert(gate.use(signer.sign(77, 1_000_001), 1_060_001, account) == TicketFault.old);
    assert(gate.use(signer.sign(77, 999_999), 1_000_002, account) == TicketFault.old);
}

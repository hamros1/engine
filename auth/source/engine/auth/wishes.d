/// What can be said about an address of mail and a password before anything is asked of the database.
module engine.auth.wishes;

import engine.auth.limits : LimitsDef;
import engine.protocol.authmessages : mostEmailBytes, mostPasswordBytes;

/// The 10,000 most used passwords of at least twelve signs, in small letters. See data/auth.
struct Common
{
    private bool[string] words;

    this(string list)
    {
        import std.string : lineSplitter, strip;

        foreach (line; list.lineSplitter)
            if (line.strip.length)
                words[line.strip] = true;
    }

    bool has(string password) const
    {
        import std.uni : toLower;

        return (password.toLower in words) !is null;
    }
}

/// Something, one @, and a name with a dot. Whether it exists only the mail shows.
bool isEmail(string email) pure @safe
{
    import std.algorithm : all, canFind, count, findSplit;

    if (email.length > mostEmailBytes || email.count('@') != 1
        || !email.all!(letter => letter > ' ' && letter != 0x7F && !"<>()[],;:\"\\".canFind(letter)))
        return false;
    const parts = email.findSplit("@");
    return parts[0].length && parts[2].length > 2 && parts[2][1 .. $ - 1].canFind('.') && parts[2][0] != '.' && !parts[2].canFind("..");
}

/// Typed on another keyboard the same letters can be other bytes. This makes them the same (NIST 800-63B).
string normal(string password) pure @safe
{
    import std.uni : NFKC, normalize;

    return password.normalize!NFKC;
}

bool fits(const LimitsDef limits, string password) pure @safe
{
    import std.utf : count;

    const letters = password.count;
    return letters >= limits.shortest && letters <= limits.longest && password.length <= mostPasswordBytes;
}

unittest
{
    import std.array : replicate;

    foreach (good; ["a@b.cc", "Some.One+tag@mail.example.org", "å@exempel.se"])
        assert(isEmail(good), good);
    foreach (bad; ["", "a", "a@", "@b.cc", "a@b", "a@b.", "a@.b", "a@b..c", "a b@c.dd", "a@b@c.dd", "a@b.cc\nTo: x@y.zz", "<a@b.cc>"])
        assert(!isEmail(bad), bad);
    const LimitsDef limits = {shortest: 12, longest: 128};
    assert(!fits(limits, "elevensigns") && fits(limits, "twelve signs") && fits(limits, "åäöåäöåäöåäö") && !fits(limits, "åäöåäöåäöåä"));
    assert(fits(limits, "x".replicate(128)) && !fits(limits, "x".replicate(129)));
    assert(normal("a\xCC\x8A") == "å");
    assert(Common("password1234\nqwertyuiop12\n").has("Password1234") && !Common("password1234").has("password12345"));
}

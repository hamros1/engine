/// Which computer is the server: one line in local/address.txt, for the game and for both servers. There is no other way to say it.
module engine.platform.address;

import engine.platform.files : fileExists;

/// Without the file. As for whoever plays alone.
private enum here = "127.0.0.1";
private enum path = "local/address.txt";

/// Throws an exception whose message is one sentence for whoever wrote the file. Nothing may start then.
string serverAddress(string root)
{
    import std.file : read;
    import std.path : buildPath;

    const file = buildPath(root, path);
    return fileExists(file) ? addressIn(cast(const(char)[]) read(file)) : here;
}

/// Only this computer, or one address of a private network between invited computers: 100.64.0.0/10 is the range that no home and no internet
/// provider gives to a computer of its own, and from which Tailscale takes its addresses. So nobody opens a server to the internet by mistake.
private string addressIn(const(char)[] written) pure @safe
{
    import std.algorithm : canFind, endsWith;

    if (written.endsWith("\n"))
        written = written[0 .. $ - 1];
    if (written.endsWith("\r"))
        written = written[0 .. $ - 1];
    if (written.canFind('\n') || written.canFind('\r'))
        throw new Exception(path ~ " has more than one line. It must hold one address and nothing else.");
    ubyte[4] parts;
    if (!isFourNumbers(written, parts))
        throw new Exception(path ~ " must hold one address of four numbers, such as 100.64.0.1, and nothing else: no name, no port and no space.");
    if (written != here && !(parts[0] == 100 && parts[1] >= 64 && parts[1] < 128))
        throw new Exception(path ~ " may only name this computer, " ~ here ~ ", or an address of the private network, from 100.64.0.0 to 100.127.255.255.");
    return written.idup;
}

/// Written in the one usual way: no zero in front, which some programs read as another number.
private bool isFourNumbers(const(char)[] text, out ubyte[4] parts) pure nothrow @safe
{
    size_t part, digits;
    uint value;
    foreach (i, char c; text)
    {
        if (c >= '0' && c <= '9' && digits < 3 && !(digits == 1 && value == 0))
        {
            value = value * 10 + (c - '0');
            digits++;
        }
        else if (c == '.' && digits && part < 3 && value < 256)
        {
            parts[part++] = cast(ubyte) value;
            value = 0;
            digits = 0;
        }
        else
            return false;
    }
    if (part != 3 || !digits || value > 255)
        return false;
    parts[3] = cast(ubyte) value;
    return true;
}

@safe unittest // 100.64.0.0/10 is 100.64.0.0 to 100.127.255.255: the first ten bits are fixed, and 64 to 127 share the two highest of the second number
{
    foreach (good; ["127.0.0.1", "100.64.0.0", "100.64.0.1", "100.101.102.103", "100.127.255.255"])
        assert(addressIn(good) == good && addressIn(good ~ "\n") == good && addressIn(good ~ "\r\n") == good);
}

@safe unittest // Everything else is refused, each with one text of one line that names the file
{
    import std.algorithm : canFind, startsWith;
    import std.exception : collectExceptionMsg;

    foreach (bad; [
        "", "\n", " ", "localhost", "example.org", "100.example.org", "100.64.0.1\n100.64.0.2", "100.64.0.1\n\n", "\n100.64.0.1", "100.64.0.1\r127.0.0.1",
        "0.0.0.0", "127.0.0.2", "127.0.1", "100.63.255.255", "100.128.0.0", "192.168.1.5", "10.0.0.1", "172.16.0.1", "169.254.1.1", "8.8.8.8", "203.0.113.7", "255.255.255.255",
        "::1", "::", "fd7a:115c:a1e0::1", "::ffff:100.64.0.1", "100.64.0.1:7400", "100.64.0.1/32", " 100.64.0.1", "100.64.0.1 ", "100.64.0", "100.64.0.1.2", "100.64..1", ".100.64.0.1",
        "100.64.0.256", "100.64.0.1000", "100.064.0.1", "0100.64.0.1", "100.64.0.01", "0x64.64.0.1", "1684275201", "+100.64.0.1", "100.64.0.1\0", "\xEF\xBB\xBF100.64.0.1", "\xFF\xFE1",
    ])
    {
        const said = collectExceptionMsg(addressIn(bad));
        assert(said.startsWith(path) && !said.canFind('\n'), bad);
    }
}

unittest // Without the file it is this computer
{
    import engine.platform.securefiles : TemporaryDirectory;
    import std.exception : assertThrown;
    import std.file : mkdir, write;
    import std.path : buildPath;

    auto directory = TemporaryDirectory.create();
    assert(serverAddress(directory.path) == here);
    mkdir(buildPath(directory.path, "local"));
    assert(serverAddress(directory.path) == here);
    write(buildPath(directory.path, path), "100.64.9.9\n");
    assert(serverAddress(directory.path) == "100.64.9.9");
    write(buildPath(directory.path, path), "");
    assertThrown(serverAddress(directory.path));
}

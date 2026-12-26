/// What tools/pack.sh puts into the folder for a friend, and what it never does. The script is the real one, the files are made here.
module engine.apps.studio.test.packing;

import engine.platform.securefiles : TemporaryDirectory;
import std.algorithm : canFind, map, sort;
import std.array : array, join, split;
import std.conv : text;
import std.file : dirEntries, mkdirRecurse, read, readText, remove, SpanMode, symlink, write;
import std.path : absolutePath, buildPath, dirName, relativePath;
import std.process : execute;
import std.string : representation, strip;

private enum libraries = ["libssl-3-x64.dll", "libcrypto-3-x64.dll", "libfreetype-6.dll"];

private void put(string root, const string[string] files)
{
    foreach (name, text; files)
    {
        const path = buildPath(root, name);
        mkdirRecurse(path.dirName);
        write(path, text);
    }
}

/// Runs lines of bash that know the functions of the script, and the libraries that lie here in place of the real ones.
private auto run(string root, string lines)
{
    return execute(["bash", "-c", "source " ~ absolutePath("../../tools/pack.sh") ~ "; cd " ~ root ~ "; libraries=$(cd built 2> /dev/null && sha256sum *.dll); " ~ lines]);
}

private string shell(string root, string lines)
{
    const did = execute(["bash", "-euc", "cd " ~ root ~ "; " ~ lines]);
    assert(did.status == 0, did.output);
    return did.output;
}

/// A computer with everything in its folder local, a clean copy of a commit, what was built, and the finished folder out.
private TemporaryDirectory packed()
{
    auto folder = TemporaryDirectory.create();
    const root = folder.path;
    put(root, [
        "copy/data/ui/widgets.txt": "a", "copy/data/free/files/body.mesh": "b", "copy/data/free/files/akari.mesh": "b", "copy/data/free/files/ink-one.rgba": "b", "copy/data/free/people.txt": "[akari]\nlook = akari\n",
        "copy/data/auth/limits.txt": "c", "copy/data/maps/small_arena/map_solids.txt": "c", "copy/assets/CREDITS.md": "| body.mesh | somebody, some@example.org |\nThe pictures `ink-*.rgba` are ours",
        "copy/apps/studio/windows/licences/OpenSSL.txt": "e", "copy/apps/studio/windows/play.bat": "f", "copy/SERVER.md": "g",
        "built/studio.exe": "MZ", "built/libssl-3-x64.dll": "i", "built/libcrypto-3-x64.dll": "j other@example.org", "built/libfreetype-6.dll": "k", "built/play.bat": "f",
        "built/server": "l", "built/studio.map": "m",
        "local/address.txt": "100.64.0.1\n", "local/content.txt": "wow\n",
        "local/auth/ticket.key": "00112233445566778899aabbccddeeff0123456789abcdef0123456789abcdef", "local/server/ticket.pub": "p",
        "local/session.txt": "a session that is good", "local/bars.txt": "r", "local/keys.txt": "s", "local/evening.txt": "t", "local/server/evening.txt": "u",
        "local/auth/mail/1.txt": "To: bo@example.org\nYour code: 12345678", "local/auth/database.txt": "host=/x dbname=accounts password=quite-secret", "local/server/database.txt": "x", "local/play/server.txt": "y",
    ]);
    shell(root, "for of in auth server; do openssl genpkey -quiet -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out local/$of/key.pem;"
        ~ " openssl req -x509 -new -key local/$of/key.pem -subj /CN=server -out local/$of/certificate.pem 2> /dev/null;"
        ~ " openssl x509 -in local/$of/certificate.pem -outform der | sha256sum | cut -d ' ' -f 1 > local/$of/fingerprint.txt; done");
    const gathered = run(root, "gather copy built local out && inspect copy out local");
    assert(gathered.status == 0, gathered.output);
    return folder;
}

unittest // Beside what is on the list lie a key, a ticket, a session, bars and more. None gets in, and each is refused when somebody puts it in by hand
{
    auto folder = packed();
    const root = folder.path;
    string[] names;
    foreach (entry; dirEntries(buildPath(root, "out"), SpanMode.depth))
        if (entry.isFile)
            names ~= relativePath(entry.name, buildPath(root, "out"));
    names.sort();
    assert(names == ["data/free/files/akari.mesh", "data/free/files/body.mesh", "data/free/files/ink-one.rgba", "data/free/people.txt", "data/ui/widgets.txt", "libcrypto-3-x64.dll", "libfreetype-6.dll",
        "libssl-3-x64.dll", "licences/CREDITS.md", "licences/OpenSSL.txt", "local/address.txt", "local/auth/fingerprint.txt", "local/content.txt", "local/server/fingerprint.txt", "play.bat",
        "studio.exe"], names.join(" "));
    assert(readText(buildPath(root, "out/local/content.txt")) == "free\n");

    foreach (odd; ["local/auth/key.pem", "local/auth/certificate.pem", "local/auth/ticket.key", "local/server/ticket.pub", "local/session.txt", "local/bars.txt", "local/evening.txt",
        "local/auth/database.txt", "session.txt", "address.txt", "server", "data/extra.txt", "data/auth/limits.txt", "game-log.txt", "studio.map", "licences/other.txt", "a b.txt", ".hidden", "other.dll"])
    {
        put(root, ["out/" ~ odd: "harmless"]);
        const refused = run(root, "inspect copy out local");
        assert(refused.status == 1 && refused.output.canFind(odd ~ " is not on the list"), odd ~ ": " ~ refused.output);
        remove(buildPath(root, "out", odd));
        shell(root, "find out -type d -empty -delete");
    }
    mkdirRecurse(buildPath(root, "out/somebody"));
    assert(run(root, "inspect copy out local").output.canFind("an empty folder"));
}

unittest // Each right file with something wrong in it. What is refused is never repeated
{
    auto folder = packed();
    const root = folder.path;
    void refuses(string file, const(void)[] bytes, string why, bool isCommitted = false)
    {
        const path = buildPath(root, "out", file), before = read(path);
        write(path, bytes);
        if (isCommitted)
            write(buildPath(root, "copy", file), bytes);
        const said = run(root, "inspect copy out local");
        assert(said.status == 1 && said.output.canFind(why), text(file, ", ", why, ", ", bytes, ": ", said));
        foreach (secret; ["quite-secret", "00112233", "bo@example", "a session that"])
            assert(!said.output.canFind(secret));
        write(path, before);
        if (isCommitted)
            write(buildPath(root, "copy", file), before);
    }
    static immutable(ubyte)[] bytes(string hex)
    {
        import std.conv : to;
        import std.range : chunks;

        return hex.representation.chunks(2).map!(two => (cast(string) two).to!ubyte(16)).array.idup;
    }
    static immutable(ubyte)[] wide(string text) => text.representation.map!(one => cast(immutable(ubyte)[]) [one, 0]).join;
    const me = execute(["id", "-un"]).output.strip;
    const own = readText(buildPath(root, "local/auth/key.pem"));
    const scalar = shell(root, "openssl pkey -in local/server/key.pem -noout -text | sed -n '/^priv:/,/^pub:/p' | grep '^ ' | tr -d ' :\\n'");
    const other = shell(root, "openssl genpkey -algorithm ed25519 -outform der | xxd -p | tr -d '\\n'");
    const ticket = readText(buildPath(root, "local/auth/ticket.key"));

    // in the program, which is new each time
    enum known = "a secret of this computer, or a private key, is in";
    foreach (odd; [bytes(scalar), bytes(other), bytes(ticket), ticket.representation, ticket[0 .. 64].representation, wide(ticket), own.split("\n")[1].representation,
        "a session that is good".representation, "quite-secret".representation])
        refuses("studio.exe", cast(ubyte[]) [0xff, 0xfe, 0x80] ~ odd ~ cast(ubyte[]) [0xff, 0xc3, 0x28], known);
    refuses("studio.exe", "MZ" ~ own, "a private key is in");
    refuses("studio.exe", "MZ\0somebody@example.org\0", "a mail address is in");
    refuses("studio.exe", wide("somebody@example.org"), "a mail address is in");
    refuses("studio.exe", "host=/y dbname=z", "the way to a database");
    refuses("studio.exe", "password=abc", "the way to a database");
    refuses("studio.exe", cast(ubyte[]) [0xff, 0xfe, 0x80] ~ me.representation ~ cast(ubyte[]) [0xff, 0xc3], "the name of this computer's user");
    refuses("studio.exe", cast(ubyte[]) [0xff, 0xfe, 0x80] ~ wide(me) ~ cast(ubyte[]) [0xff, 0xc3], "the name of this computer's user");
    refuses("studio.exe", "", "studio.exe is missing");

    // what is known letter by letter
    enum changed = "or it is not what the list says";
    foreach (file; ["libssl-3-x64.dll", "play.bat", "licences/CREDITS.md", "licences/OpenSSL.txt", "data/ui/widgets.txt", "local/address.txt", "local/content.txt"])
        refuses(file, "changed", changed);
    refuses("local/auth/fingerprint.txt", "a ticket", "something else than a fingerprint");
    refuses("local/auth/fingerprint.txt", ticket, "is not the fingerprint of the certificate");
    refuses("local/auth/fingerprint.txt", read(buildPath(root, "local/server/fingerprint.txt")), "is not the fingerprint of the certificate");

    // what somebody has committed
    refuses("data/ui/widgets.txt", ticket, known, true);
    refuses("data/ui/widgets.txt", "somebody@example.org", "a mail address is in", true);
    foreach (begin; ["BLP2", "MD20", "WDBC", "REVM", "SKIN", "MPQ\x1a"])
        foreach (file; ["data/free/files/body.mesh", "data/ui/widgets.txt"])
            refuses(file, begin ~ "xxxx", "a file of WoW", true);
    foreach (name, why; ["icon.blp": changed, "strange.mesh": "is not named in assets/CREDITS.md", "body.wav": "is not named in assets/CREDITS.md"])
    {
        foreach (at; ["copy", "out"])
            write(buildPath(root, at, "data/free/files", name), "x");
        const said = run(root, "inspect copy out local");
        assert(said.status == 1 && said.output.canFind(name ~ " ") && said.output.canFind(why), said.output);
        foreach (at; ["copy", "out"])
            remove(buildPath(root, at, "data/free/files", name));
    }
    assert(run(root, "inspect copy out local").status == 0);

    foreach (file; ["data/ui/widgets.txt", "data/free/files/ink-one.rgba"])
    {
        const before = read(buildPath(root, "out", file));
        remove(buildPath(root, "out", file));
        shell(root, "find out -type d -empty -delete");
        assert(run(root, "inspect copy out local").output.canFind(file ~ " is missing"));
        mkdirRecurse(buildPath(root, "out", file).dirName);
        write(buildPath(root, "out", file), before);
    }

    foreach (at; ["copy", "out"])       // nothing to compare with
        shell(root, "mv " ~ at ~ "/data " ~ at ~ ".data");
    assert(run(root, "inspect copy out local").output.canFind("holds no data of the game"));
    foreach (at; ["copy", "out"])
        shell(root, "mv " ~ at ~ ".data " ~ at ~ "/data");
    assert(run(root, "inspect copy out local").status == 0);

    // a key that cannot be read hides nothing: then nothing is said to be good
    write(buildPath(root, "local/server/key.pem"), "damaged");
    assert(run(root, "inspect copy out local").output.canFind("cannot be read"));
    write(buildPath(root, "local/server/key.pem"), own);
    symlink("/etc/hostname", buildPath(root, "out/data/ui/link"));
    assert(run(root, "inspect copy out local").output.canFind("no file and no folder"));
}

unittest // The real data with made-up keys: each file of it is named in assets/CREDITS.md so that the last look can read it
{
    auto folder = packed();
    const root = folder.path, data = absolutePath("../../data");
    // The tree of tools/check.sh has only the folders of a package, not what lies beside them. Data is a link there, so the credits are found where it leads
    shell(root, "rm -r copy/data copy/assets out; mkdir copy/assets; cp -rL " ~ data ~ " copy/data; cp \"$(readlink -f " ~ data ~ ")/../assets/CREDITS.md\" copy/assets");
    const did = run(root, "gather copy built local out && inspect copy out local");
    assert(did.status == 0, did.output);
}

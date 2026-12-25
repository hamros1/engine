/// What tools/pack.sh puts into the folder for a friend, and what it never does. The script is the real one, the files are made here.
module engine.apps.studio.test.packing;

import engine.platform.securefiles : TemporaryDirectory;
import std.algorithm : canFind, sort;
import std.array : array, join;
import std.file : dirEntries, mkdirRecurse, readText, remove, SpanMode, symlink, write;
import std.path : absolutePath, buildPath, dirName, relativePath;
import std.process : environment, execute;

private enum pin = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef";
private enum secret = "-----BEGIN PRIVATE KEY-----\nnobody may read this\n-----END PRIVATE KEY-----\n";

private void put(string root, const string[string] files)
{
    foreach (name, text; files)
    {
        const path = buildPath(root, name);
        mkdirRecurse(path.dirName);
        write(path, text);
    }
}

/// Runs lines of bash that know the functions of the script.
private auto run(string root, string lines)
{
    return execute(["bash", "-c", "source " ~ absolutePath("../../tools/pack.sh") ~ "; cd " ~ root ~ "; " ~ lines]);
}

unittest // Beside what is on the list lie a key, a ticket, a session, bars and more. None gets in, and each is refused when somebody puts it in by hand
{
    auto folder = TemporaryDirectory.create();
    const root = folder.path;
    put(root, [
        "copy/data/ui/widgets.txt": "a", "copy/data/free/files/body.mesh": "b", "copy/data/auth/limits.txt": "c", "copy/data/maps/small_arena/map_solids.txt": "c", "copy/assets/CREDITS.md": "d",
        "copy/apps/studio/windows/licences/OpenSSL.txt": "e", "copy/apps/studio/windows/play.bat": "f", "copy/SERVER.md": "g",
        "built/studio.exe": "h", "built/libssl-3-x64.dll": "i", "built/libcrypto-3-x64.dll": "j", "built/libfreetype-6.dll": "k", "built/play.bat": "f",
        "built/server": "l", "built/studio.map": "m",
        "local/address.txt": "100.64.0.1\n", "local/content.txt": "wow\n", "local/auth/fingerprint.txt": pin ~ "\n", "local/server/fingerprint.txt": pin ~ "\n",
        "local/auth/key.pem": secret, "local/auth/certificate.pem": "n", "local/auth/ticket.key": "o", "local/server/ticket.pub": "p", "local/server/key.pem": secret,
        "local/session.txt": "q", "local/bars.txt": "r", "local/keys.txt": "s", "local/evening.txt": "t", "local/server/evening.txt": "u", "local/auth/mail/1.txt": "v",
        "local/auth/database.txt": "w", "local/server/database.txt": "x", "local/play/server.txt": "y",
    ]);
    const gathered = run(root, "gather copy built local out && inspect copy out");
    assert(gathered.status == 0, gathered.output);
    auto files = dirEntries(buildPath(root, "out"), SpanMode.depth).array;
    string[] names;
    foreach (entry; files)
        if (entry.isFile)
            names ~= relativePath(entry.name, buildPath(root, "out"));
    names.sort();
    assert(names == ["data/free/files/body.mesh", "data/ui/widgets.txt", "libcrypto-3-x64.dll", "libfreetype-6.dll", "libssl-3-x64.dll", "licences/CREDITS.md", "licences/OpenSSL.txt",
        "local/address.txt", "local/auth/fingerprint.txt", "local/content.txt", "local/server/fingerprint.txt", "play.bat", "studio.exe"], names.join(" "));
    assert(readText(buildPath(root, "out/local/content.txt")) == "free\n");

    foreach (odd; ["local/auth/key.pem", "local/auth/certificate.pem", "local/auth/ticket.key", "local/server/ticket.pub", "local/session.txt", "local/bars.txt", "local/evening.txt",
        "local/auth/database.txt", "session.txt", "address.txt", "server", "data/extra.txt", "data/auth/limits.txt", "game-log.txt", "studio.map", "licences/other.txt", "a b.txt", ".hidden"])
    {
        put(root, ["out/" ~ odd: "harmless"]);
        const refused = run(root, "inspect copy out");
        assert(refused.status == 1 && refused.output.canFind(odd ~ " is not on the list"), odd ~ ": " ~ refused.output);
        remove(buildPath(root, "out", odd));
    }
    assert(run(root, "inspect copy out").status == 0);
}

unittest // Within the right files: a key, the name of the user, a changed table, something else than a fingerprint, a link, and something that is missing
{
    auto folder = TemporaryDirectory.create();
    const root = folder.path;
    void fill()
    {
        assert(execute(["rm", "-rf", buildPath(root, "out")]).status == 0);
        foreach (at; ["copy/", "out/"])
            put(root, [at ~ "data/ui/widgets.txt": "a"]);
        put(root, ["copy/assets/CREDITS.md": "d", "out/licences/CREDITS.md": "d", "out/studio.exe": "h", "out/libssl-3-x64.dll": "i", "out/libcrypto-3-x64.dll": "j",
            "out/libfreetype-6.dll": "k", "out/play.bat": "f", "out/local/address.txt": "100.64.0.1\n", "out/local/content.txt": "free\n",
            "out/local/auth/fingerprint.txt": pin, "out/local/server/fingerprint.txt": pin]);
    }
    void refuses(string file, string text, string why)
    {
        fill();
        put(root, ["out/" ~ file: text]);
        const said = run(root, "inspect copy out");
        assert(said.status == 1 && said.output.canFind(why), file ~ ": " ~ said.output);
    }
    fill();
    assert(run(root, "inspect copy out").status == 0);
    const me = execute(["id", "-un"]).output[0 .. $ - 1];
    refuses("studio.exe", "MZ" ~ secret, "a private key is in");
    refuses("studio.exe", "MZ\0 C:/Users/" ~ me ~ "/x", "the name of this computer's user");
    string wide;
    foreach (char c; me)
        wide ~= c ~ "\0";
    refuses("libssl-3-x64.dll", "MZ\0\0" ~ wide, "the name of this computer's user");
    refuses("play.bat", "cd " ~ environment["HOME"], "the name of this computer's user");
    refuses("data/ui/widgets.txt", "changed", "is not on the list");
    refuses("local/auth/fingerprint.txt", "a ticket", "something else than a fingerprint");
    refuses("local/address.txt", "", "local/address.txt is missing");
    fill();
    symlink("/etc/hostname", buildPath(root, "out/data/ui/link"));
    assert(run(root, "inspect copy out").output.canFind("no file and no folder"));
}

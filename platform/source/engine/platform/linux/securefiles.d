module engine.platform.linux.securefiles;

import core.stdc.errno : errno, ENOENT, EINTR;
import core.stdc.stdio : rename;
import core.sys.posix.fcntl : open, O_CREAT, O_RDWR, O_RDONLY, O_NOFOLLOW, O_CLOEXEC, O_NONBLOCK;
import core.sys.posix.sys.stat : fstat, stat_t, S_ISREG;
import core.sys.posix.unistd : close, read, write, geteuid, unlink;
import std.exception : enforce;
import std.file : mkdirRecurse, rmdirRecurse, tempDir;
import std.path : buildPath, dirName;
import std.string : fromStringz, toStringz;

private extern (C)
{
    int mkostemp(char* pattern, int flags);
    char* mkdtemp(char* pattern);
    int flock(int fd, int operation);
}

private bool isPrivateFile(ref stat_t info)
{
    return S_ISREG(info.st_mode) && info.st_uid == geteuid() && (info.st_mode & 0x3F) == 0;
}

/// Serialize first-start creation and rotation for a local identity directory.
final class PrivateDirectoryLock
{
    private int fd = -1;

    this(string folder)
    {
        mkdirRecurse(folder);
        const path = buildPath(folder, ".identity.lock");
        enum ownerReadWrite = 0x180;       // 0600
        fd = open(path.toStringz, O_CREAT | O_RDWR | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK, ownerReadWrite);
        enforce(fd >= 0, "cannot open identity lock");
        scope (failure) release();
        stat_t info;
        enforce(fstat(fd, &info) == 0 && isPrivateFile(info), "invalid identity lock");
        enum exclusive = 2;                // LOCK_EX
        while (flock(fd, exclusive) != 0)
            enforce(errno == EINTR, "cannot lock identity directory");
    }

    ~this() { release(); }

    void release()
    {
        if (fd >= 0)
            close(fd);
        fd = -1;
    }
}

/// A temporary directory removed at the end of its lexical scope.
struct TemporaryDirectory
{
    private string folder;
    @disable this(this);

    static TemporaryDirectory create()
    {
        auto pattern = (buildPath(tempDir, "engine-XXXXXX") ~ '\0').dup;
        auto name = mkdtemp(pattern.ptr);
        enforce(name !is null, "cannot create temporary directory");
        return TemporaryDirectory(name.fromStringz.idup);
    }

    string path() const { return folder; }

    ~this()
    {
        if (folder.length)
            rmdirRecurse(folder);
    }
}

/// Empty for a missing file. The file itself must be regular and readable by its owner only.
string readPrivateText(string path)
{
    const fd = open(path.toStringz, O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK);
    if (fd < 0 && errno == ENOENT)
        return null;
    enforce(fd >= 0, "cannot open private file");
    scope (exit) close(fd);

    stat_t info;
    enum maxSize = 65_536;
    enforce(fstat(fd, &info) == 0 && isPrivateFile(info) && info.st_size >= 0 && info.st_size <= maxSize, "invalid private file");

    char[] bytes = new char[cast(size_t) info.st_size];
    size_t readBytes;
    while (readBytes < bytes.length)
    {
        const n = read(fd, bytes.ptr + readBytes, bytes.length - readBytes);
        if (n < 0 && errno == EINTR)
            continue;
        enforce(n > 0, "cannot read private file");
        readBytes += n;
    }
    return bytes.idup;
}

/// Writes with mode 0600 from creation, then replaces the destination in one rename.
void writePrivateText(string path, scope const(char)[] text)
{
    mkdirRecurse(path.dirName);
    auto temporary = (path ~ ".XXXXXX\0").dup;
    const fd = mkostemp(temporary.ptr, O_CLOEXEC);
    enforce(fd >= 0, "cannot create private file");
    scope (exit)
    {
        close(fd);
        unlink(temporary.ptr);
    }

    while (text.length != 0)
    {
        const n = write(fd, text.ptr, text.length);
        if (n < 0 && errno == EINTR)
            continue;
        enforce(n > 0, "cannot write private file");
        text = text[n .. $];
    }
    enforce(rename(temporary.ptr, path.toStringz) == 0, "cannot replace private file");
}

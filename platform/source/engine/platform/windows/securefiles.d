/// Files that only their owner may read, on Windows: what mode 0600 is on Linux is here a list of rights with one entry.
module engine.platform.windows.securefiles;

import core.sys.windows.aclapi : GetSecurityInfo;
import core.sys.windows.accctrl : SE_OBJECT_TYPE;
import core.sys.windows.windows;
import std.exception : enforce;
import std.file : mkdirRecurse, rmdirRecurse, tempDir;
import std.path : buildPath, dirName;
import std.utf : toUTF16z;

/// Serialize first-start creation and rotation for a local identity directory.
final class PrivateDirectoryLock
{
    private HANDLE file = INVALID_HANDLE_VALUE;

    this(string folder)
    {
        mkdirRecurse(folder);
        auto rights = OwnerOnly.make(false);
        file = CreateFileW(buildPath(folder, ".identity.lock").toUTF16z, GENERIC_READ | GENERIC_WRITE,
            FILE_SHARE_READ | FILE_SHARE_WRITE, rights.attributes, OPEN_ALWAYS, FILE_FLAG_OPEN_REPARSE_POINT, null);
        enforce(file != INVALID_HANDLE_VALUE, "cannot open identity lock");
        scope (failure) release();
        enforce(isPrivateFile(file), "invalid identity lock");
        OVERLAPPED from;
        enforce(LockFileEx(file, LOCKFILE_EXCLUSIVE_LOCK, 0, 1, 0, &from), "cannot lock identity directory");
    }

    ~this() { release(); }

    void release()
    {
        if (file == INVALID_HANDLE_VALUE)
            return;
        OVERLAPPED from;
        UnlockFileEx(file, 0, 1, 0, &from);     // closing does it too, but Windows does not say when
        CloseHandle(file);
        file = INVALID_HANDLE_VALUE;
    }
}

/// A temporary directory removed at the end of its lexical scope.
struct TemporaryDirectory
{
    private string folder;
    @disable this(this);

    static TemporaryDirectory create()
    {
        auto rights = OwnerOnly.make(true);
        const start = buildPath(tempDir, "engine-");
        foreach (_; 0 .. manyTries)
        {
            const name = start ~ sixLetters;
            if (CreateDirectoryW(name.toUTF16z, rights.attributes))
                return TemporaryDirectory(name);
            enforce(GetLastError() == ERROR_ALREADY_EXISTS, "cannot create temporary directory");
        }
        throw new Exception("cannot create temporary directory");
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
    auto file = CreateFileW(path.toUTF16z, GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, null, OPEN_EXISTING,
        FILE_FLAG_OPEN_REPARSE_POINT, null);
    if (file == INVALID_HANDLE_VALUE)
    {
        const error = GetLastError();
        enforce(error == ERROR_FILE_NOT_FOUND || error == ERROR_PATH_NOT_FOUND, "cannot open private file");
        return null;
    }
    scope (exit) CloseHandle(file);

    enum maxSize = 65_536;
    LARGE_INTEGER size;
    enforce(isPrivateFile(file) && GetFileSizeEx(file, &size) && size.QuadPart >= 0 && size.QuadPart <= maxSize, "invalid private file");

    char[] bytes = new char[cast(size_t) size.QuadPart];
    size_t readBytes;
    while (readBytes < bytes.length)
    {
        uint n;
        enforce(ReadFile(file, bytes.ptr + readBytes, cast(uint)(bytes.length - readBytes), &n, null) && n > 0, "cannot read private file");
        readBytes += n;
    }
    return bytes.idup;
}

/// Writes with the rights of its owner alone from creation, then replaces the destination in one rename.
void writePrivateText(string path, scope const(char)[] text)
{
    mkdirRecurse(path.dirName);
    auto rights = OwnerOnly.make(false);
    string temporary;
    HANDLE file = INVALID_HANDLE_VALUE;
    foreach (_; 0 .. manyTries)
    {
        temporary = path ~ "." ~ sixLetters;
        file = CreateFileW(temporary.toUTF16z, GENERIC_WRITE, 0, rights.attributes, CREATE_NEW, FILE_ATTRIBUTE_NORMAL, null);
        if (file != INVALID_HANDLE_VALUE || GetLastError() != ERROR_FILE_EXISTS)
            break;
    }
    enforce(file != INVALID_HANDLE_VALUE, "cannot create private file");
    scope (exit)
        DeleteFileW(temporary.toUTF16z);        // it is there no more when all went well
    {
        scope (exit) CloseHandle(file);
        while (text.length != 0)
        {
            uint n;
            enforce(WriteFile(file, text.ptr, cast(uint) text.length, &n, null) && n > 0, "cannot write private file");
            text = text[n .. $];
        }
    }
    // Within one folder the file keeps its rights. A program that looks for viruses can hold the old one for a moment.
    foreach (_; 0 .. manyTries)
    {
        if (MoveFileExW(temporary.toUTF16z, path.toUTF16z, MOVEFILE_REPLACE_EXISTING))
            return;
        const error = GetLastError();
        if (error != ERROR_ACCESS_DENIED && error != ERROR_SHARING_VIOLATION)
            break;
        Sleep(20);
    }
    throw new Exception("cannot replace private file");
}

private enum manyTries = 20;

private string sixLetters()
{
    import std.random : uniform, unpredictableSeed, Random;

    auto random = Random(unpredictableSeed);
    char[6] letters;
    foreach (ref letter; letters)
        letter = cast(char) uniform!"[]"('a', 'z', random);
    return letters.idup;
}

/// The user that this program runs for.
private struct User
{
    private align (8) ubyte[256] bytes;

    static User now()
    {
        User user;
        HANDLE token;
        enforce(OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &token), "cannot ask for the user");
        scope (exit) CloseHandle(token);
        uint size;
        enforce(GetTokenInformation(token, TOKEN_INFORMATION_CLASS.TokenUser, user.bytes.ptr, user.bytes.length, &size), "cannot ask for the user");
        return user;
    }

    /// Points into the user's own bytes, so it is asked for again after each copy.
    PSID id()
    {
        // The bytes may have moved since Windows wrote the pointer. What it points to lies right behind the record.
        return cast(PSID)(bytes.ptr + TOKEN_USER.sizeof);
    }
}

/// What a new file or folder gets: it belongs to the user, nobody else has any right, and it inherits none.
private struct OwnerOnly
{
    private SECURITY_ATTRIBUTES given;
    @disable this(this);

    static OwnerOnly make(bool folder)
    {
        import std.conv : to;

        auto user = User.now;
        wchar* name;
        enforce(ConvertSidToStringSidW(user.id, &name), "cannot name the user");
        scope (exit) LocalFree(name);
        const id = name[0 .. lstrlenW(name)].to!string;
        const words = "O:" ~ id ~ "D:P(A;" ~ (folder ? "OICI" : "") ~ ";FA;;;" ~ id ~ ")";
        OwnerOnly result;
        enum newest = 1;                        // SDDL_REVISION_1
        enforce(ConvertStringSecurityDescriptorToSecurityDescriptorW(words.toUTF16z, newest, &result.given.lpSecurityDescriptor, null),
            "cannot make private rights");
        return result;
    }

    ~this()
    {
        LocalFree(given.lpSecurityDescriptor);
    }

    SECURITY_ATTRIBUTES* attributes() return
    {
        given.nLength = given.sizeof;
        return &given;
    }
}

/// Besides its owner only the system itself may have rights to it. That can read everything anyway, like root on Linux.
private bool isPrivateFile(HANDLE file)
{
    enum theSystem = 22;                        // WinLocalSystemSid
    BY_HANDLE_FILE_INFORMATION info;
    enum notRegular = FILE_ATTRIBUTE_DIRECTORY | FILE_ATTRIBUTE_REPARSE_POINT | FILE_ATTRIBUTE_DEVICE;
    if (GetFileType(file) != FILE_TYPE_DISK || !GetFileInformationByHandle(file, &info) || info.dwFileAttributes & notRegular)
        return false;
    PSID owner;
    PACL list;
    PSECURITY_DESCRIPTOR whole;
    if (GetSecurityInfo(file, SE_OBJECT_TYPE.SE_FILE_OBJECT, OWNER_SECURITY_INFORMATION | DACL_SECURITY_INFORMATION, &owner, null, &list, null, &whole) != 0)
        return false;
    scope (exit) LocalFree(whole);
    auto user = User.now;
    if (!owner || !EqualSid(owner, user.id) || !list)       // without a list everybody has every right
        return false;
    foreach (i; 0 .. list.AceCount)
    {
        void* entry;
        if (!GetAce(list, i, &entry))
            return false;
        auto one = cast(ACCESS_ALLOWED_ACE*) entry;
        auto id = cast(PSID) &one.SidStart;
        if (one.Header.AceType != ACCESS_ALLOWED_ACE_TYPE || !EqualSid(id, user.id) && !IsWellKnownSid(id, theSystem))
            return false;
    }
    return true;
}

private extern (Windows) nothrow @nogc
{
    int IsWellKnownSid(PSID id, int which);
    int ConvertSidToStringSidW(PSID id, wchar** text);
    int ConvertStringSecurityDescriptorToSecurityDescriptorW(const(wchar)* text, uint revision, void** result, uint* size);
}

unittest // Written, replaced and read again, also under a name with a space and letters that are not English. Nothing else is left behind
{
    import std.algorithm : count;
    import std.file : dirEntries, SpanMode, write;
    import std.exception : assertThrown;

    string folder;
    {
        auto directory = TemporaryDirectory.create();
        folder = directory.path;
        const path = buildPath(folder, "Åsa Öberg 灯", "session.txt");
        assert(readPrivateText(path) is null);
        writePrivateText(path, "first");
        writePrivateText(path, "second\n");
        assert(readPrivateText(path) == "second\n");
        assert(dirEntries(path.dirName, SpanMode.shallow).count == 1);
        auto lock = new PrivateDirectoryLock(path.dirName);
        lock.release();
        auto again = new PrivateDirectoryLock(path.dirName);
        again.release();
    }
    assert(readPrivateText(buildPath(folder, "session.txt")) is null);
}

unittest // A file that others may read is refused, however it came there
{
    import std.exception : assertThrown;

    auto directory = TemporaryDirectory.create();
    const path = buildPath(directory.path, "open.txt");
    SECURITY_ATTRIBUTES open = {nLength: SECURITY_ATTRIBUTES.sizeof};
    enforce(ConvertStringSecurityDescriptorToSecurityDescriptorW("D:P(A;;FA;;;WD)"w.ptr, 1, &open.lpSecurityDescriptor, null));
    scope (exit) LocalFree(open.lpSecurityDescriptor);
    auto file = CreateFileW(path.toUTF16z, GENERIC_WRITE, 0, &open, CREATE_NEW, FILE_ATTRIBUTE_NORMAL, null);
    assert(file != INVALID_HANDLE_VALUE);
    CloseHandle(file);
    assertThrown(readPrivateText(path));
}

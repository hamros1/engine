/// The protocol of auth: one request at a time, and one answer to each. It has opcodes of its own. Audit 8, section 5.
module engine.protocol.authmessages;

import engine.core.bytes : ByteWriter, WireException;
import engine.core.table : MaxLength;
import engine.protocol.codec : decode, encode;
import engine.protocol.schema : bodySize, wireLayout;
import std.meta : AliasSeq, staticIndexOf;

enum AuthOpcode : ushort
{
    register = 1, confirm = 2, login = 3, resume = 4, forgot = 5, setPassword = 6, logout = 7, authAnswer = 8, session = 9,
}

enum AuthResult : ubyte
{
    codeSent = 1,           /// also when there was no reason to send one: nobody learns who has an account
    wrongLogin = 2,         /// the address or the password. Nobody is told which
    wrongCode = 3,          /// or an old one, or one that had too many mistakes
    wait = 4,
    badEmail = 5, badPassword = 6, commonPassword = 7,
    noSession = 8,          /// it is over, or never was
    loggedOut = 9,
    noStorage = 10,
    done = 11,              /// never sent: a Session is
}

/// Passwords are counted in letters by auth. This is what fits into the message.
enum mostPasswordBytes = 512, mostEmailBytes = 254;

struct Register
{
    @MaxLength(mostEmailBytes) string email;
    @MaxLength(mostPasswordBytes) string password;
}

/// With the password again, or somebody who had asked for the same address in the meantime would get theirs into it.
struct Confirm
{
    @MaxLength(mostEmailBytes) string email;
    @MaxLength(mostPasswordBytes) string password;
    @MaxLength(8) string code;
    bool stays;
}

struct Login
{
    @MaxLength(mostEmailBytes) string email;
    @MaxLength(mostPasswordBytes) string password;
    bool stays;
}

/// A new ticket for whoever is logged in.
struct Resume
{
    ubyte[32] token;
}

struct Forgot
{
    @MaxLength(mostEmailBytes) string email;
}

/// Ends every session of the account but the one that this gives.
struct SetPassword
{
    @MaxLength(mostEmailBytes) string email;
    @MaxLength(mostPasswordBytes) string password;
    @MaxLength(8) string code;
    bool stays;
}

struct Logout
{
    ubyte[32] token;
}

struct AuthAnswer
{
    AuthResult result;
    uint waitMs;
}

/// The token takes the place of the one before it. The ticket opens the gate once, within a minute.
struct Session
{
    ubyte[32] token;
    long endsMs;
    @MaxLength(64) string gate;
    @MaxLength(256) ubyte[] ticket;
}

alias AuthMessages = AliasSeq!(Register, Confirm, Login, Resume, Forgot, SetPassword, Logout, AuthAnswer, Session);

/// In the order of the opcodes.
enum opcodeOf(T) = cast(AuthOpcode)(staticIndexOf!(T, AuthMessages) + 1);

static foreach (i, T; AuthMessages)
    static assert(__traits(identifier, T)[1 .. $] == __traits(allMembers, AuthOpcode)[i][1 .. $] && bodySize!T.max < 1200);

ubyte[] bodyOf(T)(const T message)
{
    ByteWriter writer;
    encode(writer, message);
    return writer.bytes.dup;
}

unittest // The name in TLS (authAlpn) has a number at its end. When this changes, that number must, and then this line
{
    import engine.core.hash : stableHash;
    import std.conv : text;

    string all;
    static foreach (T; AuthMessages)
        all ~= wireLayout!T;
    assert(stableHash(all) == 904947119797305081, text(stableHash(all)));
    const login = Login("a@b.c", "a long password", true);
    assert(decode!Login(bodyOf(login)) == login);
}

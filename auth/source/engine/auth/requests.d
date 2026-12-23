/// What a client asks of auth, and what comes back from the thread with the database. No log ever gets one of these.
module engine.auth.requests;

import engine.protocol.authmessages : AuthResult;

struct Ask
{
    enum Kind { register, confirm, login, resume, forgot, setPassword, logout, clean }

    Kind kind;
    ulong number;                   /// the reply has the same
    string email, password;
    string code;
    string place;                   /// in the network
    bool stays;                     /// for 30 days
    ubyte[32] token;                /// of the session that is there
    // made before the work begins, so that doing it twice gives the same
    ubyte[32] newToken;
    string newCode;
    long untilMs;                   /// nobody waits for the answer after this, since 1970. 0: always
}

struct Mail
{
    string to, title, text;
}

struct Reply
{
    ulong number;
    AuthResult result;
    uint waitMs;                    /// before the next try
    ulong account;                  /// who has a session now, or 0
    ubyte[32] token;
    long endsMs;                    /// of the session, since 1970
    Mail mail;                      /// to nobody: none
    string fault;                   /// not empty: the database refused it for this reason, which is a fault of ours
}

/// What the characters tell once an answer has come, each in the step in which it is so.
module engine.server.characters.news;

import engine.game.talks : MissionId;
import engine.protocol.social : SocialResult;
import engine.server.characters.records;
import engine.server.characters.relations : Known, Tie;

struct New
{
    ulong account;
    Made made;
}

/// What came of a wish.
struct Related
{
    ulong account;
    string by;                  /// their name
    string name;                /// as they wrote it, if there is nobody
    SocialResult result;        /// cannotSave: it was refused
    Known other;
    Tie before;
}

struct Reported
{
    ulong account, other;
    bool isSaved;
}

/// An answer about a world or a blueprint. With a fault nothing was done.
struct OfWorld
{
    WorldAsk ask;
    WorldAnswer answer;
    string fault;
}

/// Somebody has done a mission, and it is saved.
struct Won
{
    ulong account;
    MissionId mission;
    bool isNew;                 /// for the first time
}

/// Somebody's rating is another one, and it is saved.
struct Rated
{
    ulong account;
    Rating rating;
}

/// What somebody owns was to change.
struct Changed
{
    ulong account, request;
    bool isSaved;               /// otherwise it was refused, and nothing has changed
}

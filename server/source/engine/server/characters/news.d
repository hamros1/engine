/// What came of the requests to the records, as everybody else hears of it: each once, in the step in which it is so.
module engine.server.characters.news;

import engine.game.talks : MissionId;
import engine.protocol.social : SocialResult;
import engine.server.characters.records : Made;
import engine.server.characters.relations : Known, Tie;

/// Somebody asked for a new character.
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

/// Lines of another player were reported.
struct Reported
{
    ulong account, other;
    bool isSaved;
}

/// Somebody has done a mission, and it is saved.
struct Won
{
    ulong account;
    MissionId mission;
    bool isNew;                 /// for the first time
}

/// What somebody owns was to change.
struct Changed
{
    ulong account, request;
    bool isSaved;               /// otherwise it was refused, and nothing has changed
}

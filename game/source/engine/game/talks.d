/// What people have to say, and when. A page can offer a mission. The words are the client's.
module engine.game.talks;

import engine.core.ids : Id;
import engine.core.table : Key, Optional, Ref, Table;
import engine.game.looks : LookDef, LookId;
import engine.game.people : PersonDef, PersonId;
import std.algorithm : canFind;

alias TalkId = Id!"talk";
alias MissionId = Id!"mission";

@Table("missions") struct MissionDef
{
    @Key MissionId id;
    ubyte mostPlayers;                      /// on its side
    @Optional @Ref!LookDef LookId look;     /// theirs for ever, once they have done it
}

/// Newcomer: whoever has not played a match since they came. Told: only when a stage of a mission says it. The others ask about the mission of
/// their row: offer and done offer it, to somebody who has never done it and who has. Taken: they have said yes, and it waits.
enum TalkWhen : ubyte { always, newcomer, offer, done, taken, told }

/// Something that a person says. What it is stands with the texts, in the client.
@Table("talks") struct TalkDef
{
    @Key TalkId id;
    @Ref!PersonDef PersonId person;
    ubyte order;                            /// the lowest that fits is said
    TalkWhen when;
    @Optional @Ref!MissionDef MissionId mission;
}

/// What a person asks about whoever speaks to them.
struct TalkFacts
{
    uint played;                            /// matches since they came
    const(MissionId)[] done, taken;
}

/// Whether two answers belong under it.
bool isOffer(const ref TalkDef talk) pure nothrow @nogc @safe
{
    return talk.when == TalkWhen.offer || talk.when == TalkWhen.done;
}

private bool fits(const ref TalkDef talk, const ref TalkFacts facts) pure nothrow @nogc @safe
{
    const isDone = facts.done.canFind(talk.mission), isTaken = facts.taken.canFind(talk.mission);
    final switch (talk.when)
    {
    case TalkWhen.always:
        return true;
    case TalkWhen.newcomer:
        return !facts.played;
    case TalkWhen.offer:
        return !isDone && !isTaken;
    case TalkWhen.done:
        return isDone && !isTaken;
    case TalkWhen.taken:
        return isTaken;
    case TalkWhen.told:
        return false;
    }
}

/// An empty one if this person has nothing to say. Declined: they have just said no to an offer, and hear something else.
TalkDef talkFor(const TalkDef[] talks, PersonId person, const TalkFacts facts, bool declined = false) pure nothrow @nogc @safe
{
    TalkDef best;
    foreach (ref talk; talks)
        if (talk.person == person && fits(talk, facts) && !(declined && talk.isOffer) && (!best.id || talk.order < best.order))
            best = talk;
    return best;
}

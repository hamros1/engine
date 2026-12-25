/// What people have to say, when, and what one can answer. An answer can take a mission. The words are the client's.
module engine.game.talks;

import engine.core.ids : Id;
import engine.core.table : Key, MaxLength, Optional, Ref, Table;
import engine.game.looks : LookDef, LookId;
import engine.game.objectdefs : ObjectDef, ObjectId;
import engine.game.people : PersonDef, PersonId;
import engine.game.defs : TalentId;
import engine.game.talentdefs : TalentDef;
import std.algorithm : all, any, canFind, count, sort;
import std.conv : text;

alias TalkId = Id!"talk";
alias MissionId = Id!"mission";
alias ConditionId = Id!"condition";
alias TalkOptionId = Id!"talk option";

@Table("missions") struct MissionDef
{
    @Key MissionId id;
    ubyte mostPlayers;                      /// on its side
    @Optional @Ref!LookDef LookId look;     /// theirs for ever, once they have done it
    @Optional @Ref!MissionDef @MaxLength(4) MissionId[] after;    /// all of these must be done before one can take it. Whoever comes along with a friend needs none
}

/// MissionDone: how often they have won it. MissionTaken: they have said yes, and it waits. Played: matches since they came. PartySize: 1 for whoever is alone.
/// TitleWorn: the number of TitleWorn, so from 1 on any title and from 2 on one in gold. Heard: somebody has said this to them before, see TalkDef.kept.
/// Chosen: they have this talent now, such as a nature.
enum ConditionTest : ubyte { missionDone, missionTaken, played, partySize, titleWorn, heard, chosen }

/// What stands beside their name for everybody to see.
enum TitleWorn : ubyte { none, plain, gold }

/// One question about whoever speaks. There is no "or": that is a second row where the condition is used.
@Table("conditions") struct ConditionDef
{
    @Key ConditionId id;
    ConditionTest test;
    @Optional @Ref!MissionDef MissionId mission;    /// for the two that ask about one
    uint least = 1;                         /// it holds from so many on
    bool not;                               /// it holds below that
    @Optional @Ref!TalkDef TalkId talk;     /// for heard
    @Optional @Ref!TalentDef TalentId talent;       /// for chosen
}

/// Something that a person says, or that is written on a thing. What it is stands with the texts, in the client.
@Table("talks") struct TalkDef
{
    @Key TalkId id;
    @Optional @Ref!PersonDef PersonId person;
    ubyte order;                            /// whoever speaks to them hears the lowest that fits. 0: only where another row names it
    @Optional @Ref!ConditionDef @MaxLength(4) ConditionId[] conditions;   /// all of them
    @Optional @Ref!ObjectDef ObjectId object;       /// it is read on this instead
    bool kept;                              /// that they have heard it, for ever. Only for what answers them
}

/// Close: nothing more is said. Say: the next talk. Take: the mission is theirs to do, and the next talk is said. Greet: they are greeted anew, by what is so now.
/// Nature and forge: nothing more is said, and their own client opens the window for it.
enum OptionDoes : ubyte { close, say, take, greet, nature, forge }

/// An answer under a talk.
@Table("talk_options") struct TalkOptionDef
{
    enum uint most = 4;                     /// under one talk

    @Key TalkOptionId id;
    @Ref!TalkDef @MaxLength(4) TalkId[] talks;  /// under which it stands
    ubyte order;                            /// the lowest comes first
    @Optional @Ref!ConditionDef @MaxLength(4) ConditionId[] conditions;
    OptionDoes does;
    @Optional @Ref!TalkDef TalkId next;
    @Optional @Ref!MissionDef MissionId mission;
}

struct MissionDone
{
    MissionId mission;
    uint times;
}

/// What a person asks about whoever speaks to them.
struct TalkFacts
{
    uint played;                            /// matches since they came
    const(MissionDone)[] done;
    const(MissionId)[] taken;
    ubyte partySize = 1;
    TitleWorn title;
    const(TalkId)[] heard;                  /// those that are kept
    const(TalentId)[] chosen;

    uint timesDone(MissionId mission) const pure nothrow @nogc @safe
    {
        foreach (ref one; done)
            if (one.mission == mission)
                return one.times;
        return 0;
    }
}

/// Whether somebody has a mission for whoever looks at them, and whether it would be the first time.
enum Mark : ubyte { none, again, first }

/// The rows of all talks together, and what they mean for one player. The server asks it for the page and once more for the answer.
struct TalkRows
{
    const(ConditionDef)[] conditions;
    const(TalkDef)[] talks;
    const(TalkOptionDef)[] options;
    const(MissionDef)[] missions;

@safe:

    /// An empty one if this person has nothing to say.
    const(TalkDef) greeting(PersonId person, const TalkFacts facts) const pure nothrow @nogc
    {
        return first(person, ObjectId.init, facts);
    }

    /// What is written on this.
    const(TalkDef) greeting(ObjectId object, const TalkFacts facts) const pure nothrow @nogc
    {
        return first(PersonId.init, object, facts);
    }

    private const(TalkDef) first(PersonId person, ObjectId object, const TalkFacts facts) const pure nothrow @nogc
    {
        const(TalkDef)* best;
        foreach (i, ref talk; talks)
            if (talk.order && talk.person == person && talk.object == object && hold(talk.conditions, facts) && (!best || talk.order < best.order))
                best = &talks[i];
        return best ? *best : TalkDef.init;
    }

    const(TalkDef) talk(TalkId id) const pure nothrow @nogc
    {
        foreach (ref row; talks)
            if (row.id == id)
                return row;
        return TalkDef.init;
    }

    /// What they can answer to it now, the first one first.
    const(TalkOptionDef)*[] answers(TalkId talk, const TalkFacts facts) const pure nothrow
    {
        const(TalkOptionDef)*[] those;
        foreach (i, ref row; options)
            if (row.talks.canFind(talk) && hold(row.conditions, facts) && (row.does != OptionDoes.take || mayTake(row.mission, facts)))
                those ~= &options[i];
        those.sort!((a, b) => a.order < b.order);
        return those;
    }

    /// What is said after this answer to that talk, or none.
    const(TalkDef) onwards(const TalkOptionDef answer, TalkId from, const TalkFacts facts) const pure nothrow @nogc
    {
        const before = talk(from);
        return answer.does == OptionDoes.greet ? first(before.person, before.object, facts) : talk(answer.next);
    }

    /// Whether it is open to them, and they have not taken it already.
    bool mayTake(MissionId mission, const TalkFacts facts) const pure nothrow @nogc
    {
        if (facts.taken.canFind(mission))
            return false;
        foreach (ref row; missions)
            if (row.id == mission)
                return row.after.all!(before => facts.timesDone(before) > 0);
        return false;
    }

    /// Whether the way through the answers of what this person would say leads to a mission.
    Mark markOf(PersonId person, const TalkFacts facts) const pure nothrow
    {
        return markOf(greeting(person, facts).id, facts);
    }

    Mark markOf(TalkId begins, const TalkFacts facts) const pure nothrow
    {
        TalkId[] ways = [begins];
        auto best = Mark.none;
        for (size_t i; i < ways.length; i++)
            foreach (answer; answers(ways[i], facts))
                if (answer.does == OptionDoes.take)
                {
                    const mark = facts.timesDone(answer.mission) ? Mark.again : Mark.first;
                    best = mark > best ? mark : best;
                }
                else if (answer.does == OptionDoes.say && !ways.canFind(answer.next))
                    ways ~= answer.next;
        return best;
    }

    bool hold(const ConditionId[] ids, const TalkFacts facts) const pure nothrow @nogc
    {
        foreach (id; ids)
            foreach (ref row; conditions)
                if (row.id == id && (valueOf(row, facts) >= row.least) == row.not)
                    return false;
        return true;
    }

    private static uint valueOf(const ref ConditionDef row, const TalkFacts facts) pure nothrow @nogc
    {
        final switch (row.test)
        {
        case ConditionTest.missionDone: return facts.timesDone(row.mission);
        case ConditionTest.missionTaken: return facts.taken.canFind(row.mission);
        case ConditionTest.played: return facts.played;
        case ConditionTest.partySize: return facts.partySize;
        case ConditionTest.titleWorn: return facts.title;
        case ConditionTest.heard: return facts.heard.canFind(row.talk);
        case ConditionTest.chosen: return facts.chosen.canFind(row.talent);
        }
    }

    /// Null, or what is wrong with the rows.
    string problem() const
    {
        foreach (ref row; conditions)
            if ((row.test == ConditionTest.missionDone || row.test == ConditionTest.missionTaken) != cast(bool) row.mission)
                return text("condition ", row.id.value, " names a mission exactly when it asks about one");
            else if ((row.test == ConditionTest.heard) != cast(bool) row.talk || (row.test == ConditionTest.chosen) != cast(bool) row.talent)
                return text("condition ", row.id.value, " names a talk or a talent exactly when it asks about one");
            else if (row.talk && !talk(row.talk).kept)
                return text("condition ", row.id.value, " asks about a talk of which nobody keeps that it was heard");
        foreach (ref row; options)
        {
            if (!row.talks.length)
                return text("the answer ", row.id.value, " stands nowhere");
            if ((row.does == OptionDoes.take) != cast(bool) row.mission || (row.does == OptionDoes.say || row.does == OptionDoes.take) != cast(bool) row.next)
                return text("the answer ", row.id.value, " needs a mission exactly to take one, and a next talk exactly to say or take");
            foreach (id; row.talks)
                if (row.next && (talk(row.next).person != talk(id).person || talk(row.next).object != talk(id).object))
                    return text("the answer ", row.id.value, " goes on with somebody else");
        }
        foreach (ref row; talks)
            if (cast(bool) row.person == cast(bool) row.object)
                return text("talk ", row.id.value, " belongs to a person or to a thing");
            else if (row.kept && row.order)
                return text("talk ", row.id.value, " greets, and then nobody keeps that it was heard");
        foreach (ref row; talks)
            if (options.count!((ref const one) => one.talks.canFind(row.id)) > TalkOptionDef.most)
                return text("talk ", row.id.value, " has more answers than a page has room for");
        foreach (ref row; missions)
            if (comesAfter(row.id, row.id))
                return text("mission ", row.id.value, " comes after itself");
        return null;
    }

    private bool comesAfter(MissionId late, MissionId early, size_t deep = 0) const
    {
        foreach (ref row; missions)
            if (row.id == late && deep <= missions.length)
                return row.after.any!(one => one == early || comesAfter(one, early, deep + 1));
        return false;
    }
}

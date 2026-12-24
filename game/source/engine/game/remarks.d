/// What people say unasked to whoever comes by. The words are talks like all others, without an order.
module engine.game.remarks;

import engine.core.table : Key, MaxLength, Numbered, Optional, Ref, Table;
import engine.game.people : PersonDef, PersonId;
import engine.game.talks : ConditionDef, ConditionId, TalkDef, TalkFacts, TalkId, TalkRows;
import std.conv : text;

/// Near: somebody comes within so many yards of the person, who can see them.
enum RemarkWhen : ubyte { near }

@Table("remarks") struct RemarkDef
{
    @Key @Numbered uint id;
    @Ref!PersonDef PersonId person;
    RemarkWhen when;
    float within = 0;                       /// yards
    @Ref!TalkDef TalkId talk;
    @Optional @Ref!ConditionDef @MaxLength(4) ConditionId[] conditions;
    bool stops;                             /// whoever says it stands and turns to them, as if spoken to
}

/// What one player has heard. Nobody is talked at all the time.
struct Heard
{
    enum double quiet = 20, again = 300;    /// seconds, ours: between any two remarks, and before the same one comes again

    private double last = -double.infinity;
    private double[TalkId] each;

pure @safe:

    bool mayHear(TalkId talk, double now) const
    {
        return now - last >= quiet && now - each.get(talk, -double.infinity) >= again;
    }

    void hear(TalkId talk, double now)
    {
        last = each[talk] = now;
    }
}

/// Null, or what is wrong with this row among those talks.
string problemOf(const RemarkDef row, const TalkRows talks) @safe
{
    if (row.within <= 0)
        return text("the remark ", row.id, " needs a distance");
    if (talks.talk(row.talk).person != row.person || talks.talk(row.talk).order)
        return text("the remark ", row.id, " needs words of that person which have no order");
    return null;
}

@safe pure unittest // the second waits 20 s after the first, and the first comes again 5 minutes after itself
{
    Heard heard;
    assert(heard.mayHear(TalkId(1), 0));
    heard.hear(TalkId(1), 10);
    assert(!heard.mayHear(TalkId(2), 29.9) && heard.mayHear(TalkId(2), 30) && !heard.mayHear(TalkId(1), 309) && heard.mayHear(TalkId(1), 310));
}

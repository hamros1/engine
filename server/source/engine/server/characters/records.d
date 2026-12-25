/// What is kept of players, and how it is asked for. Nothing here waits, and no answer comes in the step of its question.
module engine.server.characters.records;

import engine.game.defs : ClassId, TalentId;
import engine.game.spirits : Worn;
import engine.game.talks : MissionDone, MissionId, TalkId;
import engine.game.world : Verdict;
import engine.protocol.social : SocialResult, Wish;
import engine.server.arearows : AreaEntry;
public import engine.server.characters.deeds;
public import engine.server.characters.rating : Rating, RatingRulesDef, RatingTables, Strength;
public import engine.server.characters.goods;
public import engine.server.characters.levels;
import engine.server.characters.relations : Known;
public import engine.server.characters.worlds : Blueprint, GuestAccount, NamedAccount, WorldAnswer, WorldAsk, WorldState;
import engine.server.characters.worlds : lossOfWorld;

struct Character
{
    string name;
    ClassId class_;
    ubyte level;                    /// not kept: everybody has the highest
    ulong number;                   /// 0 for a computer's, and where there is none
    uint played;                    /// matches, to their end
    const(TalentId)[] kept;         /// the vow, a technique for each spec, and one talent for each row of a match and spec. By number
    const(Worn)[] worn;             /// whole choices in calm, for each spec and ground
    const(MissionDone)[] done;      /// missions, in the order in which they were done first
    Goods goods;                    /// what is theirs
    DeedBook deeds;
    const(TalkId)[] heard;          /// what somebody has said to them once and for ever
    const(ClassLevel)[] levels;     /// how well they know each class. Not the level above, and nothing in a fight asks for it
}

/// The same missions, with so many wins of this one.
package const(MissionDone)[] counted(const(MissionDone)[] done, MissionId mission, uint times) @safe
{
    auto all = done.dup;
    foreach (ref one; all)
        if (one.mission == mission)
        {
            one.times = times;
            return all;
        }
    return all ~ MissionDone(mission, times);
}

/// Names one area for ever: areas are counted from 1 again at each start of the server, runs are not.
struct RunArea
{
    uint run, area;
}

/// How an area ended, told once. Not what anybody gets for it.
struct AreaEnd
{
    /// Somebody with an account who took part, also if their connection was lost at the end.
    struct Part
    {
        ulong account;
        ubyte side;
        ClassId class_;
    }

    RunArea area;
    AreaEntry entry;                /// how one came in
    ubyte size;                     /// people on a side, where sides are matched
    bool rated;                     /// everybody's rating follows from it
    ubyte winner;                   /// a side, or 255 for none or several
    const(Verdict)[] verdicts;      /// by side, where goals decide
    const(Part)[] parts;            /// in the order of their units
}

/// A question, or a change and a question in one. The same one may be asked again when nobody knows whether its answer got lost. A change
/// leaves a receipt in the same moment, so that the second time nothing changes.
struct Request
{
    enum Kind
    {
        run,                        /// the server starts: a number that no other start has
        look,                       /// somebody comes: which character this account has, if any
        create,                     /// one with this name and class. Large and small letters are the same name
        play,                       /// into the world, as this class from now on
        keep,                       /// these talents and whole choices from now on, and no others
        matchEnded,                 /// one more match played for everybody who took part, and their ratings. The receipts are the area, and the area with the account
        missionWon,                 /// it is done once more for everybody who took part. The receipt is the row with the area
        items,                      /// what they own changes. The receipt is the number of this start and of the request, and of a gift its cause
        deal,                       /// likewise for several people, in this order: all of it or nothing
        set,                        /// an equipment set from now on, whole
        relate,                     /// a wish about whoever has this name. The second time it says that it is so already
        deeds,                      /// what they have won in the forms of missions. Its own kinds stand in DeedRequest
        earned,                     /// what gave experience, and nothing else that is kept: a duel for a flag, a mission that was lost
        levels,                     /// how well this account knows each class, and how long each has rested
        report,                     /// lines of another account. The receipt is the number of this start and of the request
        heard,                      /// somebody has said this to them. The second time nothing changes
        world,                      /// about a world that somebody builds, or their blueprints
    }

    Kind kind;
    ulong number;                   /// the answer has the same
    ulong account;                  /// its number at auth
    string name;
    ClassId class_;
    const(TalentId)[] kept;
    const(Worn)[] worn;
    AreaEnd end;
    RatingRulesDef rules;           /// for the end of a match
    MissionId mission;
    TalkId talk;
    Wish wish;
    ulong other;                    /// whom a report is about
    string lines;
    WorldAsk world;
    ItemChange change;
    const(ItemDeal)[] deals;
    EquipmentSet set;
    DeedRequest deed;
    Happened earned;                /// with any request about something that is over: the experience for it, in the same moment
}

/// For the log, when it was never answered. Empty when nobody loses anything by it.
string lossOf(const Request request) @safe
{
    import std.algorithm : map;
    import std.array : join;
    import std.conv : text;

    const what = changeOf(request);
    const earned = &request.earned;
    if (!earned.takers.length)
        return what;
    return text(what, what.length ? ", and " : "", "experience from source ", earned.source.id.value, " in area ", earned.area.area, " of run ", earned.area.run, " for the accounts ",
        earned.takers.map!(one => one.account));
}

private string changeOf(const Request request) @safe
{
    import std.algorithm : map;
    import std.array : join;
    import std.conv : text;

    final switch (request.kind)
    {
    case Request.Kind.run:
    case Request.Kind.look:
    case Request.Kind.earned:
    case Request.Kind.levels:
        return null;
    case Request.Kind.create:
        return text("the character ", request.name, " of account ", request.account);
    case Request.Kind.play:
        return text("account ", request.account, " now plays class ", request.class_.value);
    case Request.Kind.keep:
        return text("account ", request.account, " keeps the talents ", request.kept.map!(id => id.value), " and the choices ", request.worn);
    case Request.Kind.heard:
        return text("account ", request.account, " has heard the talk ", request.talk.value);
    case Request.Kind.missionWon:
        return text("mission ", request.mission.value, " done in area ", request.end.area.area, " of run ", request.end.area.run, " by accounts ", request.end.parts.map!(part => part.account));
    case Request.Kind.items:
        return text("account ", request.account, ": ", request.change.reason, " ", request.change.cause, ", items ", request.change.lines.map!(line => text(line.before.id, " of ", line.before.count ? line.before.type.value : line.after.type.value,
            ", ", line.before.count, " to ", line.after.count)));
    case Request.Kind.deal:
        return text("items: ", request.deals.map!(deal => text("account ", deal.account, deal.takes.type ? text(" loses ", deal.takes.type.value) : text(" ", deal.change.reason, " ", deal.change.cause))));
    case Request.Kind.set:
        return text("equipment set ", request.set.number, " of account ", request.account);
    case Request.Kind.relate:
        return text("account ", request.account, " wishes to ", request.wish, " ", request.name);
    case Request.Kind.deeds:
        final switch (request.deed.kind)
        {
        case DeedRequest.Kind.census:
        case DeedRequest.Kind.owed:             // it is asked again when they come the next time
            return null;
        case DeedRequest.Kind.wear:
            return text("account ", request.account, " shows ", request.deed.worn);
        case DeedRequest.Kind.buy:
            return text("account ", request.account, " buys the ware ", request.deed.ware.id);
        case DeedRequest.Kind.fight:
            const fight = &request.deed.fight;
            return text("run ", fight.area.run, ", area ", fight.area.area, ": ", fight.how.isWon ? "won" : "lost", " form ", fight.how.key.form, " of mission ", fight.how.key.mission.value, " in ", fight.how.tookMs,
                " ms, ", fight.how.players, " went there: ",
                fight.parts.map!(part => text("account ", part.account, ", ", part.phases, " phases, ", part.vows.length ? text("vows ", part.vows.map!(vow => text(vow)).join(" ")) : "no vow")).join("; "));
        }
    case Request.Kind.report:
        return text("a report by account ", request.account, " about account ", request.other);
    case Request.Kind.world:
        return lossOfWorld(request.world);
    case Request.Kind.matchEnded:
        return text("run ", request.end.area.run, ", area ", request.end.area.area, ": a match played by the accounts ", request.end.parts.map!(part => part.account));
    }
}

/// Of a new character. Made also when it was there already, just so: then it is the second time.
enum Made { done, nameTaken, hasOne }

struct Answer
{
    Request request;
    uint run;
    Character character;            /// for look, create, items and set. Without a number: this account has none
    Made made;
    Result result;
    const(Known)[] known;           /// for look: everybody whom they know. For relate: that one, as it is now, or nobody
    SocialResult social;            /// for relate
    const(uint)[] played;           /// what each of those who took part has now, in their order
    const(Rating)[] ratings;        /// for look: every size that they have one for. For a rated match that somebody won: what each of them has now, in their order
    const(bool)[] isNew;            /// for missionWon, likewise: whether it was their first time
    const(uint)[] times;            /// and how often they have won it now
    WorldAnswer world;
    DeedAnswer deed;                /// for deeds
    LevelAnswer earned;             /// of any request that gave experience
    const(GoodsOf)[] goods;         /// of any request: what these people own now, since it did something with it
    string fault;                   /// not empty: it was refused for this reason, nothing was written, and it is a fault of ours
}

/// Answers come in the order of the requests. After one has come it can come again, at any time. Whoever asks takes them once in every step, until there are none left. What was asked
/// after that began is answered the next time at the earliest, also from memory, or somebody would come to rely on an answer at once.
interface Records
{
    void ask(const Request request);
    bool next(out Answer answer);
}

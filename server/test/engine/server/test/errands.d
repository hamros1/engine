/// Missions from the offer to the prize, with guests who speak to a whole server. The keeper of the village offers one, and a gate is where everybody comes in.
/// The mission is to speak to a carrier and to say whether one goes on: nobody has to fight. The times are those of the rows: 20 s to say whether one comes
/// along, 6 s until the way back.
module engine.server.test.errands;

import engine.core.math : Vec3;
import engine.game.defs : MapId, ModeId;
import engine.game.looks : LookId;
import engine.game.mission;
import engine.game.people : PersonDef, PersonId;
import engine.game.talks;
import engine.game.unit : Body;
import engine.protocol;
import engine.server.arearows;
import engine.server.characters : Request;
import engine.server.gate : GateRules;
import engine.server.people : PersonPlan;
import engine.server.test.house;
import engine.server.test.support;
import std.algorithm : any, count, map;
import std.array : array;
import std.conv : text;
import std.math : abs;
import std.range : iota;

private enum mission = MissionId(1), lantern = LookId(9), keeper = PersonId(1), carrier = PersonId(2), hunter = PersonId(3);
private enum Says : uint { offer = 1, taken, hello, again, onwards }
private enum Answers : uint { ask = 1, askAgain, yes, no, hunt }

/// The keeper greets, and has the mission behind an answer. The hunter asks at once.
private TalkRows talkRows() @safe
{
    const hunt = MissionId(2);
    TalkRows all;
    all.conditions = [ConditionDef(ConditionId(1), ConditionTest.missionDone, mission, 1, true), ConditionDef(ConditionId(2), ConditionTest.missionDone, mission),
        ConditionDef(ConditionId(3), ConditionTest.missionTaken, mission), ConditionDef(ConditionId(4), ConditionTest.missionTaken, hunt)];
    all.talks = [TalkDef(TalkId(Says.offer), keeper), TalkDef(TalkId(Says.taken), keeper, 1, [ConditionId(3)]), TalkDef(TalkId(Says.hello), keeper, 2),
        TalkDef(TalkId(Says.again), keeper), TalkDef(TalkId(Says.onwards), carrier), TalkDef(TalkId(6), hunter, 2), TalkDef(TalkId(7), hunter, 1, [ConditionId(4)])];
    all.options = [TalkOptionDef(TalkOptionId(Answers.ask), [TalkId(Says.hello)], 1, [ConditionId(1)], OptionDoes.say, TalkId(Says.offer)),
        TalkOptionDef(TalkOptionId(Answers.askAgain), [TalkId(Says.hello)], 1, [ConditionId(2)], OptionDoes.say, TalkId(Says.again)),
        TalkOptionDef(TalkOptionId(Answers.yes), [TalkId(Says.offer), TalkId(Says.again)], 1, null, OptionDoes.take, TalkId(Says.taken), mission),
        TalkOptionDef(TalkOptionId(Answers.no), [TalkId(Says.offer), TalkId(Says.again)], 2, null, OptionDoes.close),
        TalkOptionDef(TalkOptionId(Answers.hunt), [TalkId(6)], 1, null, OptionDoes.take, TalkId(7), hunt)];
    all.missions = [MissionDef(mission, 3, lantern), MissionDef(hunt, 3)];
    return all;
}

private struct Village
{
    House house;
    Guest[] guests;

    this(size_t count, float within = 4, float back = 5.5, bool two = false)
    {
        PersonDef keeps = {id: keeper, map: MapId(3), name: "Keeper", class_: mage, level: 80, listenMs: 2000};
        PersonDef pulls = {id: carrier, name: "Carrier", class_: mage, level: 80};
        const talks = talkRows;
        auto plan = new MissionPlan;
        plan.def = MissionDef(mission, 3, lantern);
        plan.stages = [MissionStageDef(StageId(1), mission, 1), MissionStageDef(StageId(2), mission, 2, Rank.C, TalkId(Says.onwards), 30_000)];
        plan.goals = [MissionGoalDef(GoalId(1), mission, StageId(1), GoalKind.talkTo, carrier), MissionGoalDef(GoalId(2), mission, StageId.init, GoalKind.protect, carrier)];
        plan.units = [MissionUnitDef(1, mission, StageId(1), carrier, 0, "cart", Task.escort)];
        plan.people = [pulls];
        plan.talks = talks.talks;
        plan.places = ["cart": Body(Vec3(2, 0, 0), 0)];
        auto rows = areaRows;
        AreaKindDef kind = rows.kinds[0];
        kind.id = AreaKindId(3);
        kind.entry = AreaEntry.gate;
        kind.oneSide = true;
        kind.startMs = kind.aloneMs = 0;
        kind.waitMs = 60_000;
        kind.restMs = 6000;
        AreaDef road = {id: AreaId(6), kind: kind.id, map: MapId(4), mode: ModeId(2), perSide: 3, gate: GateId(1), mission: mission};
        const AreaPlan beyond = {area: road, kind: kind, map: flatGround, starts: [Body()], mission: plan};
        assert(!beyond.problem, beyond.problem);
        // a second one, from somebody else
        PersonDef asks = {id: hunter, map: MapId(3), name: "Hunter", class_: mage, level: 80, listenMs: 2000};
        auto page = new MissionPlan;
        *page = *plan;
        page.def = MissionDef(MissionId(2), 3);
        page.stages = [MissionStageDef(StageId(3), MissionId(2), 1)];
        page.goals = [MissionGoalDef(GoalId(3), MissionId(2), StageId(3), GoalKind.talkTo, carrier)];
        page.units = [MissionUnitDef(2, MissionId(2), StageId(3), carrier, 0, "cart", Task.escort)];
        AreaDef shrine = road;
        shrine.id = AreaId(7);
        shrine.mission = MissionId(2);
        const AreaPlan other = {area: shrine, kind: kind, map: flatGround, starts: [Body()], mission: page};
        assert(!other.problem, other.problem);
        GateDef gate = {id: GateId(1), map: rows.areas[1].map, within: within};
        house = House.open(GateRules.init, true, [PersonPlan(keeps, [Body(Vec3(2.5, 2, 0), 0)], talks)] ~ (two ? [PersonPlan(asks, [Body(Vec3(2.5, -2, 0), 0)], talks)] : null), false, null, ["Anna", "Bodil", "Carl", "Doris"],
            two ? [beyond, other] : [beyond], [GatePlan(gate, Body(), Body(Vec3(back, 0, 0), 0))]);
        foreach (i; 0 .. count)
            guests ~= house.login(cast(ubyte)(i + 1));
        run(0.5);
    }

    /// Everybody says that they are still there.
    void run(double seconds)
    {
        for (; seconds > 0; seconds -= 1)
        {
            if (seconds >= 1)
                foreach (ref guest; guests)
                    guest.send(Ping(1, 1));
            house.run(seconds < 1 ? seconds : 1, guests.length.iota.map!(i => &guests[i]).array);
        }
    }

    void tell(T)(size_t who, const T message)
    {
        guests[who].send(message);
        run(0.5);
    }

    ushort find(size_t who, string name)
    {
        foreach (id, ref unit; guests[who].units)
            if (unit.name == name)
                return id;
        assert(0, name);
    }

    /// What they said to that. After a greeting whoever listens asks for work.
    uint says(size_t who, string name)
    {
        guests[who].pages = null;
        tell(who, Talk(find(who, name)));
        assert(guests[who].pages.length == 1);
        if (guests[who].pages[0].talk != Says.hello)
            return guests[who].pages[0].talk;
        assert(guests[who].pages[0].options.length == 1, text(guests[who].pages));
        choose(who, name, Says.hello, cast(Answers) guests[who].pages[0].options[0]);
        assert(guests[who].pages.length == 2 && guests[who].pages[1].options == [uint(Answers.yes), Answers.no], text(guests[who].pages));
        return guests[who].pages[1].talk;
    }

    void choose(size_t who, string name, uint talk, Answers answer)
    {
        tell(who, ChooseOption(find(who, name), talk, answer));
    }

    void take(size_t who)
    {
        const talk = says(who, "Keeper");
        guests[who].pages = null;
        choose(who, "Keeper", talk, Answers.yes);
        assert(guests[who].pages.length == 1 && guests[who].pages[0].talk == Says.taken);
    }

    void answer(size_t who, QuestionKind kind, bool yes)
    {
        assert(guests[who].questions.length == 1 && guests[who].questions[0].kind == kind, text(guests[who].questions));
        tell(who, AnswerQuestion(guests[who].questions[0].number, yes));
        assert(!guests[who].questions.length);
    }

    void join(size_t who, size_t leader)
    {
        tell(leader, PartyWish(PartyAct.invite, ["Anna", "Bodil", "Carl", "Doris"][who]));
        answer(who, QuestionKind.party, true);
    }

    bool isOut(size_t who) const
    {
        return guests[who].area.map == 4;
    }
}

unittest // Alone: a no, a yes, through the gate, the carrier, the question, and home with a lantern. The second time there is none
{
    auto t = Village(1, 6, -12);                                            // both starts are at the gate
    assert(t.guests[0].gate == [PlaceRow(1, PlaceState.notTaken)] && t.says(0, "Keeper") == Says.offer);
    assert(!t.guests[0].book.length && t.guests[0].marks == [MarkRow(t.find(0, "Keeper"), 0, MarkKind.first)]);
    const pages = t.guests[0].pages.length;
    t.choose(0, "Keeper", Says.offer, Answers.no);
    t.choose(0, "Keeper", Says.offer, Answers.yes);                         // that page is not open any more
    assert(t.guests[0].pages.length == pages);
    foreach (forged; [Answers.yes, Answers.askAgain, Answers.hunt])         // none of them stands under it for them
    {
        t.tell(0, Talk(t.find(0, "Keeper")));
        t.choose(0, "Keeper", Says.hello, forged);
        t.tell(0, Talk(t.find(0, "Keeper")));
        t.choose(0, "Keeper", Says.offer, forged);                          // another page than the one that was said
    }
    assert(!t.guests[0].book.length && t.guests[0].pages.length == pages + 6);
    t.tell(0, ChoosePlace(1));
    assert(t.guests[0].gate == [PlaceRow(1, PlaceState.notTaken)] && !t.isOut(0));
    foreach (time; 0 .. 2)
    {
        t.take(0);
        assert(t.guests[0].gate == [PlaceRow(1, PlaceState.open)]);
        assert(t.guests[0].book == [BookRow(1, true, time)] && !t.guests[0].marks.length);
        t.tell(0, ChoosePlace(1));
        assert(t.isOut(0) && t.guests[0].area.mode == 2);
        assert(t.guests[0].mission == MissionState(t.guests[0].mission.tick, 1, 1, MissionOutcome.open, MissionLoss.none, 0, [GoalNews(1, 0, 1), GoalNews(2, 0, 1)]));
        assert(!t.guests[0].questions.length && t.guests[0].looks.length == time);
        t.tell(0, Talk(t.find(0, "Carrier")));
        t.run(0.5);
        assert(t.guests[0].mission.stage == 2 && t.guests[0].questions.length == 1);
        const question = t.guests[0].questions[0];
        assert(question.from == "Carrier" && question.mission == 1 && question.seconds.among30);
        t.guests[0].rewards = null;
        t.answer(0, QuestionKind.onwards, true);
        assert(t.guests[0].mission.outcome == MissionOutcome.won && t.guests[0].rewards == [Rewarded(1, time ? 0 : 9)] && t.guests[0].book == [BookRow(1, false, time + 1)]);
        assert(t.isOut(0) && t.guests[0].looks[t.guests[0].area.you] == [9]);
        t.guests[0].gate = null;
        t.run(6.5);
        assert(!t.isOut(0) && t.guests[0].looks[t.guests[0].area.you] == [9] && !t.guests[0].gate.length);      // they stand 12 yards from the gate
        t.guests[0].send(Goodbye(GoodbyeReason.leaving));
        t.guests = null;
        t.run(61);                                                  // their place in the village is gone, and they are at a start when they come again
        t.guests = [t.house.login(1)];
        t.run(0.5);
        assert(t.guests[0].book == [BookRow(1, false, time + 1)] && t.guests[0].marks == [MarkRow(t.find(0, "Keeper"), 0, MarkKind.again)]);
        const says = t.says(0, "Keeper");
        assert(says == Says.again && t.guests[0].gate == [PlaceRow(1, PlaceState.notTaken)], text(says, t.guests[0].gate));
    }
    assert(t.house.records.asked.count!(one => one.kind == Request.Kind.missionWon) == 2);
}

private bool among30(ubyte seconds)
{
    return seconds == 29 || seconds == 30;
}

unittest // A no on the way is home without a prize, and so is no answer in 30 s. The mission is still theirs
{
    foreach (waits; [false, true])
    {
        auto t = Village(1);
        t.take(0);
        t.tell(0, ChoosePlace(1));
        t.tell(0, Talk(t.find(0, "Carrier")));
        t.run(0.5);
        if (waits)
            t.run(29);
        else
            t.answer(0, QuestionKind.onwards, false);
        t.run(0.5);
        assert(t.guests[0].mission.outcome == MissionOutcome.home && !t.guests[0].questions.length);
        t.run(7);
        assert(!t.isOut(0) && !t.guests[0].rewards.length && !t.house.records.asked.any!(one => one.kind == Request.Kind.missionWon));
        assert(t.says(0, "Keeper") == Says.taken);
    }
}

unittest // The leader chooses. One comes, one says no, and whoever did not take it gets the same prize. One no on the way ends it for both
{
    auto t = Village(3);
    t.join(1, 0);
    t.join(2, 0);
    t.take(1);
    assert(t.guests[0].gate == [PlaceRow(1, PlaceState.open)] && !t.guests[1].gate.length);        // one of them has it, and Bodil stands 5 yards off
    t.tell(0, ChoosePlace(1));
    assert(t.guests[0].notices[$ - 1] == SocialNotice(SocialResult.askedParty) && !t.isOut(0));
    assert(t.guests[1].questions[0] == Question(t.guests[1].questions[0].number, QuestionKind.journey, "Anna", 20, 1));
    t.answer(2, QuestionKind.journey, false);
    assert(t.guests[0].notices[$ - 1] == SocialNotice(SocialResult.declined, "Carl") && !t.isOut(0));
    t.answer(1, QuestionKind.journey, true);
    assert(t.isOut(0) && t.isOut(1) && !t.isOut(2) && t.guests[0].area.matchId == t.guests[1].area.matchId);
    t.tell(1, Talk(t.find(1, "Carrier")));
    t.run(0.5);
    assert(t.guests[1].questions.length == 1);
    // The line of one of them breaks. They are asked again when they are back
    t.guests[1].send(Goodbye(GoodbyeReason.leaving));
    t.run(1);
    t.guests[1] = t.house.login(2);
    t.run(0.5);
    assert(t.isOut(1) && t.guests[1].mission.stage == 2);
    assert(t.guests[1].acts.length == 1 && t.guests[1].acts[0].talk == Says.onwards && !t.guests[1].pages.length, text(t.guests[1].acts));     // and hear again what was said
    t.answer(0, QuestionKind.onwards, true);
    assert(t.guests[0].mission.outcome == MissionOutcome.open);
    t.answer(1, QuestionKind.onwards, true);
    foreach (i; 0 .. 2)
        assert(t.guests[i].rewards == [Rewarded(1, 9)] && t.guests[i].mission.outcome == MissionOutcome.won);
    assert(!t.guests[2].rewards.length);
    t.run(7);
    assert(!t.isOut(0) && !t.isOut(1) && t.guests[2].looks.length == 2 && t.says(1, "Keeper") == Says.again);
    // both are back at the gate, and not in one spot: one at 5.5 and one 1.5 yards to the right of the way they look, or the other way round
    const one = t.guests[0].self, other = t.guests[1].self;
    assert(abs(one[0] - 5.5f) < 0.01f && abs(other[0] - 5.5f) < 0.01f && abs(one[1] + other[1] + 1.5f) < 0.01f && abs(abs(one[1] - other[1]) - 1.5f) < 0.01f, text(one, other));
}

unittest // Nobody answers: after 20 s the leader goes alone. Four are too many, and only the leader can choose
{
    auto t = Village(4);
    t.take(0);
    t.join(1, 0);
    t.tell(0, ChoosePlace(1));
    t.run(18);
    assert(!t.isOut(0) && t.guests[1].questions.length == 1);
    t.run(3);
    assert(t.isOut(0) && !t.isOut(1) && !t.guests[1].questions.length);
    t.tell(0, LeaveArea(t.guests[0].area.matchId + 1));
    assert(t.isOut(0));
    t.tell(0, LeaveArea(t.guests[0].area.matchId));
    assert(!t.isOut(0) && !t.guests[0].rewards.length);
    t.tell(0, LeaveArea(t.guests[0].area.matchId));                 // the village is not left like that
    assert(!t.isOut(0) && t.guests[0].units.length);

    t = Village(4);
    t.take(0);
    t.join(1, 0);
    t.join(2, 0);
    t.join(3, 0);
    assert(t.guests[0].gate == [PlaceRow(1, PlaceState.tooMany)]);
    t.tell(3, PartyWish(PartyAct.leave));
    assert(t.guests[0].gate == [PlaceRow(1, PlaceState.open)]);
    t.tell(0, PartyWish(PartyAct.lead, "Bodil"));
    assert(t.guests[0].gate == [PlaceRow(1, PlaceState.notLeader)]);
    t.tell(0, ChoosePlace(1));
    assert(!t.isOut(0) && !t.guests[1].questions.length);
}

unittest // It is won with the last yes, and over one step later. Whoever goes home in between has won it too, and so has whoever stays
{
    auto t = Village(2);
    t.take(0);
    t.join(1, 0);
    t.tell(0, ChoosePlace(1));
    t.answer(1, QuestionKind.journey, true);
    t.tell(1, Talk(t.find(1, "Carrier")));
    t.run(0.5);
    t.answer(0, QuestionKind.onwards, true);
    t.guests[1].send(AnswerQuestion(t.guests[1].questions[0].number, true));
    t.run(1 / 60.0);
    assert(!t.house.matches.stateOf(t.house.matches.people[2].session).ended);
    t.guests[1].send(LeaveArea(t.guests[1].area.matchId));
    t.run(0.5);
    assert(!t.isOut(1) && t.isOut(0));
    foreach (i; 0 .. 2)
        assert(t.guests[i].rewards == [Rewarded(1, 9)], text(i));
}

unittest // Whoever goes home leaves the others to it. One who leaves while a journey is asked about ends the asking
{
    auto t = Village(2);
    t.take(0);
    t.join(1, 0);
    t.tell(0, ChoosePlace(1));
    t.answer(1, QuestionKind.journey, true);
    t.tell(0, LeaveArea(t.guests[0].area.matchId));
    assert(!t.isOut(0) && t.isOut(1));
    t.tell(1, Talk(t.find(1, "Carrier")));
    t.run(0.5);
    t.answer(1, QuestionKind.onwards, true);
    assert(t.guests[1].rewards == [Rewarded(1, 9)] && !t.guests[0].rewards.length);

    // Bodil has said yes and is thrown out before Carl answers, and Doris leaves with the question open. Neither is taken along
    t = Village(4);
    t.take(0);
    foreach (i; 1 .. 3)
        t.join(i, 0);
    t.tell(0, ChoosePlace(1));
    t.answer(1, QuestionKind.journey, true);
    t.tell(0, PartyWish(PartyAct.remove, "Bodil"));
    assert(!t.isOut(0) && t.guests[2].questions.length == 1);
    t.answer(2, QuestionKind.journey, true);
    assert(t.isOut(0) && !t.isOut(1) && t.isOut(2));

    t = Village(3);
    t.take(0);
    foreach (i; 1 .. 3)
        t.join(i, 0);
    t.tell(0, ChoosePlace(1));
    t.tell(1, PartyWish(PartyAct.leave));
    assert(!t.guests[1].questions.length && !t.isOut(0));
    t.answer(2, QuestionKind.journey, true);
    assert(t.isOut(0) && !t.isOut(1) && t.isOut(2));

    // The lead goes to somebody else meanwhile: nobody goes, and they are told so
    t = Village(2);
    t.take(0);
    t.join(1, 0);
    t.tell(0, ChoosePlace(1));
    t.tell(0, PartyWish(PartyAct.lead, "Bodil"));
    t.answer(1, QuestionKind.journey, true);
    foreach (ref guest; t.guests)
        assert(guest.area.map != 4 && guest.notices[$ - 1] == SocialNotice(SocialResult.journeyOff));

    t = Village(2);
    t.take(0);
    t.join(1, 0);
    t.tell(0, ChoosePlace(1));
    assert(t.guests[1].questions.length == 1);
    auto left = t.guests[0];
    left.send(Goodbye(GoodbyeReason.leaving));
    t.guests = t.guests[1 .. $];
    t.run(1);
    assert(!t.guests[0].questions.length && !t.isOut(0));
}

unittest // Two missions at once: the second yes leaves the first alone, and when one is done the other is still theirs
{
    auto t = Village(1, 6, -5, true);
    t.take(0);
    t.tell(0, Talk(t.find(0, "Hunter")));
    t.choose(0, "Hunter", 6, Answers.hunt);
    assert(t.guests[0].book == [BookRow(1, true, 0), BookRow(2, true, 0)]);
    assert(t.guests[0].gate == [PlaceRow(1, PlaceState.open), PlaceRow(2, PlaceState.open)], text(t.guests[0].gate));
    t.tell(0, ChoosePlace(2));
    assert(t.isOut(0));
    t.tell(0, Talk(t.find(0, "Carrier")));
    t.run(1);
    assert(t.guests[0].mission.outcome == MissionOutcome.won);
    t.run(6.5);
    assert(!t.isOut(0) && t.guests[0].gate == [PlaceRow(1, PlaceState.open), PlaceRow(2, PlaceState.notTaken)], text(t.guests[0].gate));
}

unittest // Whoever goes on a mission looks for no match any more, also when one waits for them. The other one looks on and is told so
{
    foreach (isAsked; [false, true])
    {
        auto t = Village(2);
        t.take(0);
        foreach (i; 0 .. isAsked ? 2 : 1)
        {
            t.guests[i].hesitates = true;
            t.tell(i, SeekMatch(true, 1, 1));
        }
        assert(t.guests[0].seeks.on && t.guests[0].questions.length == isAsked);
        t.tell(0, ChoosePlace(1));
        assert(t.isOut(0) && !t.isOut(1) && !t.guests[0].seeks.on && !t.guests[0].questions.length && !t.guests[1].questions.length);
        assert(t.guests[1].seeks.on == isAsked && t.guests[1].notices == (isAsked ? [SocialNotice(SocialResult.matchOff)] : null));
    }
}

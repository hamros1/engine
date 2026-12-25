/// The forms of a mission from the choice to the wall, with guests who speak to a whole server. The enemy never strikes and is wounded by hand, so every number can
/// be worked out: in the first form it has phases from 100 and 50% of its health, in the second one more from 20.
module engine.server.test.honours;

import engine.core.math : Vec3;
import engine.core.random : Random;
import engine.core.time : Tick, toMs;
import engine.game.deeds;
import engine.game.defs : MapId, ModeId, Stat, TalentId;
import engine.game.encounter : EncounterPhaseDef;
import engine.game.mind : Mind;
import engine.game.mission;
import engine.game.people : PersonDef, PersonId;
import engine.game.rules : Rules;
import engine.game.step : Command;
import engine.game.talks;
import engine.game.unit : Body, UnitId;
import engine.game.world : World;
import engine.protocol;
import engine.server.arearows;
import engine.server.characters : DeedRequest, Fight, FightPart, Request, RunArea, WornDeeds;
import engine.server.computers : Opponent;
import engine.server.gate : GateRules;
import engine.server.honourrows;
import engine.server.items.bags : ItemRules;
import engine.server.levelrows : LevelRows;
import engine.server.people : PersonPlan;
import engine.server.test.house;
import engine.server.test.late : Late;
import engine.server.test.support;
import std.algorithm : canFind, count, map;
import std.array : array;
import std.conv : text;
import std.range : iota;

private enum mission = MissionId(1), keeper = PersonId(1), foe = PersonId(2);
private enum vow = TalentId(13);

private final class Idle : Mind
{
    void check(const Rules) const {}
    void reset() {}
    uint reactMs() const => 0;
    Command[] think(const World, UnitId, UnitId, bool) { return null; }
}

private HonourRows honourRows()
{
    HonourRows rows;
    rows.rewards = [FormRewardDef(1, mission, 1, RewardWhen.won, Gives.title, 1), FormRewardDef(2, mission, 1, RewardWhen.won, Gives.shadow, 4),
        FormRewardDef(3, mission, 1, RewardWhen.vow, Gives.golden, 1), FormRewardDef(4, mission, 2, RewardWhen.won, Gives.sign, 2),
        FormRewardDef(5, mission, 2, RewardWhen.won, Gives.item, 8), FormRewardDef(6, mission, 1, RewardWhen.fastest, Gives.item, 5)];
    rows.wares = [MarkWareDef(1, keeper, mission, 1, 3, 13)];
    rows.goldenVows = [GoldenVowDef(1, vow)];
    EncounterPhaseDef whole = {id: 1, class_: rogue, fromPercent: 100}, half = {id: 2, class_: rogue, fromPercent: 50}, last = {id: 3, class_: rogue, fromPercent: 20, fromForm: 2};
    rows.phases = [last, whole, half];
    return rows;
}

package struct Shrine
{
    House house;
    Guest[] guests;

    static Shrine open(const LevelRows levels = LevelRows.init)
    {
        PersonDef keeps = {id: keeper, map: MapId(3), name: "Keeper", class_: mage, level: 80, listenMs: 2000}, fights = {id: foe, name: "Foe", class_: rogue, level: 80};
        TalkRows talks;
        talks.talks = [TalkDef(TalkId(1), keeper, 1), TalkDef(TalkId(2), keeper)];
        talks.options = [TalkOptionDef(TalkOptionId(1), [TalkId(1)], 1, null, OptionDoes.take, TalkId(2), mission)];
        talks.missions = [MissionDef(mission, 3)];
        auto plan = new MissionPlan;
        plan.def = MissionDef(mission, 3);
        plan.stages = [MissionStageDef(StageId(1), mission, 1)];
        plan.goals = [MissionGoalDef(GoalId(1), mission, StageId(1), GoalKind.defeat)];
        plan.units = [MissionUnitDef(1, mission, StageId(1), foe, 1, "middle", Task.fight)];
        plan.people = [fights];
        plan.places = ["middle": Body(Vec3(30, 0, 0), 0)];
        MissionFormDef first = {id: FormId(1), mission: mission, order: 1, name: "One"}, second = {id: FormId(2), mission: mission, order: 2, name: "Two", opens: FormId(1)};
        plan.forms = [first, second];
        auto rows = areaRows;
        AreaKindDef kind = rows.kinds[0];
        kind.id = AreaKindId(3);
        kind.entry = AreaEntry.gate;
        kind.oneSide = true;
        kind.startMs = kind.aloneMs = 0;
        kind.waitMs = 60_000;
        kind.restMs = 6000;
        AreaDef shrine = {id: AreaId(6), kind: kind.id, map: MapId(4), mode: ModeId(2), perSide: 3, gate: GateId(1), mission: mission};
        const AreaPlan beyond = {area: shrine, kind: kind, map: flatGround, starts: [Body()], mission: plan};
        assert(!beyond.problem, beyond.problem);
        GateDef gate = {id: GateId(1), map: rows.areas[1].map, within: 6};
        Shrine made;
        made.house = House.open(GateRules.init, true, [PersonPlan(keeps, [Body(Vec3(2.5, 2, 0), 0)], talks)], false, [Opponent(rogue, (Random) => new Idle, true)], ["Anna", "Bodil", "Carl"],
            [beyond], [GatePlan(gate, Body(), Body())], new const ItemRules(itemRows), honourRows, levels);
        return made;
    }

    void come(size_t who)
    {
        if (guests.length <= who)
            guests.length = who + 1;
        guests[who] = house.login(cast(ubyte)(who + 1));
        run(1);
    }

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

    void take(size_t who)
    {
        guests[who].pages = null;
        tell(who, Talk(find(who, "Keeper")));
        tell(who, ChooseOption(find(who, "Keeper"), guests[who].pages[0].talk, 1));
    }

    void go(size_t who, ubyte form)
    {
        take(who);
        tell(who, ChooseForm(mission.value, form));
    }

    bool isOut(size_t who) const
    {
        return guests[who].area.map == 4;
    }

    /// The enemy where they are has so much left, of a hundred. Nothing: it falls.
    void wound(size_t who, uint percent)
    {
        auto world = cast(World) house.matches.stateOf(cast(uint) sessionOf(who));
        foreach (ref unit; world.units)
            if (unit.side == 1)
            {
                unit.health = cast(int)(unit.stat(Stat.maxHealth) * percent / 100);
                unit.alive = percent > 0;
            }
        run(0.5);
    }

    /// All of this side fall before the next step.
    void fell(size_t who, ubyte side)
    {
        auto world = cast(World) house.matches.stateOf(cast(uint) sessionOf(who));
        foreach (ref unit; world.units)
            if (unit.side == side)
            {
                unit.health = 0;
                unit.alive = false;
            }
    }

    private ulong sessionOf(size_t who)
    {
        return house.matches.people[who + 1].session;
    }

    /// As they were told. Whoever has heard nothing knows by it that only the first is open.
    FormRow row(size_t who, ubyte form)
    {
        const all = guests[who].forms.all;
        return all.length ? all[form - 1] : FormRow(mission.value, form, form == 1);
    }
}

unittest // Alone in the first form, which opens the second. What one shows is seen by others, now and when they come, and nobody shows or buys what is not theirs
{
    auto t = Shrine.open;
    t.come(0);
    t.come(1);
    assert(!t.guests[0].got(Opcode.formsKnown) && !t.guests[1].got(Opcode.formsKnown));       // nothing is won, and so nothing is said
    assert(t.guests[0].wins.all == [FirstRow(1, 1), FirstRow(1, 2)] && t.guests[0].wins.shares.length == 6 && !t.guests[0].wins.shares[0].ofThousand);
    t.go(0, 2);
    assert(!t.isOut(0));
    foreach (form; [0, 3, 255])
        t.tell(0, ChooseForm(1, cast(ubyte) form));
    assert(!t.isOut(0));
    t.tell(0, ChooseForm(1, 1));
    assert(t.isOut(0) && t.guests[0].mission.form == 1);
    t.run(2);
    t.wound(0, 50);
    assert(!t.guests[0].formsWon.length);
    t.wound(0, 0);
    assert(t.guests[0].mission.outcome == MissionOutcome.won);
    const took = cast(uint) toMs(Tick(t.guests[0].mission.tick) - Tick(0));
    assert(took >= 2000 && t.guests[0].formsWon == [FormWon(1, 1, true, took, 2, 0, true, true, null, [Deed(DeedKind.title, 1), Deed(DeedKind.shadow, 4), Deed(DeedKind.item, 5)])], text(t.guests[0].formsWon));
    assert(t.guests[0].forms == FormsKnown([FormRow(1, 1, true, true, false, 2, took), FormRow(1, 2, true)], [TitleRow(1, 1, 1)], [Deed(DeedKind.shadow, 4)]));
    assert(t.guests[1].wins.all[0] == FirstRow(1, 1, [FirstName("Anna")], "Anna", took) && !t.guests[1].got(Opcode.formsKnown));
    assert(t.guests[0].rewards.length == 1);                    // the mission is done too
    t.run(7);
    assert(!t.isOut(0));

    // Everybody gets the first kinds once, and this deed gave one of them too
    assert(t.guests[0].own.items.count!(one => one.item == 5) == 2 && t.guests[1].own.items.count!(one => one.item == 5) == 1, text(t.guests[0].own));

    const anna = t.find(1, "Anna");
    assert(anna !in t.guests[1].shown);
    t.tell(0, ChooseDeeds(2, 0, 0, 0));
    t.tell(0, ChooseDeeds(1, 0, 0, 2));
    assert(anna !in t.guests[1].shown);
    t.tell(0, ChooseDeeds(1, vow.value, 0, 0));                 // a sign that was never earned
    assert(anna !in t.guests[1].shown);
    t.tell(0, ChooseDeeds(1, 0, 4, 0));
    Deeds seen = t.guests[1].shown[anna];
    assert(seen == Deeds(seen.tick, anna, 1, 0, 1, 1, 0, 4, 0) && t.guests[0].shown[t.guests[0].area.you].title == 1);
    t.tell(1, ChooseDeeds(1, 0, 0, 0));
    assert(t.find(0, "Bodil") !in t.guests[0].shown);
    t.come(2);
    assert(t.guests[2].shown[t.find(2, "Anna")].shadow == 4 && t.guests[2].shown.length == 1);

    // two marks are too few for three, and it says how it stands all the same
    const before = t.guests[0].got(Opcode.formsKnown);
    t.tell(0, BuyWithMarks(t.find(0, "Keeper"), 1));
    assert(t.guests[0].got(Opcode.formsKnown) == before + 1 && t.row(0, 1).marks == 2 && t.house.characters.of(1).deeds.items == [5]);
    t.tell(0, BuyWithMarks(t.find(0, "Keeper"), 2));            // nobody has that
    t.tell(0, BuyWithMarks(t.find(0, "Bodil"), 1));             // nor Bodil
    assert(t.guests[0].got(Opcode.formsKnown) == before + 1);
}

unittest // Together. Whoever has won the first form opens the second for a friend. The friend goes home after one phase and keeps its mark. A line that is lost at the end loses nothing
{
    auto t = Shrine.open;
    t.come(0);
    t.come(1);
    t.go(0, 1);
    t.wound(0, 0);
    t.run(7);
    t.tell(0, PartyWish(PartyAct.invite, "Bodil"));
    t.tell(1, AnswerQuestion(t.guests[1].questions[0].number, true));
    assert(t.row(1, 2).isOpen && !t.row(1, 2).isWon);
    // Without the friend it is shut again, which is said although nothing is won
    t.tell(1, PartyWish(PartyAct.leave));
    assert(!t.row(1, 2).isOpen);
    t.tell(0, PartyWish(PartyAct.invite, "Bodil"));
    t.tell(1, AnswerQuestion(t.guests[1].questions[$ - 1].number, true));
    assert(t.row(1, 2).isOpen);
    t.go(0, 2);
    assert(t.guests[1].questions[0].form == 2 && t.guests[1].questions[0].kind == QuestionKind.journey);
    t.tell(1, AnswerQuestion(t.guests[1].questions[0].number, true));
    assert(t.isOut(0) && t.isOut(1) && t.guests[1].mission.form == 2);
    t.wound(0, 50);
    t.wound(0, 90);                                             // healing takes no phase back
    t.tell(1, LeaveArea(t.guests[1].area.matchId));
    assert(!t.isOut(1) && t.guests[1].formsWon == [FormWon(1, 2, false, 0, 1)] && t.row(1, 2).marks == 1 && !t.row(1, 2).isWon);
    t.wound(0, 0);
    const won = t.guests[0].formsWon[$ - 1];
    assert(won == FormWon(1, 2, true, won.tookMs, 3, 0, false, true, null, [Deed(DeedKind.sign, 2), Deed(DeedKind.item, 8)]));      // two went there, so it is no time alone
    assert(t.row(0, 2) == FormRow(1, 2, true, true, false, 3, 0, 1) && t.guests[1].formsWon.length == 1);
    t.run(7);

    // Bodil has never won the first form: two phases and two for helping. Bodil's line breaks before the end
    t.go(0, 1);
    t.tell(1, AnswerQuestion(t.guests[1].questions[0].number, true));
    t.guests[1].send(Goodbye(GoodbyeReason.leaving));
    auto two = t.guests;
    t.guests = two[0 .. 1];
    t.run(1);
    t.wound(0, 0);
    assert(t.guests[0].formsWon[$ - 1].marks == 4 && t.guests[0].formsWon[$ - 1].forHelping == 2 && !t.guests[0].formsWon[$ - 1].gained.length && t.row(0, 1).marks == 6);
    t.come(1);
    assert(t.guests[1].formsWon.length == 1 && t.guests[1].formsWon[0].isWon && t.guests[1].formsWon[0].marks == 2 && t.row(1, 1).friends == 1);
    t.run(7);

    // three of the six marks buy it, once
    foreach (_; 0 .. 2)
        t.tell(0, BuyWithMarks(t.find(0, "Keeper"), 1));
    assert(t.row(0, 1).marks == 3 && t.house.characters.of(1).deeds.items == [5, 8, 13]);
}

unittest // It falls, and it is over one step later. Whoever goes home in between has won, and those who stay too, all of them as the first. Whoever goes before anything has happened hears nothing
{
    auto t = Shrine.open;
    t.come(0);
    t.come(1);
    t.go(0, 1);
    t.tell(0, LeaveArea(t.guests[0].area.matchId));
    assert(!t.isOut(0) && !t.guests[0].formsWon.length, text(t.guests[0].formsWon));
    t.tell(0, PartyWish(PartyAct.invite, "Bodil"));
    t.tell(1, AnswerQuestion(t.guests[1].questions[0].number, true));
    t.tell(0, ChooseForm(mission.value, 1));
    t.tell(1, AnswerQuestion(t.guests[1].questions[0].number, true));
    t.run(1);
    assert(t.isOut(0) && t.isOut(1));
    t.fell(0, 1);
    t.run(1 / 60.0);
    assert(!t.house.matches.stateOf(cast(uint) t.sessionOf(0)).ended);
    t.guests[1].send(LeaveArea(t.guests[1].area.matchId));
    t.run(0.5);
    assert(!t.isOut(1) && t.isOut(0));
    foreach (i; 0 .. 2)
    {
        assert(t.guests[i].formsWon.length == 1, text(t.guests[i].formsWon));
        const one = t.guests[i].formsWon[0];
        assert(one.isWon && one.isFirst && one.tookMs && one.marks == 4 && one.forHelping == 2 && t.row(i, 1).isWon);
        assert(t.guests[i].wins.all[0].names == [FirstName("Anna"), FirstName("Bodil")]);
    }
}

unittest // A win that the database refuses: both who were there are told, also the one who has no line then, and nobody has anything
{
    auto t = Shrine.open;
    t.come(0);
    t.come(1);
    t.tell(0, PartyWish(PartyAct.invite, "Bodil"));
    t.tell(1, AnswerQuestion(t.guests[1].questions[0].number, true));
    t.go(0, 1);
    t.tell(1, AnswerQuestion(t.guests[1].questions[0].number, true));
    (cast(Late) t.house.records).refuses = (const Request asked) => asked.kind == Request.Kind.deeds;
    t.guests[1].send(Goodbye(GoodbyeReason.leaving));
    auto two = t.guests;
    t.guests = two[0 .. 1];
    t.wound(0, 0);
    assert(t.guests[0].notices[$ - 1] == SocialNotice(SocialResult.cannotSave) && !t.guests[0].formsWon.length && !t.row(0, 1).isWon);
    t.come(1);
    assert(t.guests[1].notices.count(SocialNotice(SocialResult.cannotSave)) == 1 && !t.guests[1].formsWon.length);
}

unittest // Anna won the first form with a friend when it gave nothing but marks, and was the fastest later. Now it gives a title, a shadow and a piece: she has them as soon as she comes, once
{
    auto t = Shrine.open;
    foreach (uint i, players; [2, 1])
    {
        DeedRequest deed = {kind: DeedRequest.Kind.fight, fight: Fight(RunArea(90, i + 1), FormFight(FormKey(mission, 1), true, 100_000, cast(ubyte) players), [FightPart(1, 2)])};
        Request request = {kind: Request.Kind.deeds, number: ulong.max - i, deed: deed};
        t.house.memory.ask(request);
    }
    t.run(0.5);
    foreach (_; 0 .. 2)
    {
        t.come(0);
        assert(t.guests[0].forms.titles == [TitleRow(1, 1, 1, 1)] && t.guests[0].forms.owned == [Deed(DeedKind.shadow, 4)], text(t.guests[0].forms));
        assert(t.house.characters.of(1).deeds.items == [5] && t.guests[0].own.items.count!(one => one.item == 5) == 2 && !t.guests[0].formsWon.length);
        t.guests[0].send(Goodbye(GoodbyeReason.leaving));
        t.guests = null;
        t.run(1);
    }
    assert(t.house.records.asked.count!(one => one.kind == Request.Kind.deeds && one.deed.kind == DeedRequest.Kind.owed) == 1);
}

unittest // The piece of the fastest goes to Bodil while Anna is in a fight. It is not hers from then on, and as soon as she is out of the fight she reads who has it
{
    auto t = Shrine.open;
    t.come(0);
    t.come(1);
    t.go(0, 1);
    t.run(3);
    t.wound(0, 0);
    t.run(7);
    assert(t.house.characters.of(1).deeds.items == [5]);
    t.go(0, 1);
    t.go(1, 1);
    t.wound(1, 0);
    assert(t.guests[1].formsWon[0].isBest && t.isOut(0) && t.house.characters.of(1).deeds.items == null);
    assert(!t.guests[0].own.items.canFind!(one => one.item == 5));
    const gone = SocialNotice(SocialResult.pieceGone, "Bodil");
    t.run(2);
    assert(!t.guests[0].notices.canFind(gone));
    t.tell(0, LeaveArea(t.guests[0].area.matchId));
    assert(!t.isOut(0) && t.guests[0].notices.count(gone) == 1);
    t.run(2);
    assert(t.guests[0].notices.count(gone) == 1);
}

unittest // Two and the enemy fall in the same step. It is won, saved as won, and pays both: two phases, and two for helping
{
    auto t = Shrine.open;
    t.come(0);
    t.come(1);
    t.tell(0, PartyWish(PartyAct.invite, "Bodil"));
    t.tell(1, AnswerQuestion(t.guests[1].questions[0].number, true));
    t.go(0, 1);
    t.tell(1, AnswerQuestion(t.guests[1].questions[0].number, true));
    foreach (ubyte side; 0 .. 2)
        t.fell(0, side);
    t.run(0.5);
    foreach (i; 0 .. 2)
    {
        const one = t.guests[i].formsWon[0];
        assert(one.isWon && one.isFirst && one.marks == 4 && one.gained == [Deed(DeedKind.title, 1), Deed(DeedKind.shadow, 4)] && t.guests[i].rewards.length == 1, text(one));
        assert(t.house.characters.of(i + 1).done == [MissionDone(mission, 1)] && t.row(i, 2).isOpen);
    }
}

unittest // In the village there is no end to wait for: Anna reads it at once
{
    auto t = Shrine.open;
    t.come(0);
    t.come(1);
    t.go(0, 1);
    t.run(3);
    t.wound(0, 0);
    t.run(7);
    t.go(1, 1);
    t.wound(1, 0);
    assert(!t.isOut(0) && t.isOut(1) && t.guests[0].notices.count(SocialNotice(SocialResult.pieceGone, "Bodil")) == 1);
}

unittest // Gold for whoever keeps the vow from the first step of the fight to the last. Whoever stays away for a minute has lost, and keeps the mark
{
    auto t = Shrine.open;
    t.come(0);
    t.go(0, 1);
    t.wound(0, 0);
    t.run(7);
    t.tell(0, ChooseDeeds(1, 0, 0, 0));
    assert(!t.guests[0].shown[t.guests[0].area.you].vow);
    t.tell(0, ChooseTalent(vow.value));
    t.go(0, 1);
    t.wound(0, 0);
    assert(t.guests[0].formsWon[$ - 1].gained.canFind(Deed(DeedKind.golden, 1)) && t.guests[0].formsWon[$ - 1].vows == [vow.value] && t.row(0, 1).withVow && t.row(0, 1).marks == 4, text(t.guests[0].formsWon));
    t.run(7);
    assert(t.guests[0].shown[t.guests[0].area.you].vow == vow.value && t.guests[0].forms.titles == [TitleRow(1, 1, 1, 0, [VowRow(vow.value, 0)])]);
    t.go(0, 1);
    t.wound(0, 50);
    t.guests[0].send(Goodbye(GoodbyeReason.leaving));
    t.guests = null;
    t.run(62);
    t.come(0);
    assert(!t.isOut(0) && t.row(0, 1).marks == 5 && !t.guests[0].formsWon.length && t.house.characters.of(1).deeds.worn == WornDeeds(1, 0, 0, 0));
}

unittest // The rows are looked at when the server starts
{
    const rows = honourRows;
    const items = new const ItemRules(itemRows);
    auto plan = new MissionPlan;
    plan.def = MissionDef(mission, 3);
    MissionFormDef first = {id: FormId(1), mission: mission, order: 1, name: "One"};
    plan.forms = [first];
    const(MissionPlan)*[] missions = [plan];
    assert(problemOf(rows, missions, items) == "form reward 4: nobody can win that form");
    HonourRows wrong;
    wrong.rewards = [FormRewardDef(7, mission, 1, RewardWhen.fastest, Gives.title, 1)];
    assert(problemOf(wrong, missions, items));
    wrong.rewards = [FormRewardDef(7, mission, 1, RewardWhen.won, Gives.golden, 1)];
    assert(problemOf(wrong, missions, items));
    wrong.rewards = null;
    wrong.wares = [MarkWareDef(1, keeper, mission, 1, 0, 30)];
    assert(problemOf(wrong, missions, items) && !problemOf(HonourRows.init, null, items));
    // Of the mask there is one: for whoever is the fastest in one form, and nowhere else
    const mask = item("horned_mask").value, fastest = FormRewardDef(8, mission, 1, RewardWhen.fastest, Gives.item, mask);
    MissionFormDef second = {id: FormId(2), mission: mission, order: 2, name: "Two"};
    plan.forms ~= second;
    HonourRows sole;
    sole.rewards = [fastest];
    assert(!problemOf(sole, missions, items));
    sole.wares = [MarkWareDef(1, keeper, mission, 1, 9, mask)];
    assert(problemOf(sole, missions, items));
    sole.wares = null;
    foreach (when, form; [RewardWhen.won: 1, RewardWhen.fastest: 2])
    {
        sole.rewards = [fastest, FormRewardDef(9, mission, cast(ubyte) form, when, Gives.item, mask)];
        assert(problemOf(sole, missions, items));
    }
    sole.rewards = sole.rewards[1 .. 2];
    sole.rewards[0].when = RewardWhen.won;
    assert(problemOf(sole, missions, items));
    assert(percentsOf(rows, rogue, 1) == [100, 50] && percentsOf(rows, rogue, 2) == [100, 50, 20] && !percentsOf(rows, mage, 1).length);
}

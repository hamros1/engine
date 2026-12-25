/// What lies between the places and their missions: who has taken one, who stands at a gate and sees the map, who goes along, and what they get for it.
/// It knows accounts and where they are. How a mission runs is the area's own.
module engine.server.errands;

import engine.core.math : length;
import engine.game.talks : MissionId, TalkFacts;
import engine.game.world : Verdict;
import engine.protocol;
import engine.server.areamaker : Running;
import engine.server.arearows : AreaEntry, AreaPlan, GatePlan;
import engine.server.characters : AreaEnd, Storage;
import engine.server.travel : Person;
import engine.server.whereabouts : Whereabouts;
import std.algorithm : any, canFind, countUntil, filter, map, remove;
import std.array : array;

package final class Errands
{
    private enum double looksEvery = 0.25;      /// seconds between two looks at who stands at a gate. Ours

    /// A party that is asked whether it comes along.
    private static struct Journey
    {
        ulong leader;
        const(AreaPlan)* plan;
        ubyte form;
        ulong[] coming;
        double until;
    }

    private static struct Asked
    {
        uint number;
        ulong account;
        QuestionKind kind;
        ulong leader;                           /// whose journey
    }

    private Whereabouts all;
    private const uint journeyMs;
    private MissionId[][ulong] taken;           /// said yes to and not done yet, only as long as somebody remembers them
    private PlaceRow[][ulong] lists;            /// what everybody at a gate was told
    private Journey[] journeys;
    private Asked[] asked;
    private double now = 0, looked = -double.infinity;

    this(Whereabouts all, uint journeyMs)
    {
        this.all = all;
        this.journeyMs = journeyMs;
    }

    /// What people ask about somebody before they speak.
    TalkFacts facts(ulong account) const
    {
        return TalkFacts(all.characters.played(account), all.characters.of(account).done, taken.get(account, null));
    }

    /// Whoever offered it has something to say to a yes and to a no.
    void answerTalk(Person person, const AnswerTalk message)
    {
        auto area = person.where.area;
        const mission = area.takeOffer(person.unit, message);
        if (!mission)
            return;
        if (message.yes && !taken.get(person.account, null).canFind(mission))
            taken[person.account] ~= mission;
        area.say(person.unit, area.state.at(message.unit), facts(person.account), !message.yes);
    }

    /// Once in every step, after everybody is where they are and was told so.
    void step(double now)
    {
        this.now = now;
        foreach (ref one; all.characters.won)
            reward(one.account, one.mission, one.isNew);
        if (now - looked >= looksEvery)
        {
            looked = now;
            foreach (person; all.present)
                watch(person);
        }
        foreach (person; all.present)
            askOnwards(person);
        foreach (number; asked.filter!(one => one.leader && !all.parties.membersOf(one.leader).canFind(one.account)).map!(one => one.number).array)
            withdraw(number);                   // they are not with them any more
        foreach (leader; journeys.filter!(one => now >= one.until || !asked.any!(question => question.leader == one.leader)).map!(one => one.leader).array)
            depart(leader);
    }

    // ---- the gate

    private bool isFree(const Person person) const
    {
        return person.session && !person.loading && !person.goal && person.where && !person.where.row.kind.ends;
    }

    /// The gate where they stand, or null.
    private const(GatePlan)* gateOf(const Person person) const
    {
        if (!isFree(person))
            return null;
        const unit = &person.where.area.state.unit(person.unit);
        foreach (ref gate; all.maker.gates)
            if (gate.def.map == person.where.row.area.map && (unit.body_.position - gate.place.position).length <= gate.def.within)
                return &gate;
        return null;
    }

    private PlaceRow[] placesFor(const Person person) const
    {
        PlaceRow[] rows;
        if (const gate = gateOf(person))
            foreach (plan; all.maker.behind(gate.def.id))
                rows ~= PlaceRow(plan.area.mission.value, stateOf(person.account, plan));
        return rows;
    }

    private PlaceState stateOf(ulong account, const(AreaPlan)* plan) const
    {
        const members = all.parties.membersOf(account), those = members.length ? members : [account];
        if (!those.any!(one => taken.get(one, null).canFind(plan.area.mission)))
            return PlaceState.notTaken;
        if (those.length > plan.mission.def.mostPlayers)
            return PlaceState.tooMany;
        return members.length && !all.parties.leads(account) ? PlaceState.notLeader : PlaceState.open;
    }

    private void watch(Person person)
    {
        const old = person.account in lists;
        auto rows = placesFor(person);
        if (old ? *old == rows : !rows.length)
            return;
        if (rows.length)
            lists[person.account] = rows;
        else
            lists.remove(person.account);
        if (isFree(person))
            all.presence.send(person.account, PlaceList(rows));
    }

    // ---- going there

    /// Form: one that this party has opened, or nothing happens.
    void choose(Person person, uint mission, ubyte form)
    {
        const rows = placesFor(person);
        const at = rows.countUntil!(row => row.mission == mission && row.state == PlaceState.open);
        if (at < 0 || journeys.any!(one => one.leader == person.account))
            return;
        const plan = all.maker.behind(gateOf(person).def.id)[at];
        if (!all.honours.mayChoose(person.account, plan, form))
            return;
        if (all.characters.storage == Storage.away)
        {
            lists.remove(person.account);       // the sheet comes again
            return all.presence.notify(person.account, SocialResult.cannotSave);
        }
        journeys ~= Journey(person.account, plan, form, null, now + journeyMs / 1000.0);
        foreach (account; all.parties.membersOf(person.account))
            if (account != person.account)
                if (auto other = account in all.people)
                    if (isFree(*other))
                        ask(account, QuestionKind.journey, all.presence.nameOf(person.account), journeyMs, mission, person.account, shownForm(plan, form));
        if (asked.any!(one => one.leader == person.account))
            all.presence.notify(person.account, SocialResult.askedParty);
    }

    /// Everybody has answered, or it has taken too long. Whoever leads may have gone somewhere else meanwhile, and then nobody goes.
    private void depart(ulong leader)
    {
        const at = journeys.countUntil!(one => one.leader == leader);
        const journey = journeys[at];
        journeys = journeys.remove(at);
        foreach (number; asked.filter!(one => one.leader == leader).map!(one => one.number).array)
            withdraw(number);
        Person[] those;
        const together = all.parties.membersOf(leader);
        foreach (account; leader ~ journey.coming.filter!(one => together.canFind(one)).array)
            if (auto person = account in all.people)
                if (isFree(*person))
                    those ~= *person;
        if (!those.length || those[0].account != leader || stateOf(leader, journey.plan) != PlaceState.open
            || !all.honours.mayGo(those.map!(one => one.account).array, journey.plan, journey.form))
        {
            foreach (person; those)
            {
                lists.remove(person.account);
                all.presence.notify(person.account, SocialResult.journeyOff);
            }
            return;
        }
        foreach (person; those)
        {
            all.stopSeeking(person);
            person.character = all.characters.of(person.account);
        }
        all.travel.reserve([those], journey.plan, journey.form);
        const gates = all.maker.gates;
        const back = gates[gates.countUntil!(gate => gate.def.id == journey.plan.area.gate)].back;
        foreach (person; those)
        {
            all.travel.letGo(person);
            person.home.place = back;
            all.travel.enter(person);
            lists.remove(person.account);
        }
    }

    /// Home before it is over. The others go on.
    void leave(Person person, const LeaveArea message)
    {
        const where = person.where;
        if (where.row.kind.entry == AreaEntry.gate && where.number.area == message.matchId && !where.area.isOver)
        {
            forgetQuestions(person.account);
            left(person);
            person.character = all.characters.of(person.account);
            all.settle(person);
        }
    }

    /// They go for good, before it is over. If it is won already it is theirs too.
    void left(Person person)
    {
        auto one = person.where;
        if (!one || one.area.isOver || all.honours.left(one, person.account) || one.area.outcome != Verdict.won)
            return;
        all.characters.won(AreaEnd(one.number, one.row.kind.entry, 255, null, [AreaEnd.Part(person.account)]), one.row.area.mission);
    }

    // ---- questions

    private void ask(ulong account, QuestionKind kind, string from, uint ms, uint mission, ulong leader = 0, ubyte form = 0)
    {
        const number = all.presence.newQuestion;
        asked ~= Asked(number, account, kind, leader);
        all.presence.send(account, Question(number, kind, from, cast(ubyte)((ms + 999) / 1000), mission, form));
    }

    /// As the messages say it: 0 for a mission that has no others.
    private static ubyte shownForm(const(AreaPlan)* plan, ubyte form)
    {
        return plan.mission.forms.length ? form : 0;
    }

    private void withdraw(uint number)
    {
        const at = asked.countUntil!(one => one.number == number);
        const account = asked[at].account;
        asked = asked.remove(at);
        all.presence.send(account, QuestionGone(number));
    }

    /// Whoever takes part in a mission that asks is asked, also when they come back meanwhile.
    private void askOnwards(Person person)
    {
        const open = asked.countUntil!(one => one.account == person.account && one.kind == QuestionKind.onwards);
        uint left;
        const isAsked = !person.loading && person.where && person.where.area.asks(person.unit, left);
        if (isAsked && open < 0)
            ask(person.account, QuestionKind.onwards, person.where.plan.mission.wardName, left, person.where.row.area.mission.value, 0, shownForm(person.where.plan, person.where.form));
        else if (!isAsked && open >= 0)
            withdraw(asked[open].number);
    }

    void answer(Person person, const AnswerQuestion message)
    {
        const at = asked.countUntil!(one => one.number == message.question && one.account == person.account);
        if (at < 0)
            return;                             // it was somebody else's to answer, or too late
        const one = asked[at];
        withdraw(one.number);
        if (one.kind == QuestionKind.onwards)
            return person.where.area.choose(person.unit, message.yes);
        foreach (ref journey; journeys)
            if (journey.leader == one.leader && message.yes)
                journey.coming ~= person.account;
        if (!message.yes)
            all.presence.notify(one.leader, SocialResult.declined, all.presence.nameOf(person.account));
    }

    private void forgetQuestions(ulong account)
    {
        foreach (number; asked.filter!(one => one.account == account).map!(one => one.number).array)
            withdraw(number);
    }

    // ---- the end

    /// An area is over. Nobody hears of a prize before it is saved.
    void ended(const Running one, const AreaEnd end)
    {
        if (one.row.mission && end.verdicts.length && end.verdicts[0] == Verdict.won && end.parts.length)
            all.characters.won(end, one.row.area.mission);
    }

    private void reward(ulong account, MissionId mission, bool isNew)
    {
        if (auto open = account in taken)
            *open = (*open).remove!(one => one == mission);
        auto person = account in all.people;
        if (!person)
            return;
        const looks = all.maker.looksOf([mission]);
        all.presence.send(account, Rewarded(mission.value, isNew && looks.length ? looks[0] : 0));
        if (!person.loading && person.where)
            person.where.area.wear(person.unit, all.maker.looksOf(all.characters.of(account)));
    }

    /// The line is lost.
    void lose(ulong account)
    {
        forgetQuestions(account);
        lists.remove(account);
        const at = journeys.countUntil!(one => one.leader == account);
        if (at < 0)
            return;
        journeys = journeys.remove(at);
        foreach (number; asked.filter!(one => one.leader == account).map!(one => one.number).array)
            withdraw(number);
    }

    /// Nobody remembers them any more.
    void forget(ulong account)
    {
        taken.remove(account);
    }
}

/// Duels: challenging somebody, where they are fought, and how they end. A duel is an area like a match, only smaller and entered so.
module engine.server.duels;

import engine.core.math : length;
import engine.game.auras : hasAura;
import engine.game.defs : AuraKind, Yielded;
import engine.game.unit : Body, UnitId;
import engine.protocol;
import engine.server.areamaker : Running;
import engine.server.arearows : AreaEntry, AreaPlan;
import engine.server.characters : AreaEnd;
import engine.server.flags : flagPlace, Flags, grounded, isPlace;
import engine.server.gate : Gate;
import engine.server.parties : PartyRulesDef;
import engine.server.sights : Sights;
import engine.server.travel : Person;
import engine.server.whereabouts : Whereabouts;
import std.algorithm : any, canFind, count, countUntil, filter, remove;
import std.array : array;

package final class Duels
{
    private static struct Asked { uint number; ulong from, to; double until; uint flag; }
    private static struct Refusal { ulong from, to; double until; }

    private Whereabouts all;
    private const PartyRulesDef rules;      /// one is asked to a duel as into a party
    private Asked[] asked;
    private Refusal[] refusals;
    private Sights sights;
    private Flags flags;
    private double now = 0;

    this(Whereabouts all, const PartyRulesDef rules)
    {
        this.all = all;
        this.rules = rules;
        flags = new Flags;
    }

    /// Too late, or one of the two has gone.
    void step(double now)
    {
        this.now = now;
        refusals = refusals.remove!(one => now >= one.until);
        foreach (one; asked.filter!(one => now >= one.until || !standsWith(one.from, one.to)).array)
        {
            withdraw(one);
            if (now >= one.until)
                refuse(one);
            all.presence.notify(one.from, SocialResult.duelOff);
        }
    }

    // ---- the challenge

    void challenge(Person person, const Challenge message)
    {
        void say(SocialResult why, string name = null) { all.presence.notify(person.account, why, name); }
        const name = tidyName(message.name), other = all.presence.accountOf(name);
        if (!other)
            return say(SocialResult.notPlaying, name);
        if (other == person.account)
            return say(SocialResult.yourself);
        if (hasAura(person.where.area.state, person.where.area.state.unit(person.unit), AuraKind.stealth))
            return say(SocialResult.isHidden);
        if (all.presence.ignores(other, person.account))
            return say(SocialResult.ignoresYou, name);
        if (all.presence.ignores(person.account, other))
            return say(SocialResult.youIgnore, name);
        const both = asked.countUntil!(one => one.from == other && one.to == person.account);
        if (both >= 0)                          // they have asked each other
            return answer(person, AnswerQuestion(asked[both].number, true));
        SocialResult why;
        if (!mayFight(person.account, other, 0, why))
            return say(why, name);
        if (asked.any!(one => one.from == person.account || one.to == person.account || one.from == other || one.to == other))
            return say(SocialResult.isAsked);
        if (refusals.canFind!(one => one.from == person.account && one.to == other))
            return say(SocialResult.saidNo, name);
        const number = all.presence.newQuestion;
        asked ~= Asked(number, person.account, other, now + rules.inviteMs / 1000.0, plant(person, all.people[other]));
        say(SocialResult.challenged, all.presence.nameOf(other));
        all.presence.send(other, Question(number, QuestionKind.duel, all.presence.nameOf(person.account), cast(ubyte)(rules.inviteMs / 1000)));
    }

    void answer(Person person, const AnswerQuestion message)
    {
        const at = asked.countUntil!(one => one.number == message.question && one.to == person.account);
        if (at < 0)
            return;                             // too late, or it was not theirs to answer
        const one = asked[at];
        if (!message.yes)
        {
            withdraw(one);
            refuse(one);
            return all.presence.notify(one.from, SocialResult.declined, all.presence.nameOf(one.to));
        }
        SocialResult why;
        if (!mayFight(one.from, one.to, one.flag, why))
        {
            withdraw(one);
            all.presence.notify(one.from, why, all.presence.nameOf(one.to));
            return all.presence.notify(one.to, why, all.presence.nameOf(one.from));
        }
        asked = asked.remove(at);
        all.presence.send(one.to, QuestionGone(one.number));
        begin(all.people[one.from], person, one.flag);
    }

    /// WoW's /forfeit: a no, a challenge taken back, or the end of a duel around a flag. In the ring nobody gives up.
    void forfeit(Person person)
    {
        const at = asked.countUntil!(one => one.to == person.account || one.from == person.account);
        if (at >= 0)
        {
            const one = asked[at];
            if (one.to == person.account)
                return answer(person, AnswerQuestion(one.number, false));
            withdraw(one);
            refuse(one);                        // or one could ask and take it back without end, each time with a flag for everybody
            return all.presence.notify(one.from, SocialResult.duelOff);
        }
        if (person.where.isAtFlag)
            person.where.area.receive(person.unit, Forfeit());      // also while it counts down: then it is their first step
    }

    /// Both are in the same place, and nowhere else soon.
    private bool standsWith(ulong a, ulong b) const
    {
        bool isFree(const Person person) { return person.session && !person.loading && !person.goal && person.where && !person.where.row.kind.ends; }
        const one = a in all.people, other = b in all.people;
        return one && other && isFree(*one) && isFree(*other) && one.where is other.where;
    }

    /// Flag: the one that stands there for these two already, or 0.
    private bool mayFight(ulong from, ulong to, uint flag, out SocialResult why)
    {
        bool no(SocialResult reason) { why = reason; return false; }
        if (!standsWith(from, to))
            return no(SocialResult.memberAway);
        auto one = all.people[from], other = all.people[to];
        const plan = planOf(one, other, flag);
        if (!plan)
            return no(SocialResult.noRing);
        if (!one.where.area.isNear(one.unit, other.unit, plan.kind.challengeYards))
            return no(SocialResult.tooFar);
        const rules = &plan.duel.def;
        if (plan.kind.entry == AreaEntry.challenge)
            return all.maker.running.count!(ring => ring.around is one.where && ring.plan is plan) < rules.atOnce || no(SocialResult.ringTaken);
        if (flag)
            return isAt(one, flag) && isAt(other, flag) || no(SocialResult.tooFar);
        return flags.countIn(one.where) < rules.atOnce && !flags.isNear(one.where, placeFor(one, other).position, rules.apartYards) || no(SocialResult.flagTaken);
    }

    /// The ring on whose ground both stand, or else a flag where the place allows it. Null: neither.
    private const(AreaPlan)* planOf(const Person one, const Person other, uint flag) const
    {
        const place = one.where.row.area;
        if (!flag)
            if (const ring = all.maker.ringOn(place.map, bodyOf(one), bodyOf(other)))
                return ring;
        return place.flagDuels ? all.maker.first(AreaEntry.flag) : null;
    }

    private static Body bodyOf(const Person person)
    {
        return person.where.area.state.unit(person.unit).body_;
    }

    /// Whoever has walked away from it since does not begin outside its border.
    private bool isAt(const Person person, uint flag) const
    {
        foreach (ref border; person.where.area.state.rules.tables.matchBorders)
            if (border.mode == all.maker.first(AreaEntry.flag).area.mode)
                return length(bodyOf(person).position - flags.of(flag)) <= border.returnYards;
        return true;
    }

    private static Body placeFor(const Person asks, const Person asked)
    {
        const world = asks.where.area.state;
        return flagPlace(world.map, world.rules.movement, bodyOf(asks), bodyOf(asked));
    }

    /// Gives its number, or 0 if they would fight in a ring.
    private uint plant(Person asks, Person asked)
    {
        if (planOf(asks, asked, 0).kind.entry != AreaEntry.flag)
            return 0;
        const DuelSide[2] sides = [sideOf(asks.account), sideOf(asked.account)];
        return flags.plant(asks.where, placeFor(asks, asked), sides);
    }

    private DuelSide sideOf(ulong account)
    {
        return DuelSide(all.presence.nameOf(account), all.characters.of(account).class_.value);
    }

    private void begin(Person one, Person other, uint flag)
    {
        auto around = one.where;
        if (!flag)
            flag = plant(one, other);           // they have left the ground of the ring since
        const(AreaPlan)* plan = planOf(one, other, flag);
        if (flag)
            plan = standing(plan, around, [bodyOf(one), bodyOf(other)]);
        foreach (person; [one, other])
        {
            all.stopSeeking(person);
            person.character = all.characters.of(person.account);
        }
        all.travel.reserve([[one], [other]], plan);
        auto duel = one.goal;
        duel.around = around;
        if (flag)
        {
            duel.area.surround(flags.of(flag));
            flags.begin(flag, duel);
        }
        foreach (person; [one, other])
        {
            all.travel.letGo(person);
            all.travel.enter(person);
        }
        sights.open(duel, around);
        if (flag)
            sights.open(around, duel);          // as if they were still there
        foreach (near; all.maker.running)
            if (near !is duel && near.around is around)
            {
                if (flag)
                    sights.open(near, duel);
                if (near.isAtFlag)              // also when the new one is in the ring
                    sights.open(duel, near);
            }
    }

    /// The row of a flag for this one place, and where the two stand in it.
    private static const(AreaPlan)* standing(const(AreaPlan)* row, const Running around, const Body[2] both)
    {
        const world = around.area.state;
        auto area = cast() row.area;
        area.map = around.row.area.map;
        Body[] starts;
        foreach (ref one; both)
            starts ~= grounded(world.map, world.rules.movement, one);
        auto plan = new AreaPlan(area, row.kind, world.map, starts);
        plan.duel = row.duel;
        return plan;
    }

    private void withdraw(const Asked gone)
    {
        asked = asked.remove!(one => one.number == gone.number);
        all.presence.send(gone.to, QuestionGone(gone.number));
        if (gone.flag)
            flags.pull(gone.flag);
    }

    private void refuse(const Asked one)
    {
        refusals ~= Refusal(one.from, one.to, now + rules.askAgainMs / 1000.0);
    }

    // ---- those who look on

    /// Those who are within so many yards of this one, on whichever side of the edge of a duel, and what they call them. 0: they do not see them.
    void eachNear(const Person speaker, float yards, scope void delegate(ulong account, ushort speaker) tell)
    {
        static const(Running) placeOf(const Running where) { return where.around ? where.around : where; }
        const where = speaker.where;
        foreach (other; all.present)
        {
            if (!where || !other.where || other.loading || placeOf(other.where) !is placeOf(where))
                continue;
            if (length(bodyOf(other).position - bodyOf(speaker).position) <= yards)
                tell(other.account, other.where is where ? where.area.numberOf(speaker.unit) : sights.numberOf(where, speaker.unit, other.where));
        }
    }

    void tell(Gate gate)
    {
        sights.tell(gate, all.maker.running, all.present);
        flags.tell(gate, all.maker.running, all.present);
    }

    /// It is decided. Whoever stands around hears it in words too, and so do the two.
    void ended(const Running one, const AreaEnd end)
    {
        if (!one.around)
            return;
        const won = end.parts.countUntil!(part => part.side == end.winner);
        if (one.isAtFlag)
            return endedAtFlag(one, end, won);
        foreach (person; all.present)
            if (!person.loading && (person.where is one || person.where is one.around))
                all.presence.notify(person.account, won < 0 ? SocialResult.evenDuel : SocialResult.wonDuel, won < 0 ? null : all.presence.nameOf(end.parts[won].account));
    }

    /// Its flag says how it came out, by name. And the two stay where it ended.
    private void endedAtFlag(const Running one, const AreaEnd end, ptrdiff_t won)
    {
        const world = one.area.state;
        foreach (person; all.people)
            if (person.where is one)
            {
                const unit = &world.unit(person.unit);
                Body place = {position: unit.body_.position, facing: unit.body_.facing, medium: unit.body_.medium};     // whoever was in the air goes on falling
                if (person.home.stood && isPlace(world.map, world.rules.movement, place))
                    person.home.place = place;
            }
        if (won < 0 || end.parts.length != 2)
            return flags.fall(one, DuelEnd.even, null, typeof(Body.position).init);
        const lost = end.parts[1 - won];
        const loser = &world.unit(all.people[lost.account].unit);
        flags.fall(one, loser.yielded == Yielded.fled ? DuelEnd.fled : DuelEnd.defeated, [sideOf(end.parts[won].account), sideOf(lost.account)], loser.body_.position);
    }
}

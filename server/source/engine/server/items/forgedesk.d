/// Where clothes are forged: near somebody who does it, and in calm. What changes goes through the desk of whoever owns the piece. PLANS.md, section 65.
module engine.server.items.forgedesk;

import engine.game.auras : hasAura;
import engine.game.defs : AuraKind;
import engine.game.forging : Design, MaterialId, materialsOf;
import engine.game.talks : MissionId;
import engine.protocol;
import engine.server.characters : Character, Forged;
import engine.server.items.bags : Bags;
import engine.server.items.forging;
import engine.server.parties : PartyRulesDef;
import engine.server.travel : Person;
import engine.server.whereabouts : Whereabouts;
import std.algorithm : any, canFind, countUntil, filter, map, remove;
import std.array : array;

final class ForgeDesk
{
    private enum double looksEvery = 0.25;      /// seconds between two looks at who has learned a material. Ours, as at the gates

    /// Somebody would forge this for somebody else, who has not answered yet.
    private static struct Offer { uint number; ulong from, to; double until; Design design; }
    private static struct Refusal { ulong from, to; double until; }

    private Whereabouts all;
    private const PartyRulesDef rules;          /// one is asked as into a party
    private const ForgeRules forging;           /// or null
    private Offer[] offers;
    private Refusal[] refusals;
    private const(MaterialId)[][ulong] told;    /// by account, of those who are in the world
    private double[2][ulong] asked;             /// when each account asked for the last two things. A third within a second of the first is refused. Ours
    private double now = 0, looked = -double.infinity;

    this(Whereabouts all, const PartyRulesDef rules, const ForgeRules forging)
    {
        this.all = all;
        this.rules = rules;
        this.forging = forging;
    }

    /// The materials that somebody knows.
    const(MaterialId)[] knownTo(const Character character) const
    {
        return forging ? materialsOf(forging.rows.materials, all.maker.honours.rewards, character.deeds.forms, character.done.map!((ref const one) => MissionId(one.mission.value)).array) : null;
    }

    void step(double now)
    {
        this.now = now;
        refusals = refusals.remove!(one => now >= one.until);
        foreach (one; offers.filter!(one => now >= one.until || !areThere(one)).array)
        {
            withdraw(one);
            if (now >= one.until)
                refuse(one);
            all.presence.notify(one.from, SocialResult.forgeDeclined, all.presence.nameOf(one.to));
        }
        if (!forging || now - looked < looksEvery)
            return;
        looked = now;
        foreach (person; all.present)
            if (!person.loading && person.where)
            {
                const known = knownTo(all.characters.of(person.account));
                if (told.get(person.account, null) != known)
                {
                    told[person.account] = known;
                    all.presence.send(person.account, ForgeKnown(known.map!(one => uint(one.value)).array));
                }
            }
    }

    /// Said to whoever asks, and nothing is done.
    private bool isTooFast(const Person person, uint request)
    {
        auto times = &asked.require(person.account, [-double.infinity, -double.infinity]);
        if (now - (*times)[0] < 1)
        {
            all.presence.send(person.account, ItemAnswer(request, ItemResult.tooFast));
            return true;
        }
        *times = [(*times)[1], now];
        return false;
    }

    // ---- one's own

    void on(Person person, const Forge m)
    {
        if (isTooFast(person, m.request))
            return;
        const design = designOf(m.design);
        make(person, m.request, design, (ref Bags bags) => bags.forge(madeBy(person.account, design), knownTo(all.characters.of(person.account))));
    }

    void on(Person person, const Remake m)
    {
        if (isTooFast(person, m.request))
            return;
        const design = designOf(m.design), id = m.id;
        make(person, m.request, design, (ref Bags bags) => bags.remake(id, design, knownTo(all.characters.of(person.account))));
    }

    void on(Person person, const Melt m)
    {
        if (isTooFast(person, m.request))
            return;
        const id = m.id;
        all.desk.ask(person, m.request, (ref Bags bags) => whyNot(person, bags, ItemResult.done, () => bags.melt(id)));
    }

    /// It is asked again when it is their turn: they may have gone away while something else was saved.
    private void make(Person person, uint request, const Design design, ItemResult delegate(ref Bags) act)
    {
        all.desk.ask(person, request, (ref Bags bags) => whyNot(person, bags, faultOf(design), () => act(bags)));
    }

    private ItemResult whyNot(const Person person, const ref Bags bags, ItemResult fault, scope ItemResult delegate() act) const
    {
        return !isAtForge(person) ? ItemResult.tooFar : !bags.calm ? ItemResult.needsCalm : fault != ItemResult.done ? fault : act();
    }

    private ItemResult faultOf(const Design design) const
    {
        return all.entrants.pretends(design.name) ? ItemResult.takenName : ItemResult.done;
    }

    private Forged madeBy(ulong account, const Design design) const
    {
        return Forged(design, account, all.characters.of(account).name);
    }

    private static bool isAtForge(const Person person)
    {
        return person.session && !person.loading && !person.goal && person.where && !person.where.row.kind.ends && person.where.area.isAtForge(person.unit);
    }

    // ---- for somebody else

    void on(Person person, const OfferForge m)
    {
        if (isTooFast(person, m.request))
            return;
        const design = designOf(m.design), name = tidyName(m.name), other = all.presence.accountOf(name);
        void say(ItemResult result) { all.presence.send(person.account, ItemAnswer(m.request, result)); }
        /// Why not has to do with the other one, and is said by name.
        void sayOf(SocialResult why)
        {
            all.presence.notify(person.account, why, other ? all.presence.nameOf(other) : name);
            say(ItemResult.notThere);
        }
        const mine = all.desk.bagsOf(person);
        const fault = whyNot(person, mine, faultOf(design), () => ItemResult.done);
        if (fault != ItemResult.done)
            return say(fault);
        if (!other)
            return sayOf(SocialResult.notPlaying);
        if (other == person.account)
            return sayOf(SocialResult.forgeYourself);
        if (all.presence.ignores(other, person.account))
            return sayOf(SocialResult.ignoresYou);
        if (all.presence.ignores(person.account, other))
            return sayOf(SocialResult.youIgnore);
        auto friend = all.people[other];
        if (!isAtForge(friend) || friend.where !is person.where || hasAura(friend.where.area.state, friend.where.area.state.unit(friend.unit), AuraKind.stealth))
            return sayOf(SocialResult.forgeTooFar);
        if (offers.any!(one => one.from == person.account || one.to == person.account || one.from == other || one.to == other))
            return sayOf(SocialResult.forgeBusy);
        if (refusals.canFind!(one => one.from == person.account && one.to == other))
            return sayOf(SocialResult.saidNo);
        const known = knownTo(all.characters.of(other));
        auto theirs = all.desk.bagsOf(friend);
        const result = theirs.forge(madeBy(person.account, design), known);
        if (result == ItemResult.noRoom || result == ItemResult.tooMany)
            return sayOf(SocialResult.lacksRoom);
        if (result == ItemResult.notKnown && forging && !known.canFind(design.material))
            return sayOf(SocialResult.lacksMaterial);
        if (result != ItemResult.done)
            return say(result);
        const offer = Offer(all.presence.newQuestion, person.account, other, now + rules.inviteMs / 1000.0, design);
        offers ~= offer;
        say(ItemResult.done);
        all.presence.send(other, ForgeOffer(offer.number, rowOf(design)));
        all.presence.send(other, Question(offer.number, QuestionKind.forge, all.presence.nameOf(person.account), cast(ubyte)(rules.inviteMs / 1000)));
    }

    void answer(Person person, const AnswerQuestion message)
    {
        const at = offers.countUntil!(one => one.number == message.question && one.to == person.account);
        if (at < 0)
            return;                             // too late, or it was not theirs to answer
        const one = offers[at];
        withdraw(one);
        const name = all.presence.nameOf(one.to);
        if (!message.yes || !areThere(one))
        {
            if (!message.yes)
                refuse(one);
            return all.presence.notify(one.from, SocialResult.forgeDeclined, name);
        }
        const made = madeBy(one.from, one.design), from = one.from;
        all.desk.ask(person, 0, (ref Bags bags) => whyNot(person, bags, ItemResult.done, () => bags.forge(made, knownTo(all.characters.of(person.account)))), (result)
        {
            const why = result == ItemResult.done ? SocialResult.forgedFor : result == ItemResult.noRoom || result == ItemResult.tooMany ? SocialResult.lacksRoom
                : result == ItemResult.cannotSave ? SocialResult.cannotSave : SocialResult.forgeTooFar;
            all.presence.notify(from, why, name);
            if (result == ItemResult.done)      // it is saved, and they have been told all that is theirs
                all.presence.notify(person.account, SocialResult.forgedForYou, made.makerName);
        }, true);
    }

    private bool areThere(const Offer one) const
    {
        const from = one.from in all.people, to = one.to in all.people;
        return from && to && isAtForge(*from) && isAtForge(*to) && from.where is to.where;
    }

    private void withdraw(const Offer one)
    {
        offers = offers.remove!(other => other.number == one.number);
        all.presence.send(one.to, QuestionGone(one.number));
    }

    private void refuse(const Offer one)
    {
        refusals ~= Refusal(one.from, one.to, now + rules.askAgainMs / 1000.0);
    }

    /// Their line is gone, or another one has come.
    void lose(ulong account)
    {
        told.remove(account);
        asked.remove(account);
    }
}

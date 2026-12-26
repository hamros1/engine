/// Players who stay together, wherever each of them is. It knows accounts, and never an area, a side or a rule. The refusals come in the order of
/// WoW's emulators (GroupHandler.cpp). Nothing of it is saved.
module engine.server.parties;

import engine.core.table : Key, Table;
import engine.protocol;
import engine.server.presence : Presence;
import std.algorithm : canFind, countUntil, filter, map, min, remove;
import std.array : array;

@Table("party_rules") struct PartyRulesDef
{
    @Key uint id;
    uint most;                  /// members
    uint inviteMs;              /// to answer
    uint askAgainMs;            /// after a no
    uint leaderAwayMs;          /// then the next one leads
    uint awayMs;                /// then somebody is out
    uint newsMs;                /// between two reports of how the others are
    uint journeyMs;             /// to say whether one comes along on a mission
}

struct PartyTables
{
    PartyRulesDef[] partyRules;
}

final class Parties
{
    private static struct Member
    {
        ulong account;
        PartyMember seen;       /// as the others know them
        double awaySince;
        uint area;              /// the number of the one where they are, or 0
    }

    private static final class Party
    {
        Member[] members;       /// in the order in which they came
        ulong leader;

        ptrdiff_t placeOf(ulong account) const { return members.countUntil!(one => one.account == account); }
    }

    private static struct Invite
    {
        uint number;
        ulong from, to;
        double until;
    }

    private static struct Refusal
    {
        ulong from, to;
        double until;           /// nobody is asked again before
    }

    private Presence people;
    private const PartyRulesDef rules;
    private Party[ulong] parties;       /// by account
    private Invite[] invites;
    private Refusal[] refusals;
    private ulong[] changed;            /// everybody whose party is another one than before
    private double now = 0, toldAt = -double.infinity;

    this(Presence people, const PartyRulesDef rules)
    in (rules.most >= 2 && rules.most <= largestParty && rules.inviteMs / 1000 <= ubyte.max && rules.journeyMs / 1000 <= ubyte.max)
    {
        this.people = people;
        this.rules = rules;
    }

    /// Once in every step, before anything that players send.
    void step(double now)
    {
        this.now = now;
        foreach (one; invites.filter!(one => now >= one.until).array)
        {
            withdraw(one);
            refuse(one.from, one.to);
            people.notify(one.from, SocialResult.declined, people.nameOf(one.to));
        }
        refusals = refusals.remove!(one => now >= one.until);
        Party[] all;
        foreach (party; parties)
            if (!all.canFind!(one => one is party))
                all ~= party;
        foreach (party; all)
        {
            bool waited(const Member one, uint ms) { return !one.seen.isHere && now - one.awaySince >= ms / 1000.0; }
            foreach (one; party.members.filter!(one => waited(one, rules.awayMs)).array)
                if (one.account in parties)             // the last one but one has ended it
                    part(party, one.account, SocialResult.left);
            const leader = party.members.length ? party.placeOf(party.leader) : -1;
            if (leader >= 0 && waited(party.members[leader], rules.leaderAwayMs))
                foreach (ref one; party.members)
                    if (one.seen.isHere)
                    {
                        lead(party, one.account);
                        break;
                    }
        }
    }

    /// They have a connection, and are in the world, in this area. Asked in every step.
    void arrive(ulong account, uint area)
    {
        auto party = parties.get(account, null);
        if (!party)
            return;
        auto one = &party.members[party.placeOf(account)];
        if (one.area != area)
            toldAt = -double.infinity;      // what the others know of them holds no more
        one.area = area;
        if (one.seen.isHere)
            return;
        one.seen = PartyMember(people.nameOf(account), people.classOf(account), true);
        tell(party);
    }

    void leave(ulong account)
    {
        foreach (one; invites.filter!(one => one.from == account || one.to == account).array)
            withdraw(one);
        auto party = parties.get(account, null);
        if (!party)
            return;
        auto one = &party.members[party.placeOf(account)];
        if (!one.seen.isHere)
            return;
        one.seen.isHere = false;
        one.awaySince = now;
        changed ~= account;
        tell(party);
    }

    void wish(ulong account, const PartyWish message)
    {
        const name = tidyName(message.name);
        auto party = parties.get(account, null);
        final switch (message.act)
        {
        case PartyAct.invite:
            return invite(account, party, name);
        case PartyAct.leave:
            if (!party)
                return people.notify(account, SocialResult.noParty);
            return part(party, account, SocialResult.left);
        case PartyAct.remove:
        case PartyAct.lead:
            if (!party)
                return people.notify(account, SocialResult.noParty);
            if (party.leader != account)
                return people.notify(account, SocialResult.notLeader);
            const at = party.members.countUntil!(one => isSame(one.seen.name, name));
            if (at < 0)
                return people.notify(account, SocialResult.notMember, name);
            const other = party.members[at].account;
            if (other == account)
                return people.notify(account, SocialResult.yourself);
            if (message.act == PartyAct.remove)
                part(party, other, SocialResult.removed);
            else if (party.members[at].seen.isHere)
                lead(party, other);
            else
                people.notify(account, SocialResult.memberAway, party.members[at].seen.name);
        }
    }

    private void invite(ulong account, Party party, string name)
    {
        const other = people.accountOf(name);
        if (!other)
            return people.notify(account, SocialResult.notPlaying, name);
        if (other == account)
            return people.notify(account, SocialResult.yourself);
        if (people.ignores(other, account))
            return people.notify(account, SocialResult.ignoresYou, name);
        if (people.ignores(account, other))
            return people.notify(account, SocialResult.youIgnore, name);
        if (party && party.leader != account)
            return people.notify(account, SocialResult.notLeader);
        // Whoever has asked somebody will lead, and cannot be asked before that is answered
        if (other in parties || invites.canFind!(one => one.to == other || one.from == other))
            return people.notify(account, SocialResult.inParty, name);
        if (!party && invites.canFind!(one => one.to == account))
            return people.notify(account, SocialResult.inParty, people.nameOf(account));
        const waiting = invites.filter!(one => one.from == account).array.length;
        if ((party ? party.members.length : 1) + waiting >= rules.most)
            return people.notify(account, SocialResult.partyFull);
        // Whoever has said no to one of them has said no to all
        if (refusals.canFind!(one => one.to == other && (one.from == account || party && party.placeOf(one.from) >= 0)))
            return people.notify(account, SocialResult.saidNo, name);
        const number = people.newQuestion;
        invites ~= Invite(number, account, other, now + rules.inviteMs / 1000.0);
        people.notify(account, SocialResult.invited, people.nameOf(other));
        people.notify(other, SocialResult.invitedBy, people.nameOf(account));
        people.send(other, Question(number, QuestionKind.party, people.nameOf(account), cast(ubyte)(rules.inviteMs / 1000)));
    }

    void answer(ulong account, const AnswerQuestion message)
    {
        const at = invites.countUntil!(one => one.number == message.question && one.to == account);
        if (at < 0)
            return;                     // too late. They were told that the question is gone
        const one = invites[at];
        withdraw(one);
        if (!message.yes)
        {
            refuse(one.from, account);
            return people.notify(one.from, SocialResult.declined, people.nameOf(account));
        }
        auto party = parties.get(one.from, null);
        if (!party)
        {
            party = new Party;
            party.leader = one.from;
            add(party, one.from);
        }
        add(party, account);
        foreach (ref member; party.members)                 // whoever has joined reads it too
            people.notify(member.account, SocialResult.joined, people.nameOf(account));
        tell(party);
    }

    private void add(Party party, ulong account)
    {
        party.members ~= Member(account, PartyMember(people.nameOf(account), people.classOf(account), true));
        parties[account] = party;
        foreach (ref one; party.members)
            changed ~= one.account;
    }

    /// Nobody is asked again at once: after a no, no answer, or when whoever asked cannot ask any more.
    private void refuse(ulong from, ulong to)
    {
        refusals ~= Refusal(from, to, now + rules.askAgainMs / 1000.0);
    }

    /// Why is what the others hear, and whoever was removed hears it too. One alone is no party.
    private void part(Party party, ulong account, SocialResult why)
    {
        const name = party.members[party.placeOf(account)].seen.name;
        foreach (ref one; party.members)
            changed ~= one.account;
        foreach (one; invites.filter!(one => one.from == account).array)
        {
            withdraw(one);
            refuse(one.from, one.to);
        }
        party.members = party.members.remove(party.placeOf(account));
        parties.remove(account);
        people.send(account, PartyState.init);
        people.notify(account, why, why == SocialResult.removed ? null : name);
        foreach (ref one; party.members)
            people.notify(one.account, SocialResult.left, name);
        if (party.members.length == 1)
        {
            const alone = party.members[0].account;
            parties.remove(alone);
            party.members = null;
            people.send(alone, PartyState.init);
            people.notify(alone, SocialResult.disbanded);
            foreach (one; invites.filter!(one => one.from == alone).array)
                withdraw(one);
            return;
        }
        if (party.leader == account)
        {
            const next = party.members.countUntil!(one => one.seen.isHere);
            lead(party, party.members[next < 0 ? 0 : next].account);
        }
        else
            tell(party);
    }

    private void lead(Party party, ulong account)
    {
        foreach (one; invites.filter!(one => one.from == party.leader).array)
        {
            withdraw(one);
            refuse(one.from, one.to);
        }
        party.leader = account;
        foreach (ref one; party.members)
        {
            changed ~= one.account;
            people.notify(one.account, SocialResult.leads, party.members[party.placeOf(account)].seen.name);
        }
        tell(party);
    }

    private void withdraw(const Invite gone)
    {
        invites = invites.remove!(one => one.number == gone.number);
        people.send(gone.to, QuestionGone(gone.number));
    }

    private void tell(const Party party)
    {
        auto all = party.members.map!(one => PartyMember(one.seen.name, one.seen.class_, one.seen.isHere)).array;
        foreach (i, ref one; party.members)
            people.send(one.account, PartyState(cast(ubyte) i, cast(ubyte) party.placeOf(party.leader), all));
    }

    /// The accounts of their party in the order of its members, or nobody.
    ulong[] membersOf(ulong account) const
    {
        const party = account in parties;
        ulong[] all;
        if (party)
            foreach (ref one; party.members)
                all ~= one.account;
        return all;
    }

    /// What the party calls this member, also long after they have gone.
    string nameOf(ulong account, ulong member) const
    {
        const party = account in parties;
        const at = party ? party.placeOf(member) : -1;
        return at < 0 ? null : party.members[at].seen.name;
    }

    bool leads(ulong account) const
    {
        const party = account in parties;
        return party && party.leader == account;
    }

    /// Everybody who has another party than the last time that somebody asked, or whose party has another leader.
    ulong[] takeChanged()
    {
        auto taken = changed;
        changed = null;
        return taken;
    }

    /// How the others are, when it is time. Of gives what one member is told of another.
    void report(scope MemberNews delegate(ulong listener, ulong member) of)
    {
        if (now - toldAt < rules.newsMs / 1000.0)
            return;
        toldAt = now;
        foreach (account, party; parties)
        {
            MemberNews[] all;
            foreach (i, ref one; party.members)
                if (one.account != account && one.seen.isHere)
                {
                    all ~= of(account, one.account);
                    all[$ - 1].member = cast(ubyte) i;
                }
            people.send(account, PartyNews(all));
        }
    }

    private static bool isSame(string one, string other)
    {
        import std.uni : toLower;
        return one.toLower == other.toLower;
    }
}

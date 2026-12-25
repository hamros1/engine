/// What players take home from the forms of missions: who may choose which, what they are told after a fight, what they show, what they buy, and what
/// everybody may know of the first and the fastest. What a fight gives is decided in game, and saved before anybody hears of it. PLANS.md, section 57.
module engine.server.honours;

import engine.game.deeds;
import engine.game.itemdefs : ItemId;
import engine.game.mission : MissionPlan;
import engine.game.unit : UnitId;
import engine.game.world : Verdict;
import engine.protocol;
import engine.server.areamaker : Running;
import engine.server.arearows : AreaPlan;
import engine.server.characters : AreaEnd, Storage;
import engine.server.characters.deeds;
import engine.server.characters.levels : Happened;
import engine.server.honourrows;
import engine.server.items.bags : taking;
import engine.server.travel : Person;
import engine.server.whereabouts : Whereabouts;
import std.algorithm : any, canFind, filter, map;
import std.array : array;

package final class Honours
{
    private enum double looksEvery = 0.25;      /// seconds between two looks at what is open to whom, as at the gates. Ours
    private enum double countsEvery = 3600;     /// between two counts of how many people have what. Ours

    private Whereabouts all;
    private const(MissionPlan)*[] missions;     /// those with forms
    private FormsKnown[ulong] told;             /// by account, only of those who are there. Who is not in it has heard nothing,
    private FormsKnown nothing;                 /// which means this: nobody of their party has won anything
    private FormKey[][ulong] beaten;            /// whose piece of the fastest has gone to somebody else, and they have not heard of it yet
    private bool[ulong] unsaved;                /// a fight of theirs was refused, and they have not heard of it yet
    private bool[ulong] isLooked;               /// likewise, as long as they are there: whether the rows give them more than they have
    private bool knowsRecords;
    private bool[ulong] knowsWins;              /// likewise: they have the latest
    private FormWon[][ulong] waiting;           /// for whoever was away, as long as somebody remembers them
    private const(FormRecord)[] records;
    private Census census;
    private FirstWins wins;
    private double looked = -double.infinity, counted = -double.infinity;

    this(Whereabouts all)
    {
        this.all = all;
        missions = all.maker.missions.filter!(plan => plan.forms.length > 0).array;
        nothing = FormsKnown(rowsOf(missions, DeedBook.init, null));
    }

    private ref const(HonourRows) rows() const
    {
        return all.maker.honours;
    }

    // ---- which form

    private DeedBook[] booksOf(const ulong[] accounts) const
    {
        return accounts.filter!(one => all.characters.isLoaded(one)).map!(one => all.characters.of(one).deeds).array;
    }

    private const(DeedBook)[] partyOf(ulong account) const
    {
        const members = all.parties.membersOf(account);
        return booksOf(members.length ? members : [account]);
    }

    /// Whether they may ask for it with the party that they have.
    bool mayChoose(ulong account, const(AreaPlan)* plan, ubyte form) const
    {
        return isOpen(*plan.mission, form, partyOf(account));
    }

    /// Whether those who really go open it.
    bool mayGo(const ulong[] accounts, const(AreaPlan)* plan, ubyte form) const
    {
        return isOpen(*plan.mission, form, booksOf(accounts));
    }

    // ---- the end of a fight

    private static bool hasForms(const Running one)
    {
        return one.row.mission && one.row.mission.forms.length > 0;
    }

    /// An area is over. True if it was a fight in a form, with which the mission is saved too.
    /// Gives: the experience for it, which is saved with it.
    bool ended(Running one, const AreaEnd end, const Happened gives)
    {
        if (!hasForms(one))
            return false;
        if (end.parts.length && !one.isPaid)
            tell(one, end.parts.map!(part => part.account).array, one.area.outcome == Verdict.won, gives);
        one.isPaid = true;
        return true;
    }

    /// Somebody goes home before the end, or has been away for too long, and keeps what they have got so far. If it is decided already nobody waits for the
    /// end: then it is one fight for all of them, told together. True if it was a fight in a form.
    bool left(Running one, ulong account)
    {
        if (!hasForms(one))
            return false;
        if (one.area.outcome != Verdict.open)
        {
            const end = all.endOf(one);
            return ended(one, end, all.levels.happened(one, end));
        }
        tell(one, [account], false);
        return true;
    }

    private void tell(const Running one, const ulong[] accounts, bool isWon, const Happened gives = Happened.init)
    {
        const clock = &one.area.clock();
        const key = FormKey(one.row.area.mission, one.form);
        DeedRequest deed = {kind: DeedRequest.Kind.fight};
        FightPart[] parts;
        foreach (account; accounts)
            parts ~= FightPart(account, clock.phases, clock.keptBy(all.people[account].unit));
        deed.fight = Fight(one.number, FormFight(key, isWon, isWon ? clock.tookMs : 0, one.players), parts, rows.rewardsOf(key));
        foreach (ref row; deed.fight.rewards)
            if (row.gives == Gives.item)
            {
                deed.gifts ~= pieceOf(all.maker.items, row.what);
                deed.takes ~= taking(all.maker.items, ItemId(row.what));
            }
        all.characters.deed(0, deed, gives);
    }

    // ---- what they wish

    void choose(Person person, const ChooseDeeds message)
    {
        const book = all.characters.of(person.account).deeds;
        const worn = WornDeeds(message.title, message.vow, message.shadow, message.sign);
        if (worn == book.worn || !rows.mayWear(book, worn))
            return;
        DeedRequest deed = {kind: DeedRequest.Kind.wear, worn: worn};
        all.characters.deed(person.account, deed);
        person.where.area.honour(person.unit, rows.shownOf(all.characters.of(person.account).deeds));
    }

    void buy(Person person, const BuyWithMarks message)
    {
        foreach (ref ware; rows.wares)
            if (ware.id == message.ware && person.where.area.isBeside(person.unit, message.unit, ware.person))
            {
                if (all.characters.storage == Storage.away)
                    return all.presence.notify(person.account, SocialResult.cannotSave);
                DeedRequest deed = {kind: DeedRequest.Kind.buy, ware: ware, gifts: [pieceOf(all.maker.items, ware.item)]};
                all.characters.deed(person.account, deed);
            }
    }

    // ---- what they hear

    /// Once in every step, after everybody is where they are and was told so.
    void step(double now)
    {
        if (!missions.length)
            return;
        foreach (ref news; all.characters.deeds)
            hear(news);
        if (all.present.byValue.any!(person => !person.loading) && now - counted >= countsEvery)
        {
            counted = now;
            all.characters.deed(0, DeedRequest(DeedRequest.Kind.census));
        }
        if (now - looked < looksEvery)
            return;
        looked = now;
        foreach (person; all.present)
            if (!person.loading)
                look(person.account);
    }

    private void look(ulong account)
    {
        const book = all.characters.of(account).deeds;
        auto fresh = FormsKnown(rowsOf(missions, book, partyOf(account)), titlesOf(book), rows.ownedBy(book));
        if (told.get(account, nothing) != fresh)
        {
            told[account] = fresh;
            all.presence.send(account, fresh);
        }
        if (account !in knowsWins && wins.all.length)
        {
            knowsWins[account] = true;
            all.presence.send(account, wins);
        }
        foreach (ref one; waiting.get(account, null))
            all.presence.send(account, one);
        waiting.remove(account);
        if (account in beaten && !isFighting(all.people[account]))
        {
            foreach (key; beaten[account])
                foreach (ref one; records)
                    if (one.key == key && one.holder != account)        // or they have won it back
                        all.presence.notify(account, SocialResult.pieceGone, one.holderName);
            beaten.remove(account);
        }
        if (unsaved.remove(account))
            all.presence.notify(account, SocialResult.cannotSave);
        if (knowsRecords && account !in isLooked && all.characters.storage != Storage.away)
        {
            isLooked[account] = true;
            giveOwed(account, book);
        }
    }

    /// Until then they still look as if the piece were theirs, and hear nothing.
    private static bool isFighting(const Person person)
    {
        return person.where && person.where.row.kind.ends && !person.where.area.isOver;
    }

    /// Titles and pieces that came into the rows after they had won the form.
    private void giveOwed(ulong account, const DeedBook book)
    {
        DeedRequest deed = {kind: DeedRequest.Kind.owed, owed: rows.owedTo(account, book, records)};
        if (!deed.owed.length)
            return;
        foreach (ref row; deed.owed)
            if (row.gives == Gives.item)
                deed.gifts ~= pieceOf(all.maker.items, row.what);
        all.characters.deed(account, deed);
    }

    private void hear(const ref typeof(all.characters).DeedNews news)
    {
        if (news.isRefused)
        {
            if (news.account && news.asked.kind != DeedRequest.Kind.owed)      // of that they know nothing
                all.presence.notify(news.account, SocialResult.cannotSave);
            foreach (ref part; news.asked.fight.parts)
                if (part.account in all.people)
                    unsaved[part.account] = true;
            return;
        }
        if (news.asked.kind == DeedRequest.Kind.fight)
            foreach (i, ref part; news.asked.fight.parts)
                if (part.account in all.people && (news.asked.fight.how.isWon || news.answer.fought[i].gain.marks))
                    waiting[part.account] ~= messageOf(news.asked.fight, news.answer.fought[i]);
        if (news.asked.kind == DeedRequest.Kind.fight && news.asked.fight.rewards.any!((ref const row) => row.when == RewardWhen.fastest))
            foreach (ref one; news.answer.fought)
                if (one.loser in all.people)
                    beaten[one.loser] = beaten.get(one.loser, null).filter!(key => key != news.asked.fight.how.key).array ~ news.asked.fight.how.key;
        if (news.asked.kind == DeedRequest.Kind.buy && news.account in all.people)
            told[news.account] = FormsKnown.init;   // whatever came of it they are told how it stands
        if (news.asked.kind == DeedRequest.Kind.census)
            census = news.answer.census;
        if (news.asked.kind == DeedRequest.Kind.wear)
            return;
        records = news.answer.records;
        knowsRecords = true;
        auto fresh = winsNow;
        if (fresh == wins)
            return;
        wins = fresh;
        knowsWins = null;
    }

    private static FormWon messageOf(const Fight fight, const Fought fought)
    {
        const gain = fought.gain, how = fight.how;
        FormWon won = {mission: how.key.mission.value, form: how.key.form, isWon: how.isWon, tookMs: how.tookMs, marks: cast(ushort) gain.marks, forHelping: cast(ushort) gain.forHelping,
            isBest: fought.isBest, isFirst: fought.isFirst, vows: fought.vows.dup};
        foreach (ref row; fight.rewards)
        {
            const isTheirs = row.when == RewardWhen.won ? gain.isNew : row.when == RewardWhen.vow ? gain.isGolden : fought.isBest;
            if (row.gives == Gives.item ? fought.items.canFind(row.what) : isTheirs)
                won.gained ~= Deed(cast(DeedKind) row.gives, row.what);
        }
        return won;
    }

    private FirstWins winsNow() const
    {
        FirstWins now;
        foreach (mission; missions)
            foreach (ref form; mission.forms)
            {
                FirstRow row = {mission: mission.def.id.value, form: form.order};
                foreach (ref one; records)
                    if (one.key == FormKey(mission.def.id, form.order))
                    {
                        row.names = one.first.map!(name => FirstName(name)).array;
                        row.fastest = one.holderName;
                        row.fastestMs = one.holderMs;
                    }
                now.all ~= row;
            }
        foreach (ref row; rows.rewards)
            if (!now.shares.canFind!((ref const one) => one.deed == Deed(cast(DeedKind) row.gives, row.what)))
                now.shares ~= DeedShare(Deed(cast(DeedKind) row.gives, row.what), shareOf(row, census));
        return now;
    }

    // ---- coming and going

    /// The line is lost. Whoever comes back hears everything again.
    void lose(ulong account)
    {
        told.remove(account);
        knowsWins.remove(account);
        isLooked.remove(account);
    }

    /// Nobody remembers them any more.
    void forget(ulong account)
    {
        waiting.remove(account);
        unsaved.remove(account);
        beaten.remove(account);
    }
}

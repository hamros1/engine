/// Experience and levels: who has earned something when an area ends, and what they are told of it. What it comes to is decided in characters/levels.d and saved before
/// anybody hears of it. Nothing here ever reaches a rule of a fight. PLANS.md, section 70.
module engine.server.levels;

import engine.core.time : toMs;
import engine.game.rounds : matchBegan;
import engine.game.unit : UnitId;
import engine.game.world : Verdict;
import engine.protocol;
import engine.server.areamaker : Running;
import engine.server.characters : AreaEnd, Storage;
import engine.server.characters.levels;
import engine.server.levelrows;
import engine.server.stillness : Stillness;
import engine.server.travel : Person;
import engine.server.whereabouts : Whereabouts;
import std.algorithm : canFind, countUntil, sort;

package final class Levels
{
    private enum double looksEvery = 0.25;      /// seconds between two looks at how it stands with everybody, as with deeds. Ours

    private Whereabouts all;
    /// A fight that gives something, from its first step on.
    private static struct Watched
    {
        Stillness stillness;
        Taker[] began;                          /// whose seat it was then, by their units. They count also if they leave
        UnitId[] units;
    }

    /// When the records were asked how somebody has rested, and whether they come from a fight.
    private static struct Reading
    {
        double at;
        bool fought;
    }

    private enum double readsEvery = 600;       /// seconds between two readings of the same person. Never more than one person in a look. Ours

    private Watched[uint] watched;              /// by the number of the area
    private Reading[ulong] readings;            /// by account
    private Progress[ulong] told;               /// by account, only of those who are there
    private ExperienceGained[][ulong] waiting;  /// for whoever was away, as long as somebody remembers them
    private double looked = -double.infinity, now = 0;

    this(Whereabouts all)
    {
        this.all = all;
    }

    private ref const(LevelRows) rows() const
    {
        return all.maker.levels;
    }

    /// What the end of this area gives, or none. The only place that knows it for each mode.
    private ExperienceSourceDef sourceOf(const Running one) const
    {
        const area = &one.row.area;
        foreach (ref row; rows.sources)
            if (area.mission ? row.mission == area.mission && row.form == (one.row.mission.forms.length ? one.form : 0) : one.row.kind.experience && row.id == one.row.kind.experience)
                return row;
        return ExperienceSourceDef.init;
    }

    /// After each step of an area.
    void follow(const Running one)
    {
        if (!rows.rules.length || !sourceOf(one).id || one.area.isOver && one.number.area !in watched)
            return;
        auto watch = one.number.area in watched;
        if (!watch)
        {
            watched[one.number.area] = Watched.init;
            watch = one.number.area in watched;
            Person[] those;
            foreach (person; all.people)
                if (person.where is one)
                    those ~= person;
            those.sort!((a, b) => a.unit.value < b.unit.value);
            foreach (person; those)
            {
                Taker taker = {account: person.account, side: one.area.state.unit(person.unit).side};
                watch.began ~= taker;
                watch.units ~= person.unit;
            }
        }
        watch.stillness.follow(one.area.state, rows.rules[0]);
    }

    /// It is over: what everybody did whose seat it was to the end. Whoever saves the rest of this end saves this with it.
    Happened happened(const Running one, const AreaEnd end)
    {
        const source = sourceOf(one);
        Happened what;
        if (!rows.rules.length || !source.id)
            return what;
        auto watch = watched.get(one.number.area, Watched.init);
        watched.remove(one.number.area);
        const still = &watch.stillness;
        const world = one.area.state;
        ubyte passed, phases;
        if (one.row.mission)
            passed = one.area.passed(phases);
        foreach (ref part; end.parts)
            if (!watch.began.canFind!((ref const other) => other.account == part.account))
            {
                Taker later = {account: part.account, side: part.side};
                watch.began ~= later;
                const unit = all.seats.unitOf(part.account, one);
                watch.units ~= unit ? unit : all.people[part.account].unit;
            }
        foreach (i, ref taker; watch.began)
        {
            const unit = watch.units[i];
            taker.class_ = world.unit(unit).class_;
            taker.left = !end.parts.canFind!((ref const part) => part.account == taker.account) || isAway(one, taker.account);
            taker.isWon = !taker.left && (one.row.mission ? one.area.outcome == Verdict.won : end.verdicts.length > taker.side ? end.verdicts[taker.side] == Verdict.won : taker.side == end.winner);
            taker.stoodStill = still.stoodStill(unit, rows.rules[0]);
            taker.phases = passed;
            taker.ofPhases = phases;
            taker.aliveMs = still.aliveMs(unit);
        }
        const began = matchBegan(world);
        const uint tookMs = world.now > began ? cast(uint) toMs(world.now - began) : 0;
        what = Happened(one.number, source, tookMs, watch.began, rows.steps, rows.rules[0]);
        if (source.mission)
            foreach (ref row; rows.sources)
                if (row.mission == source.mission)
                    what.ofMission ~= row.id;
        return what;
    }

    /// Gone for as long as the area waits for anybody. A line that breaks near the end costs nothing.
    /// Where one may leave, that is in the seats.
    private bool isAway(const Running one, ulong account) const
    {
        const person = account in all.people;
        return person && (*person).where is one && !person.isHere && one.row.kind.waitMs && (now - person.lostAt) * 1000 >= one.row.kind.waitMs;
    }

    // ---- what they hear

    /// Once in every step, after everybody is where they are and was told so.
    void step(double now)
    {
        this.now = now;
        if (!rows.steps.length)
            return;
        foreach (ref news; all.characters.earned)
            hear(news);
        if (now - looked < looksEvery)
            return;
        looked = now;
        foreach (person; all.present)
            if (!person.loading)
                look(person.account);
        rest();
        foreach (number; watched.keys)
            if (!all.maker.running.canFind!(one => one.number.area == number))
                watched.remove(number);         // everybody has left it before its end
    }

    /// They rest while they stand in the village too. Whoever comes home from a fight is read at once, and otherwise one person at a time, whoever has waited longest.
    private void rest()
    {
        if (all.characters.storage == Storage.away)
            return;
        ulong longest;
        double since = now - readsEvery;
        foreach (person; all.present)
        {
            if (person.loading || !person.where)
                continue;
            auto one = &readings.require(person.account, Reading(now));       // they have just been loaded
            const fights = person.where.row.kind.ends;
            if (one.fought && !fights)
                read(person.account);
            else if (one.at <= since)
            {
                longest = person.account;
                since = one.at;
            }
            one.fought = fights;
        }
        if (longest)
            read(longest);
    }

    private void read(ulong account)
    {
        readings[account].at = now;
        all.characters.readLevels(account);
    }

    private LevelRow rowOf(uint experience) const
    {
        const place = placeOf(rows.steps, experience);
        return LevelRow(place.level, place.into, place.needed);
    }

    private void look(ulong account)
    {
        import engine.server.wholes : playing;
        const character = all.characters.of(account), class_ = all.playing(all.people[account]);
        foreach (ref one; waiting.get(account, null))
            all.presence.send(account, one);
        waiting.remove(account);
        const at = character.levels.countUntil!((ref const one) => one.class_ == class_);
        const own = at < 0 ? ClassLevel(class_) : character.levels[at];
        const fresh = Progress(own.class_.value, rowOf(own.experience), restAfter(rows.steps, rows.rules[0], own.experience, own.rest, own.hours));
        const old = account in told;
        if (old && *old == fresh)
            return;
        told[account] = fresh;
        all.presence.send(account, fresh);
    }

    private void hear(const ref typeof(all.characters).LevelNews news)
    {
        const earned = &news.earned;
        const isFull = !rowOf(earned.before).needed;
        if (news.taker.account !in all.people || news.taker.left || isFull || earned.after == earned.before && !earned.less)
            return;                             // there is nothing to tell
        ExperienceGained gained = {class_: news.taker.class_.value, isWon: news.taker.isWon, experience: earned.base, less: cast(Lessened) earned.less, before: rowOf(earned.before), now: rowOf(earned.after)};
        foreach (i, extra; earned.extras)
            if (extra)
                gained.more ~= MoreRow(cast(More)(i + 1), extra);
        waiting[news.taker.account] ~= gained;
    }

    // ---- coming and going

    /// The line is lost. Whoever comes back hears how it stands again.
    void lose(ulong account)
    {
        told.remove(account);
        readings.remove(account);
    }

    /// Nobody remembers them any more.
    void forget(ulong account)
    {
        waiting.remove(account);
    }
}

static assert(cast(int) Lessened.max + 1 == cast(int) Less.max && cast(int) Less.max == Less.left && cast(int) More.max == Extra.max + 1);

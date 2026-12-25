/// Experience and levels: who has earned something when an area ends, and what they are told of it. What it comes to is decided in characters/levels.d and saved before
/// anybody hears of it. Nothing here ever reaches a rule of a fight. PLANS.md, section 70.
module engine.server.levels;

import engine.core.time : Tick, toMs;
import engine.game.world : Verdict;
import engine.protocol;
import engine.server.areamaker : Running;
import engine.server.characters : AreaEnd;
import engine.server.characters.levels;
import engine.server.levelrows;
import engine.server.stillness : Stillness;
import engine.server.whereabouts : Whereabouts;
import std.algorithm : canFind, countUntil;

package final class Levels
{
    private enum double looksEvery = 0.25;      /// seconds between two looks at how it stands with everybody, as with deeds. Ours

    private Whereabouts all;
    private Stillness[uint] watched;            /// by the number of the area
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
        watched.require(one.number.area).follow(one.area.state, rows.rules[0]);
    }

    /// It is over: what everybody did whose seat it was to the end. Whoever saves the rest of this end saves this with it.
    Happened happened(const Running one, const AreaEnd end)
    {
        const source = sourceOf(one);
        Happened what;
        if (!rows.rules.length || !source.id)
            return what;
        const watch = watched.get(one.number.area, Stillness.init);
        watched.remove(one.number.area);
        const world = one.area.state;
        ubyte passed, phases;
        if (one.row.mission)
            passed = one.area.passed(phases);
        Taker[] takers;
        foreach (ref part; end.parts)
        {
            const person = all.people[part.account];
            if (!person.session && one.row.kind.waitMs && (now - person.lostAt) * 1000 >= one.row.kind.waitMs)
                continue;                       // they have left. A line that breaks near the end costs nothing
            const unit = person.unit;
            Taker taker = {account: part.account, class_: world.unit(unit).class_, side: part.side, stoodStill: watch.stoodStill(unit, rows.rules[0]), phases: passed, ofPhases: phases, aliveMs: watch.aliveMs(unit)};
            taker.isWon = end.verdicts.length > part.side ? end.verdicts[part.side] == Verdict.won : part.side == end.winner;
            takers ~= taker;
        }
        what = Happened(one.number, source, cast(uint)(toMs(world.now - Tick.init)), takers, rows.steps, rows.rules[0]);
        return what;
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
        foreach (number; watched.keys)
            if (!all.maker.running.canFind!(one => one.number.area == number))
                watched.remove(number);         // everybody has left it before its end
    }

    private LevelRow rowOf(uint experience) const
    {
        const place = placeOf(rows.steps, experience);
        return LevelRow(place.level, place.into, place.needed);
    }

    private void look(ulong account)
    {
        const character = all.characters.of(account);
        foreach (ref one; waiting.get(account, null))
            all.presence.send(account, one);
        waiting.remove(account);
        const at = character.levels.countUntil!((ref const one) => one.class_ == character.class_);
        const own = at < 0 ? ClassLevel(character.class_) : character.levels[at];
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
        if (news.taker.account !in all.people || earned.after == earned.before && !earned.less)
            return;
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
    }

    /// Nobody remembers them any more.
    void forget(ulong account)
    {
        waiting.remove(account);
    }
}

static assert(cast(int) Lessened.max == cast(int) Less.max && cast(int) More.max == Extra.max + 1);

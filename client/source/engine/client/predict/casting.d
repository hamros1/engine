/// The cast bar and global cooldown start on a ready press. Queued spells wait for the server.
module engine.client.predict.casting;

import engine.game.defs : SpellId;
import std.algorithm : clamp, max, min;

/// What a press during one's own cast does to that cast (midcast.d in game).
enum MidCast : ubyte
{
    ordinary,       /// it waits for its end
    keeps,          /// the bar runs on
    breaks,         /// the bar is gone, unless the server refuses the press
}

/// Times are the client's own, in milliseconds.
struct CastBar
{
    SpellId spell;                      /// none when there is no bar
    private MidCast during;
    private uint request;
    private bool paused;
    private double from = 0, ends = 0;
    private double filledFrom = 0;      /// how full it was at from
    private double globalFrom = 0, globalEnds = 0, globalBefore = 0;

@safe pure nothrow @nogc:

    double globalTotal() const { return max(0.0, globalEnds - globalFrom); }

    uint requestNumber() const { return request; }

    /// Only after the client's own check said yes. An instant spell has no bar, but a global cooldown.
    void press(uint request, SpellId spell, uint castMs, uint globalMs, double now)
    {
        this.request = request;
        this.spell = castMs ? spell : SpellId.init;
        from = globalFrom = now;
        ends = now + castMs;
        filledFrom = 0;
        paused = false;
        globalBefore = globalEnds;
        globalEnds = max(globalEnds, now + globalMs);
    }

    /// The server began the cast, and its launch will come this much later. What is filled stays filled.
    void started(uint request, uint castMs, double now)
    {
        if (request != this.request || !spell)
            return;
        filledFrom = filled(now);
        paused = false;
        from = now;
        ends = now + castMs;
    }

    /// The server said no, so nothing of it happened.
    void refused(uint request)
    {
        if (request != this.request)
            return;
        spell = SpellId.init;
        globalEnds = globalBefore;
    }

    /// It was launched, stopped or interrupted.
    void over()
    {
        spell = SpellId.init;
    }

    /// From 0 to 1.
    double filled(double now) const
    {
        if (!spell)
            return 0;
        if (paused)
            return filledFrom;
        return ends > from ? clamp(filledFrom + (1 - filledFrom) * (now - from) / (ends - from), 0, 1) : 1;
    }

    /// In seconds.
    float secondsLeft(double now) const
    {
        return spell && !paused ? cast(float) max(0.0, ends - now) / 1000 : 0;
    }

    /// Until the next spell with a global cooldown.
    double globalLeft(double now) const
    {
        return max(0.0, globalEnds - now);
    }
}

/// A press can still be waiting when the next one is sent. Keep each prediction
/// separate so that a refusal can uncover the cast that was already running.
struct CastPrediction
{
    // Remain addressable across split delivery of the answer and start or launch.
    private struct Submission
    {
        uint request;
        bool cancelled;
    }
    private Submission[] uncertain;
    private CastBar[] waiting;
    private CastBar confirmed;
    private uint stopping;             /// the visible cast that the player gave up, until the server says so
    private double fillPerMs = 0;      /// rate at confirmation, before any timing corrections

@safe:

    void press(uint request, SpellId spell, uint castMs, uint globalMs, double now, bool waitForStart = false,
        MidCast during = MidCast.ordinary)
    {
        CastBar bar;
        bar.press(request, spell, castMs, globalMs, now);
        bar.during = during;
        bar.paused = waitForStart;  // Keep the request number, with no progress until it starts.
        waiting ~= bar;
    }

    void submitted(uint request)
    {
        assert(request);
        uncertain ~= Submission(request);
    }

    /// The server has not answered every press.
    bool isAsking() const
    {
        return waiting.length > 0;
    }

    bool canStop() const
    {
        return shown.spell || uncertain.length;
    }

    /// What the player asks next no longer has this cast in its way: the server reads the stop first.
    bool isStopping() const
    {
        const bar = shown;
        return bar.spell && bar.request == stopping;
    }

    uint[] cancellations()
    {
        const bar = shown;
        if (bar.spell)
            stopping = bar.request;
        uint[] requests;
        foreach (ref press; uncertain)
        {
            if (bar.spell && bar.request != press.request)
                continue;
            if (!press.cancelled)
            {
                requests ~= press.request;
                press.cancelled = true;
            }
            if (bar.spell)
                return requests;
        }
        // An ordinary visible cast retains its existing cancellation behaviour.
        if (bar.spell)
            requests ~= bar.request;
        return requests;
    }

    private void resolve(uint request)
    {
        import std.algorithm : remove;

        foreach (i, ref press; uncertain)
            if (press.request == request)
            {
                uncertain = uncertain.remove(i);
                return;
            }
    }

    /// The answer precedes the start (or the launch of an instant spell).
    void answer(uint request, bool accepted)
    {
        import std.algorithm : remove;

        // The global deadline belongs to the server's timer, independently of this press.
        const until = confirmed.globalEnds;
        foreach (i, ref bar; waiting)
            if (bar.request == request)
            {
                if (accepted && !(bar.during == MidCast.keeps && confirmed.spell))
                {
                    // Only a running prediction has its own sweep origin. A queued press
                    // may share the new deadline already reported by another answer.
                    const since = confirmed.globalFrom;
                    confirmed = bar;
                    if (bar.paused || bar.globalEnds == bar.globalFrom)
                        confirmed.globalFrom = since;
                    // A cast or global cooldown can start before the server tries an older queued press.
                    // Keep the progress that was visible when this key took over.
                    if (bar.spell || bar.globalEnds > bar.globalFrom)
                        foreach (ref older; waiting[0 .. i])
                        {
                            older.filledFrom = older.filled(bar.from);
                            older.paused = true;
                        }
                }
                waiting = waiting.remove(i);
                break;
            }
        if (!accepted)
        {
            resolve(request);
            confirmed.refused(request);
        }
        confirmed.globalEnds = until;
    }

    void global(uint globalMs, double now)
    {
        if (confirmed.paused || (confirmed.globalEnds <= now && !confirmed.spell))
            confirmed.globalFrom = now;
        confirmed.globalEnds = now + globalMs;
    }

    /// Return the instant motion to undo if the server started a bar instead.
    uint started(SpellId spell, uint castMs, double now)
    {
        uint undo;
        if (confirmed.spell != spell)
        {
            if (!confirmed.spell && !confirmed.paused)
                undo = confirmed.request;
            confirmed.spell = spell;
            confirmed.from = now;
            confirmed.ends = now + castMs;
            confirmed.filledFrom = 0;
        }
        confirmed.started(confirmed.request, castMs, now);
        fillPerMs = castMs ? (1 - confirmed.filledFrom) / castMs : 0;
        return undo;
    }

    /// Several server ticks can arrive together. A newer tick can only shorten
    /// the remaining time on a confirmed timer. Pending presses still run locally.
    void limit(uint globalMs, uint castMs, double now)
    {
        confirmed.globalEnds = min(confirmed.globalEnds, now + globalMs);
        if (confirmed.spell && now + castMs < confirmed.ends)
            confirmed.started(confirmed.request, castMs, now);
    }

    void delay(uint ms, double now)
    {
        if (!confirmed.spell)
            return;
        // A burst can compress the last part of the bar into one frame or less.
        // Measure the setback at the original rate, then fill by the new deadline.
        confirmed.filledFrom = max(0.0, confirmed.filled(now) - ms * fillPerMs);
        confirmed.from = now;
        confirmed.ends = max(confirmed.ends, now) + ms;
    }

    /// Launched while the cast goes on.
    void beside(uint request)
    {
        resolve(request);
    }

    void over(bool stopped, uint request)
    {
        resolve(request);
        confirmed.over();
        if (stopped)
            confirmed.globalEnds = 0;
    }

    /// Death or a match result ends pending predictions.
    void finish()
    {
        uncertain = null;
        waiting = null;
        confirmed.over();
    }

    CastBar shown() const
    {
        CastBar bar = confirmed;
        foreach (ref pending; waiting)
        {
            if (pending.paused)
                continue;
            const until = max(bar.globalEnds, pending.globalEnds);
            const since = pending.globalEnds > bar.globalEnds ? pending.globalFrom : bar.globalFrom;
            if (pending.spell || pending.during == MidCast.breaks)
                bar = pending;
            bar.globalFrom = since;
            bar.globalEnds = until;
        }
        return bar;
    }
}

version (unittest) private bool near(double a, double b) @safe pure nothrow @nogc
{
    return a - b < 1e-9 && b - a < 1e-9;
}

@safe unittest // never back, never full before the launch can be here
{
    CastBar bar;
    bar.press(1, SpellId(2), 2000, 1500, 10_000);
    assert(near(bar.filled(10_100), 0.05) && near(bar.globalLeft(10_100), 1400));
    assert(bar.secondsLeft(10_500) == 1.5f && bar.secondsLeft(13_000) == 0);
    bar.started(1, 2000, 10_100);                       // the answer took 100 ms
    assert(near(bar.filled(10_100), 0.05));
    assert(near(bar.filled(11_100), 0.525));            // half of what was left
    assert(near(bar.filled(12_099.999), 1 - 0.95 * 0.001 / 2000) && bar.filled(12_100) == 1);
    double before = 0;
    foreach (ms; 0 .. 3000)
    {
        const full = bar.filled(10_100 + ms);
        assert(full >= before);
        before = full;
    }
    bar.over();
    assert(bar.filled(12_101) == 0);
}

@safe unittest // A cast that was given up is no longer in the way, but the next one is.
{
    CastPrediction casts;
    casts.press(1, SpellId(2), 2000, 1500, 0);
    casts.answer(1, true);
    assert(!casts.isStopping && casts.cancellations == [1] && casts.isStopping);
    casts.over(true, 1);
    assert(!casts.isStopping);
    casts.press(2, SpellId(2), 2000, 1500, 100);
    assert(!casts.isStopping);
}

@safe unittest // A spell beside a cast of 2 s leaves the bar alone, whichever answer comes first. One that breaks it hides the bar, and a refusal brings it back
{
    CastPrediction casts;
    casts.press(1, SpellId(2), 2000, 1500, 0);
    casts.press(2, SpellId(3), 0, 0, 500, false, MidCast.keeps);
    assert(casts.shown.spell == SpellId(2) && near(casts.shown.filled(500), 0.25));
    casts.answer(1, true);
    casts.started(SpellId(2), 1500, 500);
    casts.global(1000, 500);
    casts.answer(2, true);
    casts.beside(2);
    assert(casts.shown.spell == SpellId(2) && near(casts.shown.filled(1000), 0.5) && near(casts.shown.globalLeft(1000), 500));

    casts.press(3, SpellId(3), 0, 0, 1000, false, MidCast.breaks);
    assert(!casts.shown.spell && near(casts.shown.globalLeft(1000), 500));
    casts.answer(3, false);
    assert(casts.shown.spell == SpellId(2) && near(casts.shown.filled(1500), 0.75));
    casts.press(4, SpellId(3), 0, 0, 1500, false, MidCast.breaks);
    casts.over(true, 0);
    casts.answer(4, true);
    casts.over(false, 4);
    assert(!casts.shown.spell && !casts.canStop);
}

@safe unittest // a refusal takes back only what that press began
{
    CastBar bar;
    bar.press(1, SpellId(3), 0, 1500, 0);
    bar.press(2, SpellId(2), 2000, 1500, 1500);
    bar.refused(1);
    assert(near(bar.filled(2500), 0.5) && near(bar.globalLeft(2500), 500));
    bar.refused(2);
    assert(!bar.spell && bar.globalLeft(1500) == 0);
}

/// A connection that delays, shuffles and loses packets, always in the same way for the same seed.
module engine.apps.rehearse.line;

import engine.core.random : Random;
import std.algorithm : filter, isSorted, max, sort;
import std.array : array;

/// Both directions together.
struct Quality
{
    string name;
    double pingMs = 0;
    double jitterMs = 0;    /// each packet is up to this much later
    double loss = 0;        /// in percent, each packet by itself
    bool inOrder;           /// as TCP: what is lost is sent again, and everything behind it waits
}

struct Line(T)
{
    private struct Packet
    {
        T content;
        double arrives;
        ulong number;
    }

    private Quality quality;
    private Random random;
    private Packet[] travelling;
    private ulong sent;
    private double lastSlot = 0, latest = 0;

@safe:

    this(Quality quality, ulong seed, ulong stream)
    {
        this.quality = quality;
        random = Random(seed, stream);
    }

    void send(T content, double nowMs)
    {
        double arrives;
        if (!schedule(nowMs, arrives))
            return;
        if (quality.inOrder)
            arrives = latest = max(arrives, latest);
        travelling ~= Packet(content, arrives, sent++);
    }

    /// Keep the same loss draws and retry interval for the next slot.
    /// No packet occupies the ordered line in this slot.
    void idle(double nowMs)
    {
        double unused;
        schedule(nowMs, unused);
    }

    private bool schedule(double nowMs, out double arrives)
    {
        bool lost = random.percent(quality.loss);
        arrives = nowMs + quality.pingMs / 2 + random.below(1001) / 1000.0 * quality.jitterMs;
        const interval = nowMs - lastSlot;
        lastSlot = nowMs;
        if (quality.inOrder)
        {
            // The sender learns of a loss when three later packets were confirmed. If the second try is lost too, it waits for a timer.
            for (double wait = 3 * interval + quality.pingMs; lost; wait = max(200.0, 2 * wait))
            {
                arrives += wait;
                lost = random.percent(quality.loss);
            }
        }
        return !lost;
    }

    /// In the order of arrival.
    T[] receive(double nowMs)
    {
        auto here = travelling.filter!(p => p.arrives <= nowMs).array;
        travelling = travelling.filter!(p => p.arrives > nowMs).array;
        here.sort!((a, b) => a.arrives < b.arrives || a.arrives == b.arrives && a.number < b.number);
        T[] contents;
        foreach (packet; here)
            contents ~= packet.content;
        return contents;
    }
}

@safe unittest
{
    auto line = Line!int(Quality("", 100, 0, 0), 1, 1);
    line.send(7, 0);
    line.send(8, 10);
    assert(line.receive(49) == [] && line.receive(55) == [7] && line.receive(60) == [8] && line.receive(1000) == []);

    auto poor = Line!int(Quality("", 100, 50, 10), 1, 1);
    foreach (i; 0 .. 10_000)
        poor.send(i, 0);
    assert(poor.receive(49.9) == []);
    const all = poor.receive(100.1);
    assert(all.length > 8800 && all.length < 9200 && !all.isSorted);

    auto ordered = Line!int(Quality("", 100, 50, 10, true), 1, 1);
    foreach (i; 0 .. 10_000)
        ordered.send(i, i * 50);
    const whole = ordered.receive(1e9);
    assert(whole.length == 10_000 && whole.isSorted);
}

@safe unittest // The empty slot at 13704 lost three times. Only real packets may block later ones.
{
    auto quality = Quality("awful", 300, 150, 15, true);
    auto original = Line!int(quality, 1, 5);
    auto actual = Line!int(quality, 1, 5);
    foreach (tick; 1 .. 13780)
    {
        if (tick % 3)
            continue;
        const ms = tick * 1000.0 / 60;
        original.send(tick, ms);
        if (tick == 13746 || tick == 13779)
            actual.send(tick, ms);
        else
            actual.idle(ms);
    }
    // Tick 13746 arrives at 229100 + 150.6. Tick 13779 loses once and waits
    // 3 × 50 + 300 ms, so it arrives at 229650 + 178.5 + 450.
    assert(!actual.receive(229250).length && actual.receive(229251) == [13746]);
    assert(!actual.receive(230278).length && actual.receive(230279) == [13779]);
    assert(!actual.receive(1e9).length);
    assert(original.receive(231822)[$ - 1] == 13701);
    auto blocked = original.receive(231823);
    assert(blocked[0] == 13704 && blocked[$ - 1] == 13779);
}

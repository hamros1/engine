/// The caster's Lunge during its own cast as the player sees it, before the answer and after it. Beam is 117 steps, so the bar gains 1 / 117 in each.
module engine.apps.studio.test.midcastonline;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.repeated : Bodies;
import engine.client.view.fighter : Side;
import engine.core.input : Key;
import engine.core.time : Ticks;
import engine.game.defs : ClassId, Power, SpellId;
import engine.game.unit : powerUnit, Stored, Unit, UnitId;
import engine.game.world : World;
import engine.net : LinkSimulation;
import std.conv : text;
import std.math : abs, PI, remainder;

private enum melee = ClassId(3), caster = ClassId(4);
private enum lunge = SpellId(69), beam = SpellId(59), core = SpellId(72);
private enum firstStep = 0.983539f;     // yards of 15 in 27 steps

/// No delay, 50 and 100 ms there and back again, and lost packets with 100.
private immutable LinkSimulation[] lines = [LinkSimulation(0, 0, 0, 0), LinkSimulation(25, 0, 0, 100), LinkSimulation(50, 0, 0, 100), LinkSimulation(50, 5, 5, 100)];

private struct Match
{
    Pair pair;
    World server;
    UnitId you;             /// on the server

    this(Side[] sides, LinkSimulation line, float gap = 10)
    {
        pair = new Pair(line.delayMs > 0, caster, melee, gap, "free", sides, 2, false, float.nan, -5, line: line);
        auto link = pair.connections[0];
        server = cast(World) pair.matches.stateOf(link.client.welcome.session);
        you = UnitId(link.client.world.area.you);
        tap(Key.tab);
        pair.run(20);
    }

    void tap(Key key)
    {
        pair.key(0, key);
        pair.key(0, key, false);
    }

    ref Unit unit() { return server.unit(you); }
    float x() { return pair.connections[0].client.world.own.state.body_.position.x; }
    SpellId bar() { return pair.connections[0].client.world.casts.shown.spell; }
    double filled() { return pair.connections[0].client.world.casts.shown.filled(pair.connections[0].client.nowMs); }

    /// Milliseconds into the clip on the upper body. It must not begin again.
    float charging() { return pair.windows[0].visuals.animation(pair.connections[0].view.own).intoAction; }
}

unittest // Beam early and late: the jump begins on the step after the press, and the bar and the hands never notice. It lands once, from the new place
{
    auto bodies = Bodies.load();
    foreach (n, line; lines)
        foreach (pressed; [30, 100])
        {
            const context = text(n, " ", pressed);
            auto match = Match(bodies.sides, line), plain = Match(bodies.sides, line);     // the same cast without a leap
            const x = match.x, health = match.server.units[match.you.value == 1 ? 1 : 0].health;
            match.tap(Key.digit3);
            match.pair.run(pressed);
            plain.tap(Key.digit3);
            plain.pair.run(pressed + 1);
            assert(match.bar == beam && match.x == x, context);
            double filled = match.filled;
            match.tap(Key.digit7);
            assert(match.bar == beam && match.filled == filled, context);
            match.pair.run(1);
            assert(abs(abs(match.x - x) - firstStep) < 0.001f, context);     // whoever comes first stands on the left
            uint steps;
            while (match.bar)
            {
                const now = match.filled;
                assert(now >= filled && now - filled < 2.5 / 117, text(context, " ", steps, " ", now, " ", filled));
                filled = now;
                assert(!plain.bar || abs(match.charging - plain.charging) < 0.01f, text(context, " ", steps, " ", plain.charging, " ", match.charging));
                match.pair.run(1);
                plain.pair.run(1);
                assert(++steps < 150, context);
            }
            assert(filled > 0.97, text(context, " ", filled));
            match.pair.run(60);
            assert(abs(abs(match.x - x) - 15) < 0.001f && abs(match.unit.body_.position.x - match.x) < 0.001f, context);
            assert(match.server.units[match.you.value == 1 ? 1 : 0].health < health && !match.unit.isCasting, context);
        }
}

unittest // With the back to the enemy, turned by A at 180 degrees a second: Beam is refused, Lunge springs at once and away from them, and both sides agree
{
    auto bodies = Bodies.load();
    foreach (n, line; lines)
    {
        const context = text(n);
        auto match = Match(bodies.sides, line);
        match.pair.key(0, Key.a);
        match.pair.run(60);
        match.pair.key(0, Key.a, false);
        match.pair.run(20);
        const x = match.x, he = match.server.units[match.you.value == 1 ? 1 : 0].body_.position.x, facing = match.unit.body_.facing;
        assert(abs(abs(remainder(facing - (he > x ? 0 : PI), 2 * PI)) - PI) < 0.1, text(context, " ", facing));
        match.tap(Key.digit3);
        match.pair.run(20);
        assert(!match.bar && !match.unit.isCasting, context);
        match.tap(Key.digit7);
        match.pair.run(1);
        assert(abs((match.x - x) * (he > x ? -1 : 1) - firstStep) < 0.001f, text(context, " ", match.x - x));
        match.pair.run(60);
        assert(abs((match.x - x) * (he > x ? -1 : 1) - 15) < 0.001f && abs(match.unit.body_.position.x - match.x) < 0.001f, context);
        assert(abs(remainder(match.unit.body_.facing - facing, 2 * PI)) < 0.001f, context);
    }
}

unittest // The server refuses: the leap was used up a moment ago, and only it knows. The body goes back and the cast lands as if nothing had been
{
    auto bodies = Bodies.load();
    foreach (n, line; lines)
    {
        const context = text(n);
        auto match = Match(bodies.sides, line);
        const x = match.x;
        match.tap(Key.digit3);
        match.pair.run(30);
        match.unit.uses[lunge] = Stored(0, match.server.now + Ticks(900));
        double filled = match.filled;
        match.tap(Key.digit7);
        while (match.bar)
        {
            match.pair.run(1);
            assert(!match.bar || match.filled >= filled, context);
            filled = match.bar ? match.filled : filled;
        }
        match.pair.run(30);
        assert(filled > 0.97 && abs(match.x - x) < 0.001f && match.unit.body_.position.x == match.x, text(context, " ", filled, " ", match.x - x));
    }
}

unittest // Open Core. Across the beginning of the line the bar stands still for a moment and does not go back, or by the 100 ms at most that a lost packet takes: 100 / 3104 = 0.032. Once the line lies the cast is gone with the press, and comes back only if the server says no
{
    auto bodies = Bodies.load();
    foreach (n, line; lines)
        foreach (how; ["across", "inside", "refused"])
        {
            const context = text(n, " ", how);
            auto match = Match(bodies.sides, line);
            const x = match.x;
            match.unit.powers[Power.strain].parts = 100 * powerUnit;
            match.pair.run(20);
            match.tap(Key.digit8);
            match.pair.run(how == "across" ? 110 : 160);
            assert(match.bar == core, context);
            if (how == "refused")
                match.unit.uses[lunge] = Stored(0, match.server.now + Ticks(900));
            double filled = match.filled;
            match.tap(Key.digit7);
            if (how == "across")
            {
                while (match.bar)
                {
                    match.pair.run(1);
                    assert(!match.bar || match.filled >= filled - (n == 3 ? 0.04 : 0.001), text(context, " ", filled, " ", match.filled));
                    filled = match.bar ? match.filled : filled;
                }
                assert(filled > 0.95, text(context, " ", filled));
                match.pair.run(30);
                assert(match.unit.powers[Power.strain].whole < 100, context);
                continue;
            }
            assert(!match.bar && match.pair.connections[0].view.world.zones.length == 1, context);
            match.pair.run(1);
            assert(abs(abs(match.x - x) - firstStep) < 0.001f || how == "refused", context);
            match.pair.run(14);
            if (how == "refused")
                assert(match.bar == core && match.filled > filled, context);
            else
                assert(!match.bar && !match.pair.connections[0].view.world.zones.length, context);
            match.pair.run(60);
            assert(!match.bar && !match.unit.isCasting, context);
            assert((match.unit.powers[Power.strain].whole >= 100) == (how == "inside"), context);
            assert(abs(abs(match.x - x) - (how == "inside" ? 15 : 0)) < 0.001f, text(context, " ", match.x - x));
        }
}

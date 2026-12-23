/// The boss that learns, played by the computer from its rows, against people who are played by the computer too.
module engine.apps.studio.test.encounter;

import engine.apps.studio.minds : mindOf;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.creature : around;
import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.assets.content : Content;
import engine.core.math : length, Vec3;
import engine.core.random : Random;
import engine.core.time : ticksPerSecond;
import engine.game.auras : hasAura;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.partner : Partner;
import engine.game.space : isClear;
import engine.game.step;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any;
import std.conv : text;
import std.math : abs;
import std.sumtype : match;

private enum narai = ClassId(13);
private enum player = UnitId(1), boss = UnitId(2);
private enum change = SpellId(329), bare = SpellId(330), rage = SpellId(331);

private bool has(const World w, SpellId spell)
{
    return w.unit(boss).auras.any!(aura => aura.spell == spell);
}

/// How a fight went.
package struct Bout
{
    bool won;
    float seconds = 0;
    int left;               /// percent of health that the winner has
    int hits, casts;        /// how often the boss struck, and how many attacks it began
    int[SpellId] by;        /// the blows of the boss, by what struck
    int openings;           /// how often its ring was broken
}

/// ReactMs 0 leaves the reaction of the rows.
package Bout bout(ClassId who, ulong seed, ushort reactMs = 0)
{
    auto rows = Content.named("../..", "free").load!LookTables;
    if (reactMs)
        foreach (ref row; rows.practice)
            row.reactMs = reactMs;
    auto w = duel(who, seed + 1, narai);
    w.unit(player).body_.position = Vec3(-10, -3, 0);
    w.unit(boss).body_.position = Vec3(8, -3, 0);
    auto one = Partner(true, mindOf(rows, who, w.rules, Random(seed * 2 + 1))), two = Partner(true, mindOf(rows, narai, w.rules, Random(seed)));
    Bout result;
    int steps;
    while (w.unit(player).alive && w.unit(boss).alive)
    {
        step(w, one.think(w, player, boss).dup ~ two.think(w, boss, player).dup);
        foreach (ref event; w.events)
            event.match!(
                (const Damaged d) { if (d.source == boss && d.amount + d.absorbed > 0) { result.hits++; result.by[d.spell]++; } },
                (const CastLaunched go) { result.casts += go.caster == boss; },
                (const AuraApplied on) { result.openings += on.target == boss && (on.spell == SpellId(302) || on.spell == SpellId(303)); },
                (const _) {});
        assert(++steps < 60 * 900, "nobody wins");
    }
    result.won = w.unit(player).alive;
    result.seconds = steps / float(ticksPerSecond);
    const winner = w.unit(result.won ? player : boss);
    result.left = cast(int)(winner.health * 100L / cast(long) winner.stat(Stat.maxHealth));
    return result;
}

unittest // Whoever steps out of what it lays down wins, and whoever comes far too late does not. The table with all numbers is in PLANS.md, section 15.
{
    enum watching = 0, ignoring = 2000;       // ms until it sees the ground. 0: the 300 of its row
    foreach (who; [ClassId(3), ClassId(5)])
    {
        int won;
        foreach (seed; 0 .. 5)
            won += bout(who, seed, watching).won;
        assert(won >= 4, text(who, " wins ", won, " of 5"));
        foreach (seed; 0 .. 3)
        {
            const lost = bout(who, seed, ignoring);
            assert(!lost.won && lost.seconds < 90 && lost.left > 40, text(who, lost));
        }
    }
}

/// Runs round it at 5.5 yards for ever, with automatic swings and perhaps one ability. How many seconds until one of them is dead.
private float circled(ClassId who, uint spell, out bool won)
{
    const rows = Content.named("../..", "free").load!LookTables;
    auto w = duel(who, 1, narai);
    w.unit(player).body_.position = Vec3(-5.5f, -3, 0);
    auto partner = Partner(true, mindOf(rows, narai, w.rules, Random(1)));
    int steps, side = 1, still;
    while (w.unit(player).alive && w.unit(boss).alive)
    {
        const before = w.unit(player).body_.position;
        auto now = partner.think(w, boss, player).dup ~ around(w, player, boss, 5.5f, side);
        if (steps % 30 == 0)
            now ~= order(player, StartAttack(boss));
        if (spell && steps % 6 == 0)
            now ~= use(player, spell);
        step(w, now);
        still = length(w.unit(player).body_.position - before) < 0.02f ? still + 1 : 0;
        if (still == 5)
            side = -side;       // a wall
        assert(++steps < 60 * 900, "nobody wins");
    }
    won = w.unit(player).alive;
    return steps / float(ticksPerSecond);
}

unittest // Whoever only runs round it loses, long before it rages: 16 times 30,000 are all their health, and Long Arms comes every 7 s, or later while its ring is broken.
{
    foreach (who; [ClassId(3), ClassId(5)])
        foreach (spell; [0, who == ClassId(3) ? 53 : 94])
        {
            bool won;
            const seconds = circled(who, spell, won);
            assert(!won && seconds < 240, text(who, " ", spell, ": ", won, " after ", seconds));
        }
}

unittest // Nobody is safe behind a pillar, in neither phase.
{
    const rows = Content.named("../..", "free").load!LookTables;
    foreach (second; [false, true])
        foreach (hides; [Vec3(-9, -6, 0), Vec3(-8.25f, -8.25f, 0)])
        {
            auto w = duel(ClassId(3), 1, narai);
            w.unit(player).body_.position = hides;
            w.unit(boss).body_.position = Vec3(8, -3, 0);
            if (second)
                w.unit(boss).health = 900_000;
            auto partner = Partner(true, mindOf(rows, narai, w.rules, Random(1)));
            foreach (_; 0 .. 60 * 25)
                step(w, partner.think(w, boss, player));
            assert(isClear(w, w.unit(player), w.unit(boss)) && w.unit(player).health <= 480_000 - 60_000, text(second, hides, w.unit(player).health, w.unit(boss).body_.position));
        }
}

unittest // Its full ring is broken in the very step in which it wants to change: it changes when the 2.5 s are over, and still only once.
{
    const rows = Content.named("../..", "free").load!LookTables;
    auto w = duel(ClassId(3), 1, narai);
    foreach (_; 0 .. 4)
    {
        trigger(w, w.unit(player), SpellId(53), boss);
        play(w, 45);
    }
    auto partner = Partner(true, mindOf(rows, narai, w.rules, Random(1)));
    w.unit(boss).health = 900_000;
    auto wants = partner.think(w, boss, player).dup;
    assert(wants.any!(one => one.action.match!((const UseSpell use) => use.spell == change, (const _) => false)));
    trigger(w, w.unit(player), SpellId(237), boss);
    step(w, wants);
    assert(!has(w, change) && hasAura(w, w.unit(boss), AuraKind.stun));
    int waited, changes;
    foreach (_; 0 .. 600)
    {
        waited += !has(w, change) && !changes;
        step(w, partner.think(w, boss, player));
        foreach (ref event; w.events)
            event.match!((const CastLaunched go) { changes += go.spell == change; }, (const _) {});
    }
    assert(changes == 1 && has(w, bare) && abs(waited - 150) <= 3, text(changes, " after ", waited));
}

unittest // After 5 minutes it rages, once and in any phase: twice the damage, and 40 of 100 more speed. After a new start it begins to count again.
{
    const rows = Content.named("../..", "free").load!LookTables;
    auto partner = Partner(true, mindOf(rows, narai, duel(ClassId(3), 1, narai).rules, Random(1)));
    foreach (_; 0 .. 2)
    {
        auto w = duel(ClassId(3), 1, narai);
        w.unit(player).body_.position = Vec3(-4, -3, 0);
        partner.reset();
        int rages, last;
        void run(int steps)
        {
            foreach (i; 0 .. steps)
            {
                w.unit(player).health = 450_000;
                step(w, partner.think(w, boss, player));
                foreach (ref event; w.events)
                    event.match!((const CastLaunched go) { rages += go.spell == rage; },
                        (const Damaged d) { if (d.spell == SpellId(320)) last = d.amount; }, (const _) {});
            }
        }
        const before = w.unit(boss).stat(Stat.runBonus);
        run(17_990);
        assert(!rages && last == 30_000);
        last = 0;
        run(1200);
        assert(rages == 1 && last == 60_000 && w.unit(boss).stat(Stat.runBonus) == before + 40, text(rages, " ", last));
    }
}

unittest // At half of its health it changes once: for 3 s nobody can hurt it, and then it is faster, also when it is healed.
{
    const rows = Content.named("../..", "free").load!LookTables;
    auto w = duel(ClassId(3), 1, narai);
    w.unit(player).body_.position = Vec3(-20, -3, 0);
    auto partner = Partner(true, mindOf(rows, narai, w.rules, Random(1)));
    int changes;
    void run(int steps)
    {
        foreach (_; 0 .. steps)
        {
            w.unit(player).health = 450_000;
            step(w, partner.think(w, boss, player));
            foreach (ref event; w.events)
                event.match!((const CastLaunched go) { changes += go.spell == change; }, (const _) {});
        }
    }
    const before = w.unit(boss).stat(Stat.runBonus);
    w.unit(boss).health = 900_001;
    run(200);
    assert(!changes && !has(w, bare));
    w.unit(boss).health = 900_000;
    int waited;
    while (!has(w, change))
    {
        run(1);
        assert(++waited < 10);
    }
    assert(changes == 1 && hasAura(w, w.unit(boss), AuraKind.schoolImmunity));
    run(178);
    assert(has(w, change) && !has(w, bare));
    run(3);
    assert(!has(w, change) && has(w, bare) && w.unit(boss).stat(Stat.runBonus) == before + 25);
    w.unit(boss).health = 1_800_000;
    run(600);
    assert(changes == 1 && has(w, bare));
}

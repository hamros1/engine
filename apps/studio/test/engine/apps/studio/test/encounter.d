/// The boss that learns, played by the computer from its rows, against people who are played by the computer too.
module engine.apps.studio.test.encounter;

import engine.apps.studio.minds : mindOf;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.livingweapon : duel;
import engine.assets.content : Content;
import engine.core.math : Vec3;
import engine.core.random : Random;
import engine.core.time : ticksPerSecond;
import engine.game.auras : hasAura;
import engine.game.defs;
import engine.game.events;
import engine.game.partner : Partner;
import engine.game.step;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any;
import std.conv : text;
import std.sumtype : match;

private enum narai = ClassId(13);
private enum player = UnitId(1), boss = UnitId(2);
private enum change = SpellId(329), bare = SpellId(330);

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

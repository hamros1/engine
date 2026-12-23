/// The five stats, blows without luck, and earned critical hits, on the real rows. Worked out by hand.
module engine.apps.studio.test.even;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.rows : oneFight;
import engine.assets.content : Content;
import engine.core.flags : Flags;
import engine.core.math : Vec3;
import engine.core.time : Ticks;
import engine.game.cast_ : timesOf;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.powers : gain;
import engine.game.rules : Rules;
import engine.game.space : limitsOf;
import engine.game.control : Button, MoveInput;
import engine.game.step : step, StopAttack, UseSpell;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : max, min;
import std.conv : text;
import std.math : isClose, PI;
import std.sumtype : match;

private enum one = UnitId(1), two = UnitId(2);

unittest // Every spec of ours: health, damage, running, attacking, casting and how long it is held. 5 is ordinary.
{
    static struct Row { uint class_, health; int force, run, attack, cast_, spirit; }
    foreach (row; [Row(3, 480_000, 4, 2, 3, -6, -6), Row(4, 450_000, 4, -2, -3, 3, -6), Row(6, 480_000, -4, -2, -3, 3, 0),
        Row(5, 450_000, 4, 6, 9, -6, -12), Row(7, 420_000, 0, 2, 3, 3, -6), Row(8, 480_000, 4, 0, 0, -6, 0),
        Row(9, 420_000, 4, -2, -3, 0, 6), Row(11, 450_000, -4, -2, -3, 3, 6), Row(10, 390_000, 8, -4, -6, 6, 0),
        Row(12, 450_000, -4, -2, -3, 6, 0)])
    {
        auto w = duel(ClassId(row.class_));
        const unit = w.unit(one);
        const context = text(row.class_);
        assert(unit.health == row.health && isClose(unit.stat(Stat.maxHealth), row.health), context);
        assert(unit.stat(Stat.forceBonus) == row.force && unit.stat(Stat.runBonus) == row.run && unit.stat(Stat.powerBonus) == row.spirit, context);
        assert(unit.stat(Stat.blowHaste) == row.attack && unit.stat(Stat.meleeSpeed) == 100 + row.attack, context);
        assert(unit.stat(Stat.castHaste) == row.cast_ && unit.stat(Stat.holdResist) == row.cast_, context);
        assert(isClose(limitsOf(w, unit).forward, 1 + row.run / 100.0, 1e-6), context);
    }
}

unittest // With the real spread a Slash of 9,360 is 8,892 to 9,828, never critical, never missed, and not always the same.
{
    const content = Content.named("../..", "free");
    const rules = new Rules(oneFight(content.load!Tables));
    auto collision = buildCollision(content.at.load!MapTables);
    int least = int.max, most;
    foreach (seed; 1 .. 200)
    {
        auto w = new World(rules, collision, rules.tables.matchModes[0].id, seed);
        w.spawn(ClassId(3), 80, 0, Body(Vec3(-3, -3, 0), 0));
        w.spawn(ClassId(4), 80, 1, Body(Vec3(0, -3, 0), PI));
        const hits = play(w, 1, use(one, 53), order(one, StopAttack()));
        assert(hits.length == 1 && hits[0].outcome == Outcome.hit, text(seed));
        least = min(least, hits[0].amount);
        most = max(most, hits[0].amount);
    }
    assert(least >= 8892 && least < 8960 && most <= 9828 && most > 9760, text(least, " ", most));
}

unittest // On somebody stunned or thrown a Slash of 9,360 deals no more, an Impale without Growths of 26,000 twice as much, and the caster's Beam of 62,400 twice as much too.
// Not on somebody rooted, slowed or leaping by themselves.
{
    foreach (i, spell; [SpellId(53), SpellId(55), SpellId(59)])
    foreach (mode; ["stun", "root", "thrown", "dash", "nothing"])
    {
        auto w = duel(ClassId(3));
        if (mode == "stun")
            trigger(w, w.unit(one), SpellId(61), two);
        if (mode == "root")
            trigger(w, w.unit(one), SpellId(78), two);
        if (mode == "thrown")
            trigger(w, w.unit(one), SpellId(55), two);          // Impale
        if (mode != "dash")
            play(w, 1);
        if (mode == "dash")
            step(w, [order(two, UseSpell(SpellId(70), UnitId.init, 1, 0, MoveInput(0, Flags!Button(Button.left), 0)))]);
        const open = mode == "stun" || mode == "thrown";
        w.unit(one).body_.position = w.unit(two).body_.position + Vec3(-2, 0, 0);
        assert((w.unit(two).body_.travel.remaining > 0) == (mode == "thrown" || mode == "dash"), mode);
        w.unit(one).powers[Power.growths] = PowerPool.init;
        trigger(w, w.unit(one), spell, two);
        const landed = eventsOf!Damaged(w);
        assert(landed.length && landed[$ - 1].spell == spell && landed[$ - 1].amount == [9360, 26_000, 62_400][i] * (open ? [1, 2, 2][i] : 1), text(mode, landed));
    }
}

unittest // A stun of 2.5 seconds: 159 steps with a Control of 3, 145 with 6 and 141 with 7. A bleed is no hold and keeps its nine seconds.
{
    foreach (i, class_; [ClassId(3), ClassId(4), ClassId(10)])
    {
        auto w = duel(ClassId(4), 1, class_);
        trigger(w, w.unit(one), SpellId(61), two);
        assert(w.unit(two).auras[$ - 1].length == Ticks([159, 145, 141][i]), text(w.unit(two).auras[$ - 1].length));
        trigger(w, w.unit(one), SpellId(54), two);
        assert(w.unit(two).auras[$ - 1].length == Ticks(540));
    }
}

unittest // Spirit: what is earned comes faster, 53 instead of 50 Malice and 47 instead of 50 Strain. Heat is not earned, so Spirit only cools it.
{
    auto w = duel(ClassId(9), 1, ClassId(3));
    gain(w, w.unit(one), Power.spite, 50);
    assert(w.unit(one).powers[Power.spite].whole == 53);
    w.unit(two).powers[Power.strain] = PowerPool.init;
    gain(w, w.unit(two), Power.strain, 50);
    assert(w.unit(two).powers[Power.strain].whole == 47);
    w = duel(ClassId(5));
    gain(w, w.unit(one), Power.heat, 50);
    assert(w.unit(one).powers[Power.heat].whole == 50);
    play(w, 300);
    assert(w.unit(one).powers[Power.heat].whole == 45, text(w.unit(one).powers[Power.heat].whole));    // four seconds of rest, then one at 4.4
}

unittest // Speed shortens only the wait after a blow, and Control only the time of a cast.
{
    auto w = duel(ClassId(3));
    const slash = timesOf(w, w.unit(one), w.rules.spell(SpellId(53))), impale = timesOf(w, w.unit(one), w.rules.spell(SpellId(55)));
    assert(slash.globalMs == 970 && impale.castMs == 1590, text(slash, impale));
    w = duel(ClassId(4));
    const beam = timesOf(w, w.unit(one), w.rules.spell(SpellId(59)));
    assert(beam.globalMs == 1200 && beam.castMs == 1940, text(beam));
}

private E[] eventsOf(E)(World world)
{
    E[] result;
    foreach (ref event; world.events)
        event.match!((const E e) { result ~= e; }, (const _) {});
    return result;
}

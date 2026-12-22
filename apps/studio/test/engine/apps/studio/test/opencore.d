/// The caster's ultimate on the real rows.
module engine.apps.studio.test.opencore;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.core.math : Vec3;
import engine.core.time : Tick, Ticks;
import engine.game.cast_ : whyNot;
import engine.game.defs;
import engine.game.events : CastFailure;
import engine.game.step : Move, StopAttack;
import engine.game.unit;
import engine.game.world : World;
import std.conv : text;

private enum melee = ClassId(3), caster = ClassId(4);
private enum first = UnitId(1), other = UnitId(2);
private enum core = SpellId(72);
private enum steps = 194; // 4 s / 1.24 = 3.226 s = 193.6 steps, rounded up. The cast starts within the first and ends in the next

private World charged(int strain = 100)
{
    auto world = duel(caster, 1, melee);
    world.unit(first).powers[Power.strain].parts = strain * powerUnit;
    return world;
}

unittest // 99 is not enough. A full pool is spent on firing, not on starting.
{
    auto world = charged(99);
    assert(whyNot(world, world.unit(first), core, other, false) == CastFailure.notEnoughPower);
    world = charged;
    const growths = world.unit(first).powers[Power.growths].whole;
    auto hits = play(world, steps, use(first, 72));
    assert(!hits.length && world.unit(first).isCasting);
    assert(world.unit(first).powers[Power.strain].whole == 100);
    hits = play(world, 1);
    assert(!world.unit(first).isCasting && hits.length == 1 && hits[0].spell == core);
    assert(world.unit(first).powers[Power.growths].whole >= growths);
    // 2,380 to 3,020 + 2.3 x 2,984 spell power, and half as much again on a critical hit.
    const usual = hits[0].amount >= 9243 && hits[0].amount <= 9883;
    const critical = hits[0].amount >= 13_864 && hits[0].amount <= 14_825;
    assert(usual || critical, text(hits[0].amount));
    // The pool starts again with what the hit itself earned, one point for each percent.
    assert(world.unit(first).powers[Power.strain].whole == hits[0].amount * 100L / 29_434);
    // Ten yards at half a yard a step, starting on the next one.
    const from = world.unit(other).body_.position.x;
    assert(world.unit(other).body_.travel.forced && world.unit(other).body_.travel.remaining == 20);
    play(world, 20);
    assert(world.unit(other).body_.position.x - from > 9.999f && world.unit(other).body_.position.x - from < 10.001f);
}

unittest // Interrupted, walked out of or without sight at the end: the Strain stays.
{
    foreach (how; ["lash", "move", "pillar"])
    {
        auto world = charged;
        play(world, how == "pillar" ? 80 : 120, use(first, 72));     // of 193. In the second half a pillar no longer helps
        assert(world.unit(first).isCasting);
        if (how == "lash")
            play(world, 1, use(other, 57), order(other, StopAttack()));
        else if (how == "move")
            play(world, 1, order(first, Move(Vec3(0, 1, 0), 0)));
        else
        {
            world.unit(other).body_.position = Vec3(12, 6, 0);
            world.unit(first).body_.position = Vec3(0, 6, 0);
            play(world, 60);        // the line must be drawn 60 steps before the end, and there is nobody to see
        }
        assert(!world.unit(first).isCasting, how);
        assert(world.unit(first).powers[Power.strain].whole >= 100, how);
        assert((world.unit(first).lockedUntil[School.arcane] > world.now) == (how == "lash"), how);
    }
}

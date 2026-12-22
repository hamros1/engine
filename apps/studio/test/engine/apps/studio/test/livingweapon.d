/// Worked examples using the same combined tables as Studio and the gate.
module engine.apps.studio.test.livingweapon;

import engine.apps.studio.tables : barOf, LookTables;
import engine.apps.studio.test.rows : even, hardenFull;
import engine.assets.content : Content;
import engine.core.math : Vec3;
import engine.core.time : Ticks;
import engine.game.auras : hasAura;
import engine.game.cast_ : whyNot, whyUnusable;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.powers : costOf;
import engine.game.rules : Rules;
import engine.game.space : limitsOf;
import engine.game.step;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : find;
import std.conv : text;
import std.math : isClose, PI;
import std.sumtype : match;

private enum melee = ClassId(3), caster = ClassId(4);
private enum first = UnitId(1), other = UnitId(2);

package World duel(ClassId attacker, ulong seed = 1, ClassId target = caster, bool misses = false)
{
    const content = Content.named("../..", "free");
    const rules = new Rules(even(content.load!Tables, misses));
    auto world = new World(rules, buildCollision(content.load!MapTables), rules.tables.matchModes[0].id, seed);
    world.spawn(attacker, 80, 0, Body(Vec3(-3, -3, 0), 0));
    world.spawn(target, 80, 1, Body(Vec3(0, -3, 0), PI));
    return world;
}

package Command order(T)(UnitId who, T action)
{
    return Command(who, typeof(Command.action)(action));
}

package Command use(UnitId who, uint spell)
{
    return order(who, UseSpell(SpellId(spell), who == first ? other : first));
}

/// Return only the hits within this many steps. Issue commands on the first step.
package Damaged[] play(World world, uint steps, Command[] commands...)
{
    Damaged[] hits;
    foreach (i; 0 .. steps)
        foreach (ref event; step(world, i ? null : commands))
            event.match!((const Damaged d) { hits ~= d; }, (const _) {});
    return hits;
}

unittest // The spells and their places on the bar, without the stand-ins' talents.
{
    const looks = Content.named("../..", "free").load!LookTables;
    auto world = duel(melee, 1, caster);
    const a = world.unit(first), b = world.unit(other);
    assert(a.health == 320_000 && a.stat(Stat.forceBonus) == 4 && a.auras.length == 1);         // Body 6, Force 6
    assert(b.health == 300_000 && b.stat(Stat.forceBonus) == 4 && b.auras.length == 1);         // Body 5, Force 6
    assert(a.powers[Power.growths].whole == 4 && b.powers[Power.growths].whole == 4);
    const left = barOf(looks, melee), right = barOf(looks, caster);
    foreach (i, id; [53, 54, 55, 56, 57, 62])
    {
        assert(left[i] == SpellId(id));
        assert(costOf(world, a, world.rules.spell(left[i])) == [0, 0, 4, 1, 1, 4][i]);     // Impale and Harden take all
    }
    foreach (i, id; [65, 58, 59, 60, 61, 62])
    {
        assert(right[i] == SpellId(id));
        assert(costOf(world, b, world.rules.spell(right[i])) == [1, 0, 0, 1, 1, 4][i]);
    }
}

unittest // Force 6 is 4% more. Nothing takes anything off, and nobody avoids it. On a stunned enemy it is half as much again.
{
    foreach (open; [false, true])
    {
        World ready(ClassId who)
        {
            auto world = duel(who, 7);
            if (open)
                trigger(world, world.unit(first), SpellId(61), other);     // Pin
            return world;
        }
        const outcome = open ? Outcome.critical : Outcome.hit;
        void check(const Damaged hit, SpellId spell, Hand hand, int amount)
        {
            assert(hit.spell == spell && hit.hand == hand && hit.outcome == outcome && hit.amount == (open ? amount * 3 / 2 : amount), text(hit));
        }
        auto world = ready(melee);
        auto hits = play(world, 13, order(first, StartAttack(other)));
        assert(hits.length == 2);
        check(hits[0], SpellId.init, Hand.main, 4992);      // 4,800 x 1.04
        check(hits[1], SpellId.init, Hand.off, 1352);       // 1,300 x 1.04

        world = ready(melee);
        hits = play(world, 60, use(first, 53), order(first, StopAttack()));
        assert(hits.length == 1);
        check(hits[0], SpellId(53), Hand.main, 16_640);     // Slash, 16,000 x 1.04
        assert(world.unit(first).comboPoints == 0 && world.unit(first).powers[Power.growths].whole == 4);

        world = ready(caster);
        hits = play(world, 10, use(first, 65));
        assert(hits.length == 1 && hits[0].schools == Schools(School.nature));
        check(hits[0], SpellId(65), Hand.main, 15_600);     // Shard, 15,000 x 1.04
        assert(!world.unit(first).cooldowns.length);
    }
}

unittest // Both parts of a bleed. An opening critical does not increase the ticks.
{
    auto world = duel(melee, 58);
    trigger(world, world.unit(first), SpellId(61), other);
    auto hits = play(world, 180, use(first, 54), order(first, StopAttack()));
    assert(hits.length == 1 && hits[0].outcome == Outcome.critical && hits[0].amount == 3432);     // 2,200 x 1.04 x 1.5
    assert(world.unit(first).comboPoints == 0);
    foreach (_; 0 .. 3)
    {
        hits = play(world, 1);
        assert(hits.length == 1 && hits[0].periodic && hits[0].amount == 5408);    // 5,200 x 1.04
        assert(!play(world, 179).length);
    }
    assert(!hasAura(world, world.unit(other), AuraKind.periodicDamage));
}

unittest // Impale: 1.5 s, and 6% more with a Control of 3: 1,590 ms or 96 steps of wind-up, also on the move. It takes every Growth.
{
    auto world = duel(melee);
    assert(!play(world, 96, use(first, 55)).length);
    assert(world.unit(first).isCasting);
    const hits = play(world, 1, order(first, StopAttack()));
    assert(hits[0].spell == SpellId(55) && hits[0].outcome == Outcome.hit && hits[0].amount == 72_800);     // (30,000 + 4 x 10,000) x 1.04
    assert(world.unit(first).cooldowns[0].ends == world.now + Ticks(600));
    assert(world.unit(first).powers[Power.growths].whole == 0);

    world = duel(melee);
    play(world, 1, use(first, 55));
    play(world, 1, order(first, Move(Vec3(1, 0, 0))));
    assert(world.unit(first).isCasting && world.unit(first).powers[Power.growths].whole == 4);

    world = duel(melee, 1, melee);
    play(world, 20, use(first, 55));
    const end = world.unit(first).cast_.ends;
    auto damage = play(world, 1, use(other, 53), order(other, StopAttack()), use(other, 57), order(other, StopAttack()));
    assert(damage.length == 1 && damage[0].amount > 0);
    assert(world.unit(other).cooldowns[0].spell == SpellId(57));
    assert(world.unit(first).isCasting && world.unit(first).cast_.ends == end);
}

unittest // Bind holds for 4 s at melee range, and with a Control of 6 for 3% less: 232 steps. Lash works during the global cooldown and eats the Beam: its 8 s of cooldown run, and nothing is locked.
{
    auto world = duel(melee);
    const bind = SpellId(56);
    world.unit(other).body_.position.x = 3;    // six yards apart
    assert(whyNot(world, world.unit(first), bind, other, false) == CastFailure.outOfRange);
    world.unit(other).body_.position.x = 0;
    play(world, 1, use(first, 56), use(other, 59));
    assert(limitsOf(world, world.unit(other)).held && world.unit(other).isCasting);
    assert(world.unit(other).diminishing[0].group == DiminishingId(3)); // root
    assert(world.unit(first).globalCooldownEnds == world.now + Ticks(60));
    assert(world.unit(first).cooldowns[0].ends == world.now + Ticks(1500));
    play(world, 1, use(first, 57), order(first, StopAttack()));
    const b = world.unit(other);
    assert(!b.isCasting && b.lockedUntil[School.arcane] <= world.now && b.cooldowns[0].ends == world.now + Ticks(480));
    assert(whyUnusable(world, b, SpellId(65)) == CastFailure.none);
    assert(world.unit(first).cooldowns[1].ends == world.now + Ticks(600));
    play(world, 230);
    assert(limitsOf(world, world.unit(other)).held);
    play(world, 1);
    assert(!limitsOf(world, world.unit(other)).held);
}

unittest // Infest ticks six times. Beam lands on completion. Burst hits only inside its circle.
{
    auto world = duel(caster);
    assert(!play(world, 180, use(first, 58)).length);
    foreach (_; 0 .. 6)
    {
        const tick = play(world, 1);
        assert(tick.length == 1 && tick[0].periodic && tick[0].amount == 11_960);  // 11,500 x 1.04
        assert(!play(world, 179).length);
    }
    assert(!hasAura(world, world.unit(other), AuraKind.periodicDamage));

    world = duel(caster);
    assert(!play(world, 117, use(first, 59)).length);    // 2,000 x 0.97 = 1,940 ms, rounded up to 117 steps
    const beam = play(world, 1);
    assert(beam.length == 1 && beam[0].amount == 62_400 && beam[0].schools == Schools(School.arcane));    // 60,000 x 1.04
    assert(!world.projectiles.length && world.unit(first).cooldowns[0].ends == world.now + Ticks(480));

    world = duel(caster);
    const far = world.spawn(caster, 80, 1, Body(Vec3(8, -3, 0), PI));
    const burst = play(world, 1, order(first, UseSpell(SpellId(60))));
    assert(burst.length == 1 && burst[0].target == other && burst[0].amount == 27_040);     // 26,000 x 1.04
    assert(isClose(limitsOf(world, world.unit(other)).forward, 0.49, 1e-6) && isClose(limitsOf(world, world.unit(far)).forward, 0.98, 1e-6));   // Speed 4
    assert(world.unit(first).cooldowns[0].ends == world.now + Ticks(1800));
    play(world, 348);       // 360 steps, 3% less
    assert(isClose(limitsOf(world, world.unit(other)).forward, 0.49, 1e-6));
    play(world, 1);
    assert(isClose(limitsOf(world, world.unit(other)).forward, 0.98, 1e-6));
}

unittest // Pin does no damage. During the stun both the action bar and the cast allow Harden.
{
    auto world = duel(caster, 1, melee);
    const pin = SpellId(61), harden = SpellId(62);
    assert(world.rules.spell(pin).globalCooldownMs == 700);
    assert(!play(world, 1, use(first, 61)).length);
    assert(world.unit(other).diminishing[0].group == DiminishingId(1)); // stun
    assert(world.unit(first).globalCooldownEnds == world.now + Ticks(42));
    assert(world.unit(first).cooldowns[0].ends == world.now + Ticks(1200));
    assert(whyUnusable(world, world.unit(other), SpellId(53)) == CastFailure.stunned);
    assert(whyUnusable(world, world.unit(other), harden) == CastFailure.none);
    play(world, 1, use(other, 62));
    assert(hasAura(world, world.unit(other), AuraKind.stun) && hasAura(world, world.unit(other), AuraKind.absorb));
    assert(world.unit(other).cooldowns[0].ends == world.now + Ticks(1800));
    assert(world.unit(other).globalCooldownEnds <= world.now && world.unit(other).powers[Power.growths].whole == 0);
    play(world, 125);       // 120 steps, 6% more with a Control of 3
    assert(hasAura(world, world.unit(other), AuraKind.stun));
    play(world, 1);
    assert(!hasAura(world, world.unit(other), AuraKind.stun));
    auto hits = play(world, 10, use(first, 65));
    assert(hits.length == 1 && hits[0].amount == 0 && hits[0].absorbed > 0);
    assert(world.unit(other).auras.find!(a => a.spell == harden)[0].effects[0].amount == hardenFull(world) - hits[0].absorbed);
    play(world, 163);
    assert(hasAura(world, world.unit(other), AuraKind.absorb));
    play(world, 1);
    assert(!hasAura(world, world.unit(other), AuraKind.absorb));
}

unittest // Harden on the caster works through the global cooldown and absorbs physical damage too.
{
    auto world = duel(melee);
    play(world, 1, use(other, 58));
    play(world, 1);     // the second unit goes first in the odd steps
    const global = world.unit(other).globalCooldownEnds;
    assert(global > world.now);
    const hits = play(world, 1, use(other, 62), use(first, 53), order(first, StopAttack()));
    assert(world.unit(other).globalCooldownEnds == global);
    assert(hits.length == 1 && hits[0].amount == 0 && hits[0].absorbed > 0);
    assert(world.unit(other).auras[$-1].effects[0].amount == hardenFull(world) - hits[0].absorbed);
}

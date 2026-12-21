/// Worked examples using the same combined tables as Studio and the gate.
module engine.apps.studio.test.livingweapon;

import engine.apps.studio.tables : barOf, LookTables;
import engine.assets.content : Content;
import engine.core.math : Vec3;
import engine.core.time : Ticks;
import engine.game.auras : hasAura;
import engine.game.cast_ : whyNot, whyUnusable;
import engine.game.defs;
import engine.game.events;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.powers : costOf;
import engine.game.rules : Rules;
import engine.game.space : limitsOf;
import engine.game.step;
import engine.game.unit;
import engine.game.world : World;
import std.math : PI;
import std.sumtype : match;

private enum melee = ClassId(3), caster = ClassId(4);
private enum first = UnitId(1), other = UnitId(2);

package World duel(ClassId attacker, ulong seed = 1, ClassId target = caster, string set = "free")
{
    const content = Content.named("../..", set);
    const rules = new Rules(content.load!Tables);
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

unittest // Both sets load the same spells in the same places, without their stand-ins' talents.
{
    foreach (set; ["wow", "free"])
    {
        const looks = Content.named("../..", set).load!LookTables;
        auto world = duel(melee, 1, caster, set);
        const a = world.unit(first), b = world.unit(other);
        assert(a.health == 29434 && a.stat(Stat.attackPower) == 4677 && a.auras.length == 1);
        assert(b.health == 26953 && b.stat(Stat.spellPower) == 2984 && b.auras.length == 1);
        assert(a.powers[Power.energy].whole == 100 && b.powers[Power.mana].whole == 19323);
        const left = barOf(looks, melee), right = barOf(looks, caster);
        foreach (i, id; [53, 54, 55, 56, 57, 62])
        {
            assert(left[i] == SpellId(id));
            assert(costOf(world, a, world.rules.spell(left[i])) == [35, 40, 35, 25, 25, 0][i]);
        }
        foreach (i, id; [65, 58, 59, 60, 61, 62])
        {
            assert(right[i] == SpellId(id));
            // Percentages of 3,268 base mana, rounded down.
            assert(costOf(world, b, world.rules.spell(right[i])) == [196, 457, 620, 228, 882, 0][i]);
        }
    }
}

unittest // Four critical hits rolled on the real tables. The same caster takes each hit.
{
    // Armour 2,326 leaves 0.86752855 of physical damage. The living weapon has no resilience.
    auto world = duel(melee, 7);
    auto hits = play(world, 13, order(first, StartAttack(other)));
    // Sword roll 651 + 4677 / 14 x 2.6. Half damage, then 1.5x for the critical.
    assert(hits.length == 2 && !hits[0].spell && hits[0].hand == Hand.main);
    assert(hits[0].outcome == Outcome.critical && hits[0].amount == 988);
    // Off hand 412 + 4677 / 14 x 1.4, halved for the hand and again for training.
    assert(hits[1].hand == Hand.off && hits[1].outcome == Outcome.hit && hits[1].amount == 190);

    world = duel(melee, 58);
    hits = play(world, 60, use(first, 53), order(first, StopAttack()));
    // Slash (593 + 4677 / 14 x 2.4 + 180) x 1.5 before defences. No auto attack penalty.
    assert(hits.length == 1 && hits[0].spell == SpellId(53));
    assert(hits[0].outcome == Outcome.critical && hits[0].amount == 2049);
    assert(world.unit(first).comboPoints == 0 && world.unit(first).powers[Power.energy].whole == 85); // 100 - 35 + 20

    world = duel(caster, 206);
    hits = play(world, 1, order(first, StartAttack(other)));
    // Dagger (280 + 26 / 14 x 1.6) x 1.5. Full auto attack damage.
    assert(hits.length == 1 && !hits[0].spell && hits[0].hand == Hand.main);
    assert(hits[0].outcome == Outcome.critical && hits[0].amount == 368);

    world = duel(caster, 58);
    hits = play(world, 10, use(first, 65));
    // Shard (519 + 0.32175 x 2984) x 1.5. Nothing reduces nature.
    assert(hits.length == 1 && hits[0].spell == SpellId(65) && hits[0].schools == Schools(School.nature));
    assert(hits[0].outcome == Outcome.critical && hits[0].amount == 2218);
    assert(!world.unit(first).cooldowns.length);
    const shard = world.rules.effectsOf(SpellId(65))[0];
    assert(shard.min == 498 && shard.max == 575 && shard.spellPowerShare == 0.32175f);
}

unittest // Both parts of a bleed ignore armour. An opening critical does not increase the ticks.
{
    auto world = duel(melee, 58);
    auto hits = play(world, 180, use(first, 54), order(first, StopAttack()));
    // (176 + 46.77) x 1.5, before any ticks.
    assert(hits.length == 1 && hits[0].outcome == Outcome.critical && hits[0].amount == 334);
    assert(world.unit(first).comboPoints == 0);
    foreach (_; 0 .. 3)
    {
        hits = play(world, 1);
        assert(hits.length == 1 && hits[0].periodic && hits[0].amount == 638); // 358 + 280.62
        assert(!play(world, 179).length);
    }
    assert(!hasAura(world, world.unit(other), AuraKind.periodicDamage));
}

unittest // Impale: normalized main hand, 90 steps of wind-up. Movement stops it.
{
    auto world = duel(melee);
    assert(!play(world, 90, use(first, 55)).length);
    assert(world.unit(first).isCasting);
    const hits = play(world, 1, order(first, StopAttack()));
    // (737 + 4677 / 14 x 2.4 + 4500) x 1.5 x 0.86752855. A normal hit does 5238.
    assert(hits[0].spell == SpellId(55) && hits[0].outcome == Outcome.critical && hits[0].amount == 7858);
    assert(world.unit(first).cooldowns[0].ends == world.now + Ticks(360));
    assert(world.unit(first).powers[Power.energy].whole == 65);

    world = duel(melee);
    play(world, 1, use(first, 55));
    play(world, 1, order(first, Move(Vec3(1, 0, 0))));
    assert(!world.unit(first).isCasting && world.unit(first).powers[Power.energy].whole == 100);

    world = duel(melee, 1, melee);
    play(world, 20, use(first, 55));
    const end = world.unit(first).cast_.ends;
    auto damage = play(world, 1, use(other, 53), order(other, StopAttack()), use(other, 57), order(other, StopAttack()));
    assert(damage.length == 1 && damage[0].amount > 0);
    assert(world.unit(other).cooldowns[0].spell == SpellId(57));
    assert(world.unit(first).isCasting && world.unit(first).cast_.ends == end);
}

unittest // Bind holds for 4 s at melee range. Lash works during the global cooldown and locks only arcane.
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
    assert(!b.isCasting && b.lockedUntil[School.arcane] == world.now + Ticks(300));
    assert(whyUnusable(world, b, SpellId(59)) == CastFailure.lockedOut);
    assert(whyUnusable(world, b, SpellId(65)) == CastFailure.none);
    assert(world.unit(first).cooldowns[1].ends == world.now + Ticks(600));
    assert(!limitsOf(world, b).held);

    // Keep the full duration control independent of the interrupt.
    world = duel(melee);
    play(world, 240, use(first, 56));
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
        assert(tick.length == 1 && tick[0].periodic && tick[0].amount == 1165); // 270 + 895.2
        assert(!play(world, 179).length);
    }
    assert(!hasAura(world, world.unit(other), AuraKind.periodicDamage));

    world = duel(caster);
    assert(!play(world, 122, use(first, 59)).length);    // 2500 / 1.2391 = 2017 ms, rounded up to 122 steps
    const beam = play(world, 1);
    assert(beam.length == 1 && beam[0].amount == 6110 && beam[0].schools == Schools(School.arcane)); // 1634 + 1.5 x 2984
    assert(!world.projectiles.length && world.unit(first).cooldowns[0].ends == world.now + Ticks(480));

    world = duel(caster);
    const far = world.spawn(caster, 80, 1, Body(Vec3(8, -3, 0), PI));
    const burst = play(world, 1, order(first, UseSpell(SpellId(60))));
    assert(burst.length == 1 && burst[0].target == other && burst[0].amount == 2664); // 1801 + 0.2895 x 2984
    assert(limitsOf(world, world.unit(other)).forward == 0.5 && limitsOf(world, world.unit(far)).forward == 1);
    assert(world.unit(first).cooldowns[0].ends == world.now + Ticks(1800));
    play(world, 360);
    assert(limitsOf(world, world.unit(other)).forward == 1);
}

unittest // Pin does no damage. During the stun both the action bar and the cast allow Harden.
{
    auto world = duel(caster, 1, melee);
    const pin = SpellId(61), harden = SpellId(62);
    assert(world.rules.spell(pin).globalCooldownMs == 500);
    assert(!play(world, 1, use(first, 61)).length);
    assert(world.unit(other).diminishing[0].group == DiminishingId(1)); // stun
    assert(world.unit(first).globalCooldownEnds == world.now + Ticks(60));
    assert(world.unit(first).cooldowns[0].ends == world.now + Ticks(1200));
    assert(whyUnusable(world, world.unit(other), SpellId(53)) == CastFailure.stunned);
    assert(whyUnusable(world, world.unit(other), harden) == CastFailure.none);
    play(world, 1, use(other, 62));
    assert(hasAura(world, world.unit(other), AuraKind.stun) && hasAura(world, world.unit(other), AuraKind.absorb));
    assert(world.unit(other).cooldowns[0].ends == world.now + Ticks(1800));
    assert(world.unit(other).globalCooldownEnds <= world.now && world.unit(other).powers[Power.energy].whole == 100);
    play(world, 118);
    assert(hasAura(world, world.unit(other), AuraKind.stun));
    play(world, 1);
    assert(!hasAura(world, world.unit(other), AuraKind.stun));
    auto hits = play(world, 10, use(first, 65));
    assert(hits.length == 1 && hits[0].amount == 0 && hits[0].absorbed > 0);
    assert(world.unit(other).auras[$-1].effects[0].amount == 5700 - hits[0].absorbed);
    play(world, 170);
    assert(hasAura(world, world.unit(other), AuraKind.absorb));
    play(world, 1);
    assert(!hasAura(world, world.unit(other), AuraKind.absorb));
}

unittest // Harden on the caster works through the global cooldown and absorbs physical damage too.
{
    auto world = duel(melee);
    play(world, 1, use(other, 58));
    const global = world.unit(other).globalCooldownEnds;
    assert(global > world.now);
    const hits = play(world, 1, use(other, 62), use(first, 53), order(first, StopAttack()));
    assert(world.unit(other).globalCooldownEnds == global);
    assert(hits.length == 1 && hits[0].amount == 0 && hits[0].absorbed > 0);
    assert(world.unit(other).auras[$-1].effects[0].amount == 5700 - hits[0].absorbed);
}

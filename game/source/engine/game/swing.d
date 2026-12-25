/// Auto attacks.
module engine.game.swing;

import engine.core.time : fromMs, ticksPerSecond;
import engine.game.auras : breakAuras, hasAura;
import engine.game.combat : enterCombat;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.helpless : isHelpless;
import engine.game.hit : rollSwing;
import engine.game.launch : weaponDamage;
import engine.game.modifiers : criticalDamageFactor, damageDoneFactor, percentFactor;
import engine.game.procs : runHandProcs;
import engine.game.space;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : max, min;
import std.traits : EnumMembers;

void updateSwings(World world, ref Unit unit) @safe
{
    foreach (hand; EnumMembers!Hand)
    {
        const weapon = world.rules.weapon(unit.class_, hand);
        if (weapon.length == 0)
            continue;
        const step = 1000.0 / ticksPerSecond / weapon[0].speedMs * unit.stat(Stat.meleeSpeed) / 100;
        const other = unit.swings[hand == Hand.main ? Hand.off : Hand.main];
        const waiting = unit.swings[hand].left <= 0;
        unit.swings[hand].left -= step;
        if (unit.swings[hand].left > 0)
            continue;
        const gap = fromMs(world.rules.combat.swingGapMs);
        if (!canSwing(world, unit) || other.last + gap > world.now)
        {
            unit.swings[hand].left = 0;
            continue;
        }
        // a swing that came due during this step keeps the part of the step it did not need
        unit.swings[hand].left = waiting ? 1 : unit.swings[hand].left + 1;
        unit.swings[hand].last = world.now;
        swing(world, unit, hand);
    }
}

private bool canSwing(const World world, const ref Unit unit) @safe
{
    if (!unit.alive || !unit.attacking || unit.isCasting || isHelpless(world, unit)
        || hasAura(world, unit, AuraKind.pacifySilence))
        return false;
    const victim = world.unit(unit.attacking);
    return mayAttack(unit, victim) && inMeleeReach(world, unit, victim)
        && faces(unit, victim, world.rules.combat.swingArc) && canSee(world, unit, victim)
        && isClear(world, unit, victim);
}

private void swing(World world, ref Unit attacker, Hand hand) @safe
{
    auto victim = &world.unit(attacker.attacking);
    const rules = world.rules.combat;
    const schools = Schools(School.physical);
    breakAuras(world, attacker, AuraBreak.attack);
    enterCombat(world, attacker.id, victim.id);
    Hit hit = {
        source: attacker.id, target: victim.id, schools: schools, defense: Defense.melee,
        outcome: rollSwing(world, attacker, *victim), hand: hand,
    };
    if (!hit.outcome.landed)
    {
        world.emit(Damaged(attacker.id, victim.id, SpellId.init, schools, hit.outcome, false, 0, 0, 0, hand));
        if (hit.outcome == Outcome.parry)
        {
            const left = victim.swings[Hand.main].left;
            victim.swings[Hand.main].left = max(min(left, rules.parryHasteFloor), left - rules.parryHaste);
        }
        return;
    }
    hit.amount = weaponDamage(world, attacker, hand, false) * damageDoneFactor(world.rules, attacker, schools);
    hit.amount *= percentFactor(world.rules, attacker, AuraKind.modAutoAttackDamagePercent);
    if (hit.outcome == Outcome.critical)
        hit.amount *= criticalDamageFactor(world.rules, attacker, schools);
    if (hand == Hand.off)
        hit.amount *= rules.offHandShare * percentFactor(world.rules, attacker, AuraKind.modOffHandDamagePercent);
    apply(world, hit);
    runHandProcs(world, attacker, victim.id, hand);
}

/// Who can reach, face and see whom, and how fast units move.
module engine.game.space;

import engine.core.math : dot, length, normalized, Vec3;
import engine.core.time : ticksPerSecond;
import engine.game.auras : hasAura, strongest;
import engine.game.defs;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : max, min;
import std.math : cos, PI, sin;

bool mayAttack(const ref Unit attacker, const ref Unit victim) pure nothrow @nogc @safe
{
    return attacker.side != victim.side && attacker.alive && victim.alive;
}

float distance(const ref Unit a, const ref Unit b) @safe
{
    return length(a.body_.position - b.body_.position);
}

/// Is the other within this many degrees, half to each side of where the unit looks?
bool faces(const ref Unit unit, const ref Unit other, float arc) @safe
{
    Vec3 to = other.body_.position - unit.body_.position;
    to.z = 0;
    if (to == Vec3.init)
        return true;
    const forward = Vec3(cos(unit.body_.facing), sin(unit.body_.facing), 0);
    return dot(normalized(to), forward) >= cos(arc / 2 * PI / 180) - 1e-5f;
}

bool inMeleeReach(const World world, const ref Unit a, const ref Unit b) @safe
{
    const rules = world.rules.combat;
    return distance(a, b) <= max(rules.meleeReachMin, 2 * rules.combatReach + rules.meleeReachExtra);
}

bool inRange(const World world, const ref Unit caster, const ref Unit target, const ref SpellDef spell) @safe
{
    if (spell.flags.has(SpellFlag.meleeRange))
        return inMeleeReach(world, caster, target);
    return distance(caster, target) <= spell.range + 2 * world.rules.combat.combatReach;
}

/// Only stealth hides for now: there are no walls yet.
bool canSee(const World world, const ref Unit viewer, const ref Unit other) @safe
{
    const stealth = strongest(world, other, AuraKind.stealth);
    if (stealth == 0 || viewer.side == other.side)
        return true;
    const rules = world.rules.combat;
    const gap = distance(viewer, other);
    if (gap < rules.combatReach)
        return true;
    if (!faces(viewer, other, 180))
        return false;
    const reach = (rules.stealthDetection - stealth) * rules.stealthYardsPerPoint + rules.combatReach;
    return gap <= min(reach, rules.stealthRangeMax);
}

/// In yards per second. Of several changes only the strongest increase and the strongest decrease count.
double moveSpeed(const World world, const ref Unit unit) @safe
{
    if (hasAura(world, unit, AuraKind.stun) || hasAura(world, unit, AuraKind.root))
        return 0;
    const up = strongest(world, unit, AuraKind.speedUp), down = strongest(world, unit, AuraKind.speedDown);
    return world.rules.combat.runSpeed * (1 + up / 100) * (1 - down / 100);
}

void move(World world, ref Unit unit) @safe
{
    if (unit.alive && unit.isMoving)
        unit.body_.position += unit.body_.direction * cast(float)(moveSpeed(world, unit) / ticksPerSecond);
}

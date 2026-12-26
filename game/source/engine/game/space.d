/// Who can reach, face and see whom, and how fast units move.
module engine.game.space;

import engine.core.math : dot, length, normalized, Vec3;
import engine.game.auras : hasAura, strongest;
import engine.game.defs;
import engine.game.forms : leapOf;
import engine.game.helpless : isHelpless;
import engine.game.movement : leadsBack, MoveLimits, stepBody;
import engine.game.modifiers : modified;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, max, min;
import std.math : cos, PI, sin;

bool mayAttack(const ref Unit attacker, const ref Unit victim) pure nothrow @nogc @safe
{
    return attacker.side != victim.side && attacker.alive && victim.alive && !victim.apart;
}

/// Also used when the source has just died.
bool mayHelp(const ref Unit source, const ref Unit recipient) pure nothrow @nogc @safe
{
    return source.side == recipient.side && recipient.alive && !recipient.apart;
}

/// Has this friend fallen, so that somebody could raise them?
bool mayRaise(const ref Unit source, const ref Unit recipient) pure nothrow @nogc @safe
{
    return source.side == recipient.side && !recipient.alive && !recipient.yielded && !recipient.gone && !recipient.apart;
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

/// What the size of these two adds to any reach.
private float moreReach(const World world, const ref Unit a, const ref Unit b) @safe
{
    return world.rules.moreReach(a.class_) + world.rules.moreReach(b.class_);
}

bool inMeleeReach(const World world, const ref Unit a, const ref Unit b, float more = 0) @safe
{
    const rules = world.rules.combat;
    return distance(a, b) <= max(rules.meleeReachMin, 2 * rules.combatReach + rules.meleeReachExtra) + more + moreReach(world, a, b);
}

/// Forwards, sideways or through the air, as it really moved last. Not backwards. WoW: Spell_C_GetMinMaxRange, movement flags 0x100D.
private bool isRunning(const ref Unit unit) @safe
{
    if (unit.body_.medium == Medium.air)
        return true;
    const speed = Vec3(unit.body_.velocity.x, unit.body_.velocity.y, 0);
    return length(speed) > 0.1f && !leadsBack(normalized(speed), unit.body_.facing);
}

/// With what talents add to it.
float rangeOf(const World world, const ref Unit caster, const ref SpellDef spell) @safe
{
    return spell.range ? cast(float) modified(world.rules, caster, spell, SpellProperty.range, spell.range) : 0;
}

/// So much further than its row says does this spell reach. What it does in a line goes as far.
float stretchOf(const World world, const ref Unit caster, const ref SpellDef spell) @safe
{
    return rangeOf(world, caster, spell) - spell.range;
}

bool inRange(const World world, const ref Unit caster, const ref Unit target, const ref SpellDef spell) @safe
{
    import engine.game.sight : sightOf;
    if (caster.id != target.id && distance(caster, target) > sightOf(world, caster))
        return false;
    if (spell.flags.has(SpellFlag.centreRange))
    {
        const gap = distance(caster, target);
        return gap >= spell.minRange && gap <= rangeOf(world, caster, spell) + moreReach(world, caster, target);
    }
    if (spell.flags.has(SpellFlag.meleeRange))
        return spell.leapsFrom && distance(caster, target) <= leapOf(world.rules, caster, spell) + moreReach(world, caster, target) && !limitsOf(world, caster).held && !hasAura(world, caster, AuraKind.grounded)
            || inMeleeReach(world, caster, target, isRunning(caster) && isRunning(target) ? world.rules.combat.runningReach : 0);
    return distance(caster, target) <= rangeOf(world, caster, spell) + 2 * world.rules.combat.combatReach + moreReach(world, caster, target);
}

/// Is nothing solid between them, and no smoke? Asked from head to head, so the answer is the same both ways.
bool isClear(const World world, const ref Unit a, const ref Unit b) @safe
{
    const up = Vec3(0, 0, world.rules.movement.bodyHeight);
    import engine.game.sight : isSmoked;
    return world.map.isClear(a.body_.position + up, b.body_.position + up) && !isSmoked(world, a.body_.position, b.body_.position);
}

/// Only stealth hides. A wall stops spells, see isClear, but as in WoW a unit behind it can be a target.
bool canSee(const World world, const ref Unit viewer, const ref Unit other) @safe
{
    const stealth = strongest(world, other, AuraKind.stealth);
    if (stealth == 0 || viewer.side == other.side || other.auras.any!((ref aura) => world.unit(aura.caster).side == viewer.side
        && aura.effects.any!((ref e) => world.rules.effect(e.def).aura == AuraKind.seen)))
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

bool isMoving(const World world, const ref Unit unit) @safe
{
    const wants = unit.body_.direction != Vec3.init && !limitsOf(world, unit).held;
    return wants || unit.body_.medium == Medium.air || unit.body_.travel.remaining > 0;
}

bool mayTurn(const World world, const ref Unit unit) @safe
{
    return unit.alive && !isHelpless(world, unit);
}

/// Of several changes of speed only the strongest increase and the strongest decrease count.
MoveLimits limitsOf(const World world, const ref Unit unit) @safe
{
    const up = strongest(world, unit, AuraKind.speedUp), down = hasAura(world, unit, AuraKind.unslowed) ? 0 : strongest(world, unit, AuraKind.speedDown);
    const slow = 1 - min(down, 100) / 100;
    MoveLimits limits = {
        held: isHelpless(world, unit) || hasAura(world, unit, AuraKind.root)
            || !unit.body_.travel.remaining && (hasAura(world, unit, AuraKind.hold) || hasAura(world, unit, AuraKind.puppet)),
        forward: (1 + up / 100) * (1 + unit.stat(Stat.runBonus) / 100) * slow,
        backward: slow,
        grounded: hasAura(world, unit, AuraKind.grounded),
    };
    return limits;
}

/// Of these units whoever is nearest to a place, or this one if it is among them.
UnitId nearestOf(const World world, const UnitId[] ids, Vec3 at, UnitId first) @safe
{
    UnitId found;
    foreach (id; ids)
        if (id == first)
            return id;
        else if (!found || length(world.unit(id).body_.position - at) < length(world.unit(found).body_.position - at))
            found = id;
    return found;
}

/// The dead fall too.
void move(World world, ref Unit unit) @safe
{
    unit.travelled = unit.body_.travel.remaining > 0;
    unit.movingSerial = unit.travelled ? unit.body_.travel.serial : 0;
    unit.forcedStep = unit.travelled && unit.body_.travel.forced;
    unit.tookOff = stepBody(world.map, world.rules.movement, unit.body_, limitsOf(world, unit));
}

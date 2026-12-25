/// A fixed horizontal path, shared by admission, simulation and replay.
module engine.game.travel;

import engine.core.math : dot, length, Vec3;
import engine.core.time : fromMs, ticksPerSecond;
import engine.game.collision : CollisionMap;
import engine.game.control : MoveInput, moveOf, travels;
import engine.game.defs : AuraKind, DisplaceDirection, MovementDef, SpellEffectDef, SpellId, SpellProperty;
import engine.game.rules : isSteered;
import engine.game.world : World;
import engine.game.sweep : sweep;
import engine.game.unit : Airborne, Body, Medium, Travel, Unit, UnitId;
import std.algorithm : min;
import std.math : cos, sin;

/// Direction comes from the press or a validated anchor. Always move the caster.
bool displace(const World world, ref Body body_, const ref SpellEffectDef effect, UnitId anchor,
    uint request, MoveInput travelInput = MoveInput.init) @safe
{
    Vec3 velocity;
    float distance;
    if (!resolveTravel(world, body_, effect, anchor, travelInput, velocity, distance))
        return false;
    if (!beginTravel(world.map, world.rules.movement, body_, velocity, distance, request, effect.travelSpeed, false,
        cast(ubyte) fromMs(effect.travelWaitMs).count, effect.travelStart, airborneOf(effect), effect.leapSpeed))
        return false;
    body_.travel.brakes = world.rules.pathOf(effect.spell) !is null;
    return true;
}

/// The path of this spell for this unit: its own, or without a target that of an aura which `anchors` it. Null if it carries nobody.
/// Something that the unit wears can lead it behind the target, to a wall in the direction of its keys, or over another distance.
const(SpellEffectDef)* wayOf(const World world, const ref Unit unit, SpellId id, UnitId target, MoveInput input = MoveInput.init) @safe
{
    import engine.game.buttons : isAny;
    import engine.game.dashes : isBeside, ledBy, overYards;
    import engine.game.modifiers : modified;
    auto own = world.rules.displacement(id);
    if (!own)
        return own;
    const spell = world.rules.spell(id);
    const far = cast(float) modified(world.rules, unit, spell, SpellProperty.travel, own.travelDistance);
    const(SpellEffectDef)* hook;
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
        {
            const row = &world.rules.effect(effect.def);
            if (row.aura != AuraKind.anchors && row.aura != AuraKind.stepsBehind && row.aura != AuraKind.hooks || !isAny(world.rules, unit.class_, spell, row.affects))
                continue;
            if (row.aura == AuraKind.anchors && !target)
                return row;
            if (row.aura == AuraKind.stepsBehind && isBeside(world, unit, target, *row))
                return ledBy(*own, *row);
            Vec3 velocity;
            float yards;
            if (row.aura == AuraKind.hooks && travels(input.buttons) && resolveTravel(world, unit.body_, *row, UnitId.init, input, velocity, yards) && yards > far)
                hook = row;
        }
    return hook ? ledBy(*own, *hook) : far == own.travelDistance ? own : overYards(*own, far);
}

/// How far the path of this spell leads from here, in yards. For its picture.
float pathLength(const World world, const ref Unit unit, const ref SpellEffectDef effect, UnitId anchor) @safe
{
    Vec3 velocity;
    float distance = effect.travelDistance;
    if (!isSteered(effect.direction) && world.exists(anchor))
        resolveTravel(world, unit.body_, effect, anchor, MoveInput.init, velocity, distance);
    else if (effect.direction == DisplaceDirection.toWall && unit.body_.travel.remaining)       // only the wall says how far
        distance = length(unit.body_.travel.velocity) * unit.body_.travel.remaining / ticksPerSecond;
    return distance;
}

private bool resolveTravel(const World world, const ref Body body_, const ref SpellEffectDef effect,
    UnitId anchor, MoveInput input, out Vec3 velocity, out float distance) @safe
{
    if (isSteered(effect.direction))
    {
        auto direction = moveOf(input).direction;
        if (effect.direction != DisplaceDirection.fromInput && !travels(input.buttons))
            direction = Vec3(cos(body_.facing), sin(body_.facing), 0);
        const size = length(direction);
        if (!(size > 0) || direction.z)
            return false;
        velocity = (direction / size) * effect.travelSpeed;
        distance = effect.travelDistance;
        return effect.direction != DisplaceDirection.toWall || findWall(world, body_, velocity, distance);
    }
    const other = &world.unit(anchor).body_;
    const behind = effect.direction == DisplaceDirection.behindTarget;
    const delta = other.position - body_.position - (behind ? Vec3(cos(other.facing), sin(other.facing), 0) * effect.travelDistance : Vec3.init);
    const flat = Vec3(delta.x, delta.y, 0);
    const gap = length(flat);
    if (!gap)
        return false;
    const away = effect.direction == DisplaceDirection.awayFromTarget;
    distance = behind ? gap : away ? effect.travelDistance : effect.direction == DisplaceDirection.throughTarget ? gap + effect.travelDistance
        : gap - world.rules.combat.combatReach - world.rules.moreReach(world.unit(anchor).class_);
    velocity = (flat / gap) * (away ? -effect.travelSpeed : effect.travelSpeed);
    return true;
}

/// The first wall in this direction, no further than distance, which becomes the way to it.
private bool findWall(const World world, const ref Body body_, Vec3 velocity, ref float distance) @safe
{
    import engine.game.force : atWall;
    const goal = body_.position + velocity / length(velocity) * distance;
    const there = sweep(world.map, world.rules.movement, body_.position, goal);
    const way = there.end - body_.position;
    distance = length(Vec3(way.x, way.y, 0));
    return !(there.reached && !there.contact) && atWall(world, there.end, velocity);
}

pure nothrow @nogc @safe:

/// Does the unit stop this path by steering against it? Not in its first steps, when the key may still be down from before.
bool braked(const Vec3 direction, const ref Travel path)
{
    enum float first = 6, against = -0.35f;     // ours, in steps, and as leadsBack
    return path.brakes && path.length - path.remaining >= first && dot(direction, path.velocity) < against * length(path.velocity);
}

void endTravel(ref Body body_)
{
    const falling = body_.medium == Medium.air;
    body_.travel = Travel(Vec3.init, 0, body_.travel.serial, body_.travel.request);
    body_.velocity = Vec3(0, 0, falling ? body_.velocity.z : 0);
}

void advanceTravel(const CollisionMap map, const ref MovementDef rules, ref Body body_)
{
    auto path = &body_.travel;
    if (path.wait)
    {
        --path.wait;
        body_.velocity = Vec3.init;
        return;
    }
    // Subtract whole ticks, so an exact multiple cannot leave a phantom step.
    const fraction = min(path.remaining, 1f);
    const speed = path.velocity * paceOf(*path, fraction);
    const goal = body_.position + speed / ticksPerSecond * fraction;
    body_.velocity = speed;
    path.remaining -= fraction;
    const result = sweep(map, rules, body_.position, goal);
    body_.position = result.end;
    if (!result.reached || (path.forced && result.contact) || path.remaining <= 0)
        endTravel(body_);
}

/// Of the average speed, during the next ticks of the path. The whole always takes the same time and covers the same way.
private float paceOf(const Travel path, float ticks)
{
    if (path.start == 1)
        return 1;
    const from = path.length - path.remaining;
    return path.start + (1 - path.start) * (2 * from + ticks) / path.length;
}

/// Try the first tick on a copy. A refusal must leave even a pending jump untouched.
bool beginTravel(const CollisionMap map, const ref MovementDef rules, ref Body body_,
    Vec3 velocity, float distance, uint request, float speed = 0, bool forced = false,
    ubyte wait = 0, float start = 1, Airborne airborne = Airborne.never, ubyte leap = 0)
{
    if (forced)
        airborne = Airborne.always;
    if (!mayBegin(body_, airborne) || distance <= 0
        || !length(velocity) || map.waterAbove(body_.position) > rules.swimDepth)
        return false;
    Body test = body_;
    if (!speed)
        speed = length(velocity);
    const ticks = cast(float)(cast(double) distance * ticksPerSecond / speed);
    auto path = Travel(velocity, ticks, body_.travel.serial + 1, request, forced, 0, ticks, start, false, leap);
    test.travel = path;
    import engine.game.movement : stepBody, MoveLimits;
    stepBody(map, rules, test, MoveLimits.init);
    if (test.position.x == body_.position.x && test.position.y == body_.position.y)
        return false;
    path.wait = wait;
    begin(body_, path, airborne);
    return true;
}

Airborne airborneOf(const ref SpellEffectDef effect)
{
    return !effect.fromAir ? Airborne.never : effect.oncePerFlight ? Airborne.once : Airborne.always;
}

bool mayBegin(const ref Body body_, Airborne airborne)
{
    return !body_.travel.remaining && (body_.medium == Medium.ground ||
        body_.medium == Medium.air && (airborne == Airborne.always || airborne == Airborne.once && !body_.airTravelled));
}

void begin(ref Body body_, Travel path, Airborne airborne)
{
    body_.airTravelled |= airborne == Airborne.once && body_.medium == Medium.air;
    body_.travel = path;
}

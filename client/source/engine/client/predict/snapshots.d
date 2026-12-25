/// Translate movement inputs and reports without advancing the owner or the clock.
module engine.client.predict.snapshots;

import engine.client.state : Picture;
import engine.client.predict.moving : Prediction = Mover;
import engine.core.bytes : WireException;
import engine.game.collision : CollisionMap;
import engine.game.defs : MovementDef;
import engine.client.view.track : Pose;
import engine.core.flags : Flags;
import engine.core.math : Vec3;
import engine.core.time : Tick;
import engine.game.control : Button, OwnState;
import engine.game.movement : MoveLimits;
import engine.game.unit : Body, Medium, Travel;
import engine.protocol.duels : isWatched;
import engine.protocol.messages : ForcedOwner, Input, MatchPhase, MoveButton, Mover, MoverFlag, Snapshot, TravelPoint;
import engine.protocol.units : encodeFacing, decodeFacing, decodePosition;

@safe:

Input inputOf(Flags!Button buttons, float facing)
{
    Flags!MoveButton flags;
    static foreach (name; __traits(allMembers, Button))
        if (buttons.has(__traits(getMember, Button, name)))
            flags.add(__traits(getMember, MoveButton, name));
    return Input(flags, encodeFacing(facing));
}

/// The full owner tick is independent of the last acknowledged snapshot page.
void receiveOwner(T)(ref Picture world, in T m, Tick at, const CollisionMap map, const ref MovementDef movement)
{
    auto unit = world.area.you in world.units;
    if (!unit || at < unit.appeared || !unit.flags.has(MoverFlag.alive) && m.self.flags.has(MoverFlag.alive))
        return;
    const state = ownerState(m, at);
    const path = state.body_.travel;
    static if (is(T == ForcedOwner))
    {
        if (!m.travelSerial || path.forced && m.travelSerial != path.serial)
            throw new WireException("invalid forced boundary");
        // Even a reliable start overtaken by a snapshot can settle a jump dispute.
        if (world.own && path.forced && state.body_.medium == Medium.ground)
            world.own.groundedStart(at, m.travelSerial, m.lastInput, 0);
    }
    if (world.own && at <= world.reported.at)
        return;
    world.reported = state;
    if (!world.own)
    {
        world.own = new Prediction(map, movement, state);
        if (world.inheritedEnd.tick > m.tick)
            boundary(world, world.inheritedEnd, Tick(world.inheritedEnd.tick));
        world.inheritedEnd = TravelPoint.init;
    }
    else if (world.match.phase == MatchPhase.over)
        world.own.reset(state);
    else
        world.own.answer(state, m.jumpSerial, m.lastInput - m.jumpsOpen, m.self.handledRequest);
    const body_ = &state.body_;
    unit.pose = Pose(at, body_.position, body_.facing, body_.medium);
    unit.flags = m.self.flags;
}

private OwnState ownerState(T)(in T m, Tick at)
{
    const flags = m.self.flags;
    const forced = flags.has(MoverFlag.forced);
    if (forced && (!flags.has(MoverFlag.travelling) || !m.self.travel.length))
        throw new WireException("missing forced path");
    Body body_ = {position: vector(m.self.position), facing: cast(float) decodeFacing(m.self.facing),
        velocity: vector(m.self.velocity), medium: medium(flags), airJumped: flags.has(MoverFlag.airJumped), airTravelled: flags.has(MoverFlag.airTravelled),
        remembers: m.self.remembers, ledge: m.self.ledge};
    if (m.self.travel.length)
    {
        const path = m.self.travel[0];
        import std.math : isFinite;
        if (!(path.length >= path.remaining) || !isFinite(path.length) || !(path.start > 0 && path.start < 2))
            throw new WireException("invalid path");
        if (forced && (!path.travelSerial || path.request || !(path.remaining > 0) || !isFinite(path.remaining)
            || !isFinite(path.velocity[0]) || !isFinite(path.velocity[1])))
            throw new WireException("invalid forced path");
        body_.travel = Travel(Vec3(path.velocity[0], path.velocity[1], 0), path.remaining, path.travelSerial, path.request, forced,
            path.wait, path.length, path.start, flags.has(MoverFlag.brakes), path.leap);
    }
    const limits = MoveLimits(flags.has(MoverFlag.held), m.self.forwardSpeed, m.self.backwardSpeed, flags.has(MoverFlag.grounded));
    return OwnState(at, m.lastInput, body_, limits, flags.has(MoverFlag.mayTurn), flags.has(MoverFlag.alive));
}

Vec3 vector(float[3] v) => Vec3(v[0], v[1], v[2]);

Medium medium(Flags!MoverFlag flags)
{
    return flags.has(MoverFlag.inAir) ? Medium.air : flags.has(MoverFlag.inWater) ? Medium.water : Medium.ground;
}

/// A late boundary may refine the interpolation history. Only a fresh
/// position can change the latest public pose, flags and death state.
void remote(ref Picture world, in Mover mover, Tick at, bool transition = false)
{
    auto unit = mover.unit in world.units;
    if (!unit || !isWatched(mover.unit) && at < unit.appeared || mover.unit == world.area.you || (!transition && unit.pose.at > at))
        return;
    const position = decodePosition(mover.position, world.area.origin);
    const pose = Pose(at, vector(position), cast(float) decodeFacing(mover.facing), medium(mover.flags),
        mover.flags.has(MoverFlag.travelling), mover.flags.has(MoverFlag.forced) && mover.flags.has(MoverFlag.travelling),
        mover.flags.has(MoverFlag.airJumped));
    unit.track.heard(pose);
    if (at >= unit.pose.at)
    {
        unit.pose = pose;
        unit.flags = mover.flags;
        if (!unit.flags.has(MoverFlag.alive))
            unit.track.stop();
    }
}

void boundary(ref Picture world, in TravelPoint point, Tick at)
{
    if (point.mover.unit != world.area.you)
        remote(world, point.mover, at, true);
    else if (!world.own)
    {
        if (!point.owner.length)
            world.inheritedEnd = TravelPoint(point.tick, point.travelSerial, point.mover);
    }
    else if (point.owner.length)
        world.own.groundedStart(at, point.travelSerial, point.owner[0].throughInput, point.owner[0].request,
            !point.mover.flags.has(MoverFlag.inAir));
    else if (!point.mover.flags.has(MoverFlag.travelling))
        world.own.travelEnded(at, point.travelSerial, point.mover.flags.has(MoverFlag.held),
            point.mover.flags.has(MoverFlag.mayTurn));
}

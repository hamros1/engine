/// Translate movement inputs and reports without advancing the owner or the clock.
module engine.client.predict.snapshots;

import engine.client.state : Picture;
import engine.client.view.track : Pose;
import engine.core.flags : Flags;
import engine.core.math : Vec3;
import engine.core.time : Tick;
import engine.game.control : Button, OwnState;
import engine.game.movement : MoveLimits;
import engine.game.unit : Body, Medium, Travel;
import engine.protocol.messages : Input, MoveButton, Mover, MoverFlag, Snapshot, TravelPoint;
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

OwnState ownerState(in Snapshot m, Tick at)
{
    const flags = m.self.flags;
    Body body_ = {position: vector(m.self.position), facing: cast(float) decodeFacing(m.self.facing),
        velocity: vector(m.self.velocity), medium: medium(flags)};
    if (m.self.travel.length)
    {
        const path = m.self.travel[0];
        body_.travel = Travel(Vec3(path.velocity[0], path.velocity[1], 0), path.remaining, path.travelSerial, path.request);
    }
    const limits = MoveLimits(flags.has(MoverFlag.held), m.self.forwardSpeed, m.self.backwardSpeed);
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
    if (!unit || mover.unit == world.area.you || (!transition && unit.pose.at > at))
        return;
    const position = decodePosition(mover.position, world.area.origin);
    const pose = Pose(at, vector(position), cast(float) decodeFacing(mover.facing), medium(mover.flags),
        mover.flags.has(MoverFlag.travelling));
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
        world.own.groundedStart(at, point.travelSerial, point.owner[0].throughInput, point.owner[0].request);
    else if (!point.mover.flags.has(MoverFlag.travelling))
        world.own.travelEnded(at, point.travelSerial, point.mover.flags.has(MoverFlag.held),
            point.mover.flags.has(MoverFlag.mayTurn));
}

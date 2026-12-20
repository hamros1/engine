/// Decode movement reports without advancing the owner or the clock.
module engine.client.predict.snapshots;

import engine.core.flags : Flags;
import engine.core.math : Vec3;
import engine.core.time : Tick;
import engine.game.control : OwnState;
import engine.game.movement : MoveLimits;
import engine.game.unit : Body, Medium;
import engine.protocol.messages : MoverFlag, Snapshot;
import engine.protocol.units : decodeFacing;

@safe:

OwnState ownerState(in Snapshot m, Tick at)
{
    const flags = m.self.flags;
    Body body_ = {position: vector(m.self.position), facing: cast(float) decodeFacing(m.self.facing),
        velocity: vector(m.self.velocity), medium: medium(flags)};
    const limits = MoveLimits(flags.has(MoverFlag.held), m.self.forwardSpeed, m.self.backwardSpeed);
    return OwnState(at, m.lastInput, body_, limits, flags.has(MoverFlag.mayTurn), flags.has(MoverFlag.alive));
}

Vec3 vector(float[3] v) => Vec3(v[0], v[1], v[2]);

Medium medium(Flags!MoverFlag flags)
{
    return flags.has(MoverFlag.inAir) ? Medium.air : flags.has(MoverFlag.inWater) ? Medium.water : Medium.ground;
}

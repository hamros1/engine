/// Movement reports for one observer, in the same precision as the initial spawns.
module engine.server.snapshots;

import engine.core.flags : Flags;
import engine.game.space : limitsOf, mayTurn;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import engine.protocol.messages : Mover, MoverFlag, Self, Snapshot;
import engine.protocol.units : encodeFacing, encodePosition;
import engine.server.translate : flagsOf;
import engine.server.intent : InputQueue;
import std.algorithm : clamp;

@safe:

Flags!MoverFlag movementFlags(const World world, const ref Unit unit)
{
    return flagsOf(unit.body_, unit.alive, mayTurn(world, unit), limitsOf(world, unit).held);
}

void snapshots(const World world, UnitId who, const float[3] origin, uint now, const ref InputQueue queue,
    scope bool delegate(UnitId) @safe knows, scope void delegate(Snapshot) @safe send)
{
    const own = &world.unit(who);
    const limits = limitsOf(world, *own);
    const at = own.body_.position, speed = own.body_.velocity;
    Self self = {position: [at.x, at.y, at.z], velocity: [speed.x, speed.y, speed.z], forwardSpeed: limits.forward, backwardSpeed: limits.backward,
        flags: flagsOf(own.body_, own.alive, mayTurn(world, *own), limits.held), facing: encodeFacing(own.body_.facing)};
    Mover[] movers;
    foreach (ref unit; world.units)
        if (unit.id != who && knows(unit.id))
            movers ~= Mover(cast(ushort) unit.id.value, packedPosition(unit, origin), encodeFacing(unit.body_.facing), movementFlags(world, unit));
    enum most = 90;
    do
    {
        const part = movers.length < most ? movers.length : most;
        send(Snapshot(now, queue.lastInput, self, movers[0 .. part], queue.jumpSerial, queue.jumpThrough));
        movers = movers[part .. $];
    }
    while (movers.length);
}

/// Whoever falls out of the world stays at its edge.
ushort[3] packedPosition(const ref Unit unit, const float[3] origin)
{
    const at = unit.body_.position;
    float[3] place = [at.x, at.y, at.z];
    foreach (i, ref value; place)
        value = clamp(value, origin[i], origin[i] + 2047);
    return encodePosition(place, origin);
}

/// Movement reports for one observer, in the same precision as the initial spawns.
module engine.server.snapshots;

import engine.core.math : Vec3;
import engine.server.player : Player;
import engine.core.flags : Flags;
import engine.game.space : limitsOf, mayTurn;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import engine.protocol.messages : Mover, MoverFlag, Self, Snapshot, TravelPoint, TravelStart, TravelState;
import engine.protocol.units : encodeFacing, encodePosition;
import engine.server.translate : flagsOf;
import engine.server.intent : InputQueue;
import std.algorithm : clamp;

@safe:

Flags!MoverFlag movementFlags(const World world, const ref Unit unit)
{
    auto flags = flagsOf(unit.body_, unit.alive, mayTurn(world, unit), limitsOf(world, unit).held);
    if (unit.body_.travel.remaining && !world.ended)
        flags.add(MoverFlag.travelling);
    return flags;
}

void snapshots(const World world, UnitId who, const float[3] origin, uint now, const ref InputQueue queue, uint handledRequest,
    scope bool delegate(UnitId) @safe knows, scope void delegate(Snapshot) @safe send)
{
    const own = &world.unit(who);
    const limits = limitsOf(world, *own);
    const at = own.body_.position, speed = own.body_.velocity;
    Self self = {position: [at.x, at.y, at.z], velocity: [speed.x, speed.y, speed.z], forwardSpeed: limits.forward, backwardSpeed: limits.backward,
        flags: movementFlags(world, *own), facing: encodeFacing(own.body_.facing), handledRequest: handledRequest};
    const path = own.body_.travel;
    if (self.flags.has(MoverFlag.travelling))
        self.travel = [TravelState(path.serial, path.request, [path.velocity.x, path.velocity.y], path.remaining)];
    Mover[] movers;
    foreach (ref unit; world.units)
        if (unit.id != who && knows(unit.id))
            movers ~= Mover(cast(ushort) unit.id.value, packedPosition(unit, origin), encodeFacing(unit.body_.facing), movementFlags(world, unit));
    enum most = 89;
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
    return packed(unit.body_.position, origin);
}

private ushort[3] packed(Vec3 at, const float[3] origin)
{
    float[3] place = [at.x, at.y, at.z];
    foreach (i, ref value; place)
        value = clamp(value, origin[i], origin[i] + 2047);
    return encodePosition(place, origin);
}

package struct Previous
{
    Vec3 position;
    uint serial;
    bool active;
}

/// Only transitions in sight. A spawn already carries the current pose.
/// For observers the start of a pre-move launch is the preceding tick's
/// position. For the owner the proof covers the input consumed this step.
package void travelPoints(const World world, UnitId who, const float[3] origin, uint now,
    const Previous[] before, const bool[] appeared, ref Player player)
{
    foreach (i, ref unit; world.units)
    {
        if (!player.told[i].known || appeared[i])
            continue;
        const path = unit.body_.travel;
        const started = before[i].serial != path.serial;
        const ended = (before[i].active || started) && (!path.remaining || world.ended);
        if (!started && !ended)
            continue;
        auto mover = Mover(cast(ushort) unit.id.value, packedPosition(unit, origin),
            encodeFacing(unit.body_.facing), movementFlags(world, unit));
        if (started)
        {
            TravelPoint point = {tick: now, travelSerial: path.serial, mover: mover};
            point.mover.flags.add(MoverFlag.travelling);
            if (who == unit.id)
                point.owner = [TravelStart(path.request, player.inputs.lastInput)];
            else if (unit.travelled)
            {
                point.tick--;
                point.mover.position = packed(before[i].position, origin);
            }
            player.send(who, point);
        }
        if (ended)
            player.send(who, TravelPoint(now, path.serial, mover));
    }
}

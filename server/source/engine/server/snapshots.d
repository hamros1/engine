/// Movement reports for one observer, in the same precision as the initial spawns.
module engine.server.snapshots;

import engine.core.math : Vec3;
import engine.server.player : Player;
import engine.core.flags : Flags;
import engine.game.defs : Yielded;
import engine.game.space : limitsOf, mayTurn;
import engine.game.unit : Medium, Travel, Unit, UnitId;
import engine.game.world : World;
import engine.protocol.messages : ForcedOwner, Mover, MoverFlag, Self, Snapshot, TravelPoint, TravelStart, TravelState;
import engine.protocol.units : encodeFacing, encodePosition;
import engine.server.translate : flagsOf, idOf;
import engine.server.intent : InputQueue;
import std.algorithm : clamp;

@safe:

Flags!MoverFlag movementFlags(const World world, const ref Unit unit)
{
    const limits = limitsOf(world, unit);
    auto flags = flagsOf(unit.body_, unit.alive, mayTurn(world, unit), limits.held);
    if (limits.grounded)
        flags.add(MoverFlag.grounded);
    if (unit.yielded == Yielded.beaten || unit.yielded == Yielded.gaveUp)
        flags.add(MoverFlag.yielded);
    if (unit.inCombat)                  // everybody who sees them may know, as in WoW
        flags.add(MoverFlag.inCombat);
    if (unit.body_.travel.remaining && !world.ended)
    {
        flags.add(MoverFlag.travelling);
        if (unit.body_.travel.forced)
            flags.add(MoverFlag.forced);
    }
    return flags;
}

private Self selfOf(const World world, UnitId who, uint handledRequest)
{
    const own = &world.unit(who);
    const limits = limitsOf(world, *own);
    const at = own.body_.position, speed = own.body_.velocity;
    Self self = {position: [at.x, at.y, at.z], velocity: [speed.x, speed.y, speed.z], forwardSpeed: limits.forward, backwardSpeed: limits.backward,
        flags: movementFlags(world, *own), facing: encodeFacing(own.body_.facing), handledRequest: handledRequest,
        remembers: own.body_.remembers, ledge: own.body_.ledge};
    const path = own.body_.travel;
    if (self.flags.has(MoverFlag.travelling))
        self.travel = [TravelState(path.serial, path.request, [path.velocity.x, path.velocity.y], path.remaining,
            path.wait, path.length, path.start, path.leap)];
    if (self.travel.length && path.brakes)
        self.flags.add(MoverFlag.brakes);
    return self;
}

void snapshots(const World world, UnitId who, const float[3] origin, uint now, const ref InputQueue queue, uint handledRequest,
    scope bool delegate(UnitId) @safe knows, scope void delegate(Snapshot) @safe send)
{
    auto self = selfOf(world, who, handledRequest);
    Mover[] movers;
    foreach (ref unit; world.units)
        if (unit.id != who && knows(unit.id))
            movers ~= Mover(idOf(unit.id), packedPosition(unit, origin), encodeFacing(unit.body_.facing), movementFlags(world, unit));
    enum most = 88;
    do
    {
        const part = movers.length < most ? movers.length : most;
        send(Snapshot(now, queue.lastInput, self, movers[0 .. part], queue.jumpSerial, queue.jumpsOpen));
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

/// One private report per forced boundary, always carrying the final body.
/// Public points contain only a pose. Each voluntary start retains its own request.
private void point(const World world, UnitId who, const ref Unit unit, const float[3] origin,
    uint now, ref Player player, Travel path, bool start, Vec3 position, Medium medium)
{
    if (path.forced && who == unit.id)
    {
        const queue = &player.inputs;
        player.send(who, ForcedOwner(now, path.serial, queue.lastInput, queue.jumpSerial,
            queue.jumpsOpen, selfOf(world, who, player.newestRequest)));
        return;
    }
    auto flags = movementFlags(world, unit);
    flags.remove(MoverFlag.travelling);
    flags.remove(MoverFlag.forced);
    if (start)
    {
        // It may have landed or left the ground in this very step
        flags.remove(MoverFlag.inAir);
        if (medium == Medium.air)
            flags.add(MoverFlag.inAir);
        flags.add(MoverFlag.travelling);
    }
    if (path.forced)
        flags.add(MoverFlag.forced);
    auto mover = Mover(idOf(unit.id), packed(position, origin), encodeFacing(unit.body_.facing), flags);
    auto report = TravelPoint(now, path.serial, mover);
    if (start && who == unit.id)
    {
        report.owner = [TravelStart(path.request, player.inputs.lastInput)];
        report.mover.position = packedPosition(unit, origin);
    }
    else if (start && unit.movingSerial == path.serial)
        report.tick--;
    player.send(who, report);
}

/// Only transitions in sight. A spawn already carries the current pose.
package void travelPoints(const World world, UnitId who, const float[3] origin, uint now,
    const Travel[] before, const bool[] appeared, ref Player player)
{
    foreach (i, ref unit; world.units)
    {
        if (!player.told[i].known || appeared[i])
            continue;
        Travel previous = before[i];
        foreach (ref launch; unit.travelStarts)
        {
            // The old path reached the new start before the handoff.
            if (previous.remaining)
                point(world, who, unit, origin, now, player, previous, false, launch.position, launch.medium);
            point(world, who, unit, origin, now, player, launch.path, true, launch.position, launch.medium);
            previous = launch.path;
        }
        if (previous.remaining && (!unit.body_.travel.remaining || world.ended))
            point(world, who, unit, origin, now, player, previous, false, unit.body_.position, unit.body_.medium);
    }
}

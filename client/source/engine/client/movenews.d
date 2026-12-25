/// What the server says about movement: where everybody is, and the player's own jumps and travel. Handlers of ClientState, which mixes them in.
module engine.client.movenews;

import engine.client.predict.snapshots : boundary, receiveOwner, remote;
import engine.core.time : Tick;
import engine.protocol;

package mixin template MoveNews()
{
    @Handles(State.inArea) void on(in Snapshot m)
    {
        if (m.tick < world.lastSnapshot || m.tick < world.area.tick)
            return;
        const at = heard(m.tick);
        // More than one packet can carry the movers of a single tick.
        if (m.tick > world.lastSnapshot)
            receiveOwner(world, m, at, map, movement);
        world.lastSnapshot = m.tick;
        foreach (ref mover; m.movers)
            remote(world, mover, at);
    }

    @Handles(State.inArea) void on(in ForcedOwner m)
    {
        if (m.tick >= world.area.tick && world.match.phase != MatchPhase.over)
            receiveOwner(world, m, heard(m.tick), map, movement);
    }

    @Handles(State.inArea) void on(in TravelPoint m)
    {
        if (m.tick >= world.area.tick && world.match.phase != MatchPhase.over)
            boundary(world, m, heard(m.tick));
    }

    @Handles(State.inArea) void on(in JumpResult m)
    {
        if (world.own && world.match.phase != MatchPhase.over)
            world.own.result(m);
    }

    @Handles(State.inArea) void on(in WatchedMoves m)
    {
        const at = Tick(m.tick);
        if (at > world.besideLatest)
            world.besideLatest = at;
        world.beside.heard(at, step);
        foreach (ref mover; m.movers)
            remote(world, mover, at);
    }
}

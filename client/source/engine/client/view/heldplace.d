/// The place that both sides fight for, in the client's own world, and the circles on the ground.
module engine.client.view.heldplace;

import engine.client.view.marks : markUnder;
import engine.core.math : Vec3, Vec4;
import engine.core.time : fromMs, Tick;
import engine.game.defs : ClassId;
import engine.game.holding : fullBar, Holding, nobody, objectiveOf;
import engine.game.space : canSee;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol.holding : PointState, Returning;
import engine.scene.frame : AssetId, GroundMark;

/// As the server last said it.
package void tellHeld(World world, UnitId own, const PointState point, const Returning way) @safe
{
    const row = objectiveOf(world);
    if (!row)
        return;
    world.holding = Holding.init;
    if (point.tick)
    {
        world.holding.at = typeof(world.holding.at)(point.at[0], point.at[1], point.at[2]);
        world.holding.holder = point.holder;
        world.holding.taker = point.taker;
        world.holding.bar = point.bar * fullBar(*row) / 255;
        const enough = fromMs(row.holdMs).count;
        foreach (percent; point.percent)
            world.holding.held ~= (percent * enough + 99) / 100;        // so that it is the same percent again
    }
    if (!own)
        return;
    auto unit = &world.unit(own);
    unit.returnsAt = !unit.alive && way.ms ? Tick(way.tick) + fromMs(way.ms) : Tick.init;
    unit.nextClass = !unit.alive && way.class_ && way.class_ != unit.class_.value ? ClassId(way.class_) : ClassId.init;
}

/// In the colour of whoever holds it, or white. Nothing where no place is held.
private GroundMark[] placeMark(const World world, ubyte side, AssetId picture, Vec4 mine, Vec4 theirs)
{
    const row = objectiveOf(world);
    if (!row)
        return null;
    const holder = world.holding.holder;
    return [markUnder(world.map, world.holding.at, row.radius, holder == nobody ? Vec4(1, 1, 1, 1) : holder == side ? mine : theirs, picture)];
}

/// The circle under the target, and of a place to hold. As in WoW, one's own unit has none. Colours are those of friends and enemies, width the one of a unit's circle.
package GroundMark[] marksOf(const World world, UnitId own, UnitId target, AssetId picture, const Vec4[2] colours, scope Vec3 delegate(UnitId) feet, scope float delegate(UnitId) width)
{
    const side = world.unit(own).side;
    auto place = placeMark(world, side, picture, colours[0], colours[1]);
    if (!target || target == own || !canSee(world, world.unit(own), world.unit(target)))
        return place;
    return place ~ [markUnder(world.map, feet(target), width(target), colours[world.unit(target).side != side], picture)];
}

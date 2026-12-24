/// What one player knows of the place that is held, and of their own way back to life.
module engine.server.pointnews;

import engine.core.time : Tick, Ticks, ticksPerSecond;
import engine.game.changing : classToBe, mayChange;
import engine.game.defs : ClassId;
import engine.game.holding : fullBar, objectiveOf, percentOf;
import engine.game.rounds : isBreak;
import engine.game.unit : Unit;
import engine.game.world : World;
import engine.protocol : PointState, Returning;
import engine.server.translate : fitting, msUntil;

package struct PointNews
{
    private enum quiet = Ticks(ticksPerSecond / 5);     /// between two news of the bar alone. Ours

    private PointState told;
    private bool isTold;
    private Tick toldAt, returns;
    private ClassId as;
    private bool may;

@safe:

    /// Whether there is something new to say of the place, and then what.
    bool changes(const World world, out PointState news)
    {
        const row = objectiveOf(world);
        if (!row)
            return false;
        const place = &world.holding;
        news = PointState(cast(uint) world.now.number, [place.at.x, place.at.y, place.at.z], place.holder, place.taker, cast(ubyte)(place.bar * 255 / fullBar(*row)));
        foreach (side; 0 .. place.held.length)
            news.percent ~= percentOf(world, cast(ubyte) side);
        const isOther = !isTold || news.holder != told.holder || news.taker != told.taker || news.percent != told.percent;
        if (!isOther && (news.bar == told.bar || world.now - toldAt < quiet && !world.ended))
            return false;
        told = news;
        isTold = true;
        toldAt = world.now;
        return true;
    }

    /// The same of the player's own unit. When it lives again they are told everything anew.
    bool changes(const World world, const ref Unit unit, out Returning news)
    {
        const waits = !unit.alive && unit.returnsAt.number && !isBreak(world);
        const now = waits ? unit.returnsAt : Tick.init, who = waits ? classToBe(unit) : ClassId.init, choice = mayChange(world, unit);
        if (now == returns && who == as && choice == may)
            return false;
        returns = now;
        as = who;
        may = choice;
        news = Returning(cast(uint) world.now.number, waits ? fitting!ushort(msUntil(returns, world.now)) : 0, as.value, may);
        return true;
    }
}

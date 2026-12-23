/// Computer players who fill the seats of a match that nobody else took.
module engine.server.computers;

import engine.core.random : Random;
import engine.game.defs : ClassId;
import engine.game.mind : Mind;
import engine.game.space : mayAttack;
import engine.game.step : Command;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.core.math : length;
import std.algorithm : any;

/// A class that a computer can play, and how to get somebody who does.
struct Opponent
{
    ClassId class_;
    Mind delegate(Random random) made;
}

package struct Computers
{
    private static struct Computer
    {
        UnitId unit;
        Mind mind;
    }

    private Computer[] all;

    void add(UnitId unit, Mind mind) @safe
    {
        all ~= Computer(unit, mind);
    }

    bool plays(UnitId unit) const @safe
    {
        return all.any!((ref const one) => one.unit == unit);
    }

    /// Their part of the next step. Each fights the nearest enemy who lives.
    void command(const World world, ref Command[] commands) @trusted
    {
        foreach (ref one; all)
        {
            const self = world.unit(one.unit);
            UnitId enemy;
            float nearest = float.infinity;
            foreach (ref unit; world.units)
            {
                const far = length(unit.body_.position - self.body_.position);
                if (unit.alive && mayAttack(self, unit) && far < nearest)
                {
                    nearest = far;
                    enemy = unit.id;
                }
            }
            if (self.alive && enemy)
                commands ~= one.mind.think(world, one.unit, enemy, true);
        }
    }
}

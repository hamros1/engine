/// Units of an area that a mind plays: whoever fills the seats of a match that nobody else took, and creatures.
module engine.server.computers;

import engine.core.random : Random;
import engine.game.defs : ClassId;
import engine.game.mind : Mind;
import engine.game.partner : Aim, Partner;
import engine.game.step : Command;
import engine.game.unit : UnitId;
import engine.game.world : World;
import std.algorithm : any;

/// A class that a computer can play, and how to get somebody who does.
struct Opponent
{
    ClassId class_;
    Mind delegate(Random random) made;
    bool isCreature;                /// only where rows bring it, never for an empty seat
    bool heals;                     /// only for a side where somebody fights already, and only one
}

package struct Computers
{
    private static struct Computer
    {
        UnitId unit;
        Partner partner;
        bool thought;                   /// before its first step nobody knows whom it will go for
    }

    private Computer[] all;

    void add(UnitId unit, Mind mind, Aim aim, UnitId ward) @safe
    {
        all ~= Computer(unit, Partner(true, mind, aim, ward));
    }

    bool plays(UnitId unit) const @safe
    {
        return all.any!((ref const one) => one.unit == unit);
    }

    /// Whom each goes for, or nobody.
    void eachAim(scope void delegate(UnitId unit, UnitId target) @safe tell) const @safe
    {
        foreach (ref one; all)
            tell(one.unit, one.partner.goesFor);
    }

    /// Those who go for nobody, and whom nobody has drawn into a fight.
    UnitId[] resting(const World world) const @safe
    {
        UnitId[] those;
        foreach (ref one; all)
            if (world.exists(one.unit) && !one.partner.goesFor && !world.unit(one.unit).inCombat && one.thought)
                those ~= one.unit;
        return those;
    }

    /// Their part of the next step. Whom each fights is decided as in Studio.
    void command(const World world, ref Command[] commands) @trusted
    {
        foreach (ref one; all)
            if (world.exists(one.unit))
            {
                commands ~= one.partner.think(world, one.unit);
                one.thought = true;
            }
    }
}

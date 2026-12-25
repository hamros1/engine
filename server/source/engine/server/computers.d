/// Units of an area that a mind plays: whoever fills the seats of a match that nobody else took, and creatures.
module engine.server.computers;

import engine.core.random : Random;
import engine.game.defs : ClassId;
import engine.game.mind : Mind;
import engine.game.partner : Aim, Partner;
import engine.game.step : Command;
import engine.game.unit : UnitId;
import engine.game.world : World;
import std.algorithm : any, remove;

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
        Mind delegate(ClassId) minds;       /// in a person's seat: a mind for whatever class it is
        ClassId class_;                     /// the one that the mind plays
        bool thought;                   /// before its first step nobody knows whom it will go for
    }

    private Computer[] all;

    void add(UnitId unit, Mind mind, Aim aim, UnitId ward) @safe
    {
        all ~= Computer(unit, Partner(true, mind, aim, ward));
    }

    /// Plays on for whoever has left this unit, which may be another class when it comes back to life.
    void take(UnitId unit, Mind delegate(ClassId) minds) @safe
    {
        if (plays(unit))
            return;                 // whoever left has not moved it since they came back
        Computer one = {unit: unit, partner: Partner(true), minds: minds};
        all ~= one;
    }

    /// Somebody plays it themselves again.
    void release(UnitId unit) @trusted
    {
        all = all.remove!(one => one.unit == unit);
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
        {
            if (!world.exists(one.unit))
                continue;
            const class_ = world.unit(one.unit).class_;
            if (one.minds && one.class_ != class_)
            {
                one.class_ = class_;
                one.partner = Partner(true, one.minds(class_));
            }
            commands ~= one.partner.think(world, one.unit);
            one.thought = true;
        }
    }
}

/// What those in an area show of themselves, clothes and deeds, and how the fight goes that may give them more. Mixed into Area, whose units it is about.
module engine.server.honouring;

package mixin template Honouring()
{
    import engine.game.world : Verdict;
    import engine.server.formclock : FormClock;
    import std.algorithm : countUntil;

@safe:

    /// From now on they wear this. Rising: the place of what they wear for the first time, or 0.
    package void wear(UnitId who, const uint[] looks, const uint[] colours, ubyte rising = 0)
    {
        observing.wear(who, looks, colours, rising);
    }

    /// And show this of their deeds.
    package void honour(UnitId who, const Deeds shown)
    {
        observing.honour(who, shown);
    }

    /// The fight of a mission.
    package ref const(FormClock) clock() const
    {
        return errand.clock;
    }

    /// How its mission has come out. That is decided one step before the area is over. Open also where there is none.
    package Verdict outcome() const
    {
        return errand.isOn ? errand.mission.outcome : Verdict.open;
    }

    /// How many parts of its mission are done, and of how many: the phases of its enemies, or its stages if it has no forms.
    package ubyte passed(out ubyte all) const
    {
        const plan = errand.mission.plan;
        all = plan.forms.length ? errand.clock.allPhases : cast(ubyte) plan.stages.length;
        return plan.forms.length ? errand.clock.phases : cast(ubyte) plan.stages.countUntil!((ref const one) => one.id == errand.mission.stage.id);
    }

    package Deeds shownOf(UnitId who) const { return observing.shownOf(who); }
}

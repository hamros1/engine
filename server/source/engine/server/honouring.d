/// What those in an area show of themselves, clothes and deeds, and how the fight goes that may give them more. Mixed into Area, whose units it is about.
module engine.server.honouring;

package mixin template Honouring()
{
    import engine.game.world : Verdict;
    import engine.server.formclock : FormClock;

@safe:

    /// From now on they wear this.
    package void wear(UnitId who, const uint[] looks)
    {
        observing.wear(who, looks);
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

    package Deeds shownOf(UnitId who) const { return observing.shownOf(who); }
}

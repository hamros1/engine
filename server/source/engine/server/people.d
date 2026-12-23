/// The people of an area whom nobody plays: they walk about, and answer whoever speaks to them.
module engine.server.people;

import engine.game.defs : ClassDef, MapId;
import engine.game.mapdata : MapDef, MapTables, standingAt;
import engine.game.people : mayTalk, PersonDef, Stroll, TalkDef, talkFor, TalkId;
import engine.game.step : Command;
import engine.game.unit : Body, UnitId;
import engine.game.world : World;
import std.algorithm : any;

/// One of them, as an area needs it.
struct PersonPlan
{
    PersonDef def;
    const(Body)[] stops;
    const(TalkDef)[] talks;                 /// also those of others
    ubyte side;
}

/// Whoever lives in the places, and what they say.
struct PeopleTables
{
    PersonDef[] people;
    TalkDef[] talks;
    // only because the others name their rows
    MapDef[] maps;
    ClassDef[] classes;

    PersonPlan[] on(MapId map, const MapTables places) @safe
    {
        PersonPlan[] plans;
        foreach (ref person; people)
            if (person.map == map)
            {
                Body[] stops;
                foreach (name; person.stops)
                    stops ~= standingAt(places, name);
                plans ~= PersonPlan(person, stops, talks);
            }
        return plans;
    }
}

package struct People
{
    private static struct Person
    {
        UnitId unit;
        const(PersonPlan)* plan;
        Stroll stroll;
    }

    private Person[] all;

@safe:

    void add(UnitId unit, const(PersonPlan)* plan)
    {
        all ~= Person(unit, plan, Stroll(plan.stops, plan.def.restMs, plan.def.listenMs));
    }

    size_t count() const
    {
        return all.length;
    }

    bool has(UnitId unit) const
    {
        return all.any!((ref const person) => person.unit == unit);
    }

    /// Whoever finds no way back is put there, before the step.
    void bringBack(World world)
    {
        Body stop;
        foreach (ref person; all)
            if (person.stroll.isLost(stop))
                world.unit(person.unit).body_ = stop;
    }

    /// Their part of the next step, as if somebody pressed the keys.
    void command(const World world, ref Command[] commands)
    {
        foreach (ref person; all)
            commands ~= Command(person.unit, typeof(Command.action)(person.stroll.next(world, world.unit(person.unit))));
    }

    /// What this one says to a player who has played so many matches, or nothing if they are too far away or no such person.
    TalkId answer(const World world, UnitId player, UnitId unit, uint played)
    {
        foreach (ref person; all)
            if (person.unit == unit && mayTalk(world, world.unit(player), world.unit(unit)))
            {
                person.stroll.hear(world, player);
                return talkFor(person.plan.talks, person.plan.def.id, played);
            }
        return TalkId.init;
    }
}

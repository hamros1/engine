/// The people of an area whom nobody plays: they walk about, and answer whoever speaks to them.
module engine.server.people;

import engine.core.math : length;
import engine.core.time : fromMs, Tick;
import engine.game.cast_ : whyNot;
import engine.game.defs : ClassDef, MapId, Stat;
import engine.game.events : CastFailure, Damaged, SpellLanded;
import engine.game.forms : buttonsOf;
import engine.game.mapdata : MapDef, MapTables, standingAt;
import engine.game.looks : LookDef;
import engine.game.people : mayTalk, PersonDef, PersonId, Stroll;
import engine.game.step : Command, UseSpell;
import engine.game.talks : MissionDef, TalkDef, TalkFacts, talkFor;
import engine.game.unit : Body, UnitId;
import engine.game.world : World;
import std.algorithm : any;
import std.sumtype : match;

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
    MissionDef[] missions;
    LookDef[] looks;

    PersonPlan[] on(MapId map, const MapTables places) @safe
    {
        PersonPlan[] plans;
        foreach (ref person; people)
            if (person.map == map)
            {
                Body[] stops;
                foreach (name; person.stops)
                    stops ~= standingAt(places, name);
                plans ~= PersonPlan(person, stops, talks, person.foe ? 1 : 0);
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
        Tick struck;                        /// a foe, the last time. What only goes on by itself does not count
        Tick due;                           /// of its next spell
        uint request;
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

    bool keeps(UnitId unit) const
    {
        return all.any!((ref const person) => person.unit == unit && person.plan.def.keeps);
    }

    /// Whoever finds no way back is put there, before the step. A foe is whole again and in its place when nobody has struck it for as long as a
    /// fight lasts. With several players it waits for all of them. As WoW's dummies, which TrinityCore lets forget a fight 5 s after the last blow, and not the last tick.
    void bringBack(World world)
    {
        enum float near = 0.3f;             // ours, yards
        Body stop;
        foreach (ref person; all)
        {
            if (person.plan.def.foe)
            {
                const unit = &world.unit(person.unit);
                stop = person.plan.stops[0];
                if (isStruck(world, person.unit))
                    person.struck = world.now;
                if (!unit.alive)
                    world.restore(person.unit, stop);
                else if (world.now - person.struck >= fromMs(world.rules.combat.pvpCombatMs)
                    && (unit.inCombat || unit.health < unit.stat(Stat.maxHealth) || length(unit.body_.position - stop.position) > near))
                    world.makeWhole(person.unit, stop);
            }
            else if (person.stroll.isLost(stop))
                world.unit(person.unit).body_ = stop;
        }
    }

    private static bool isStruck(const World world, UnitId unit)
    {
        return world.events.any!((ref const event) => event.match!(
            (const Damaged e) => e.target == unit && e.source != unit && !e.periodic,
            (const SpellLanded e) => e.target == unit && e.caster != unit && !e.triggered,
            (const _) => false));
    }

    /// Their part of the next step, as if somebody pressed the keys.
    void command(const World world, ref Command[] commands)
    {
        foreach (ref person; all)
            if (person.plan.def.foe)
                practise(world, person, commands);
            else
                commands ~= Command(person.unit, typeof(Command.action)(person.stroll.next(world, world.unit(person.unit))));
    }

    private static void practise(const World world, ref Person person, ref Command[] commands)
    {
        const unit = &world.unit(person.unit);
        const known = buttonsOf(world.rules, unit.class_, unit.level);
        if (!person.plan.def.restMs || !known.length || world.now < person.due || whyNot(world, *unit, known[0], unit.id, false) != CastFailure.none)
            return;
        person.due = world.now + fromMs(person.plan.def.restMs);
        commands ~= Command(unit.id, typeof(Command.action)(UseSpell(known[0], unit.id, ++person.request)));
    }

    /// What this one says to a player, or nothing if they are too far away or no such person.
    TalkDef answer(const World world, UnitId player, UnitId unit, const TalkFacts facts, bool declined)
    {
        foreach (ref person; all)
            if (person.unit == unit && mayAnswer(world, player, unit))
            {
                person.stroll.hear(world, player);
                return talkFor(person.plan.talks, person.plan.def.id, facts, declined);
            }
        return TalkDef.init;
    }

    /// Whether they stand near enough to each other. With a person: and the unit is that one.
    bool mayAnswer(const World world, UnitId player, UnitId unit, PersonId who = PersonId.init) const
    {
        return mayTalk(world, world.unit(player), world.unit(unit)) && (!who || all.any!((ref const person) => person.unit == unit && person.plan.def.id == who));
    }
}

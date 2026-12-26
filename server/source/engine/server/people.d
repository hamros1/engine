/// The people of an area whom nobody plays: they walk about, and answer whoever speaks to them.
module engine.server.people;

import engine.core.math : length;
import engine.core.time : fromMs, Tick;
import engine.game.cast_ : whyNot;
import engine.game.defs : ClassDef, DiminishingGroupDef, MapId, SpellDef, SpellTagDef, Stat;
import engine.game.events : CastFailure, Damaged, SpellLanded;
import engine.game.forms : buttonsOf;
import engine.game.mapdata : MapDef, MapTables, standingAt;
import engine.game.looks : LookDef;
import engine.game.objects : ObjectDef, ObjectPlan, ObjectsPlan;
import engine.game.people : mayTalk, PersonDef, PersonId, Stroll;
import engine.game.remarks : problemOf, RemarkDef;
import engine.game.space : canSee, distance, isClear;
import engine.game.step : Command, UseSpell;
import engine.game.talks : ConditionDef, Mark, MissionDef, TalkDef, TalkFacts, TalkId, TalkOptionDef, TalkRows;
import engine.game.talentdefs : TalentDef, TalentRowDef;
import engine.game.unit : Body, UnitId;
import engine.game.world : World;
import std.algorithm : any, filter;
import std.array : array;
import std.sumtype : match;

/// The look that is their own body.
package uint[] bodyOf(const ref PersonDef person) @safe
{
    return person.look ? [person.look.value] : null;
}

/// One of them, as an area needs it.
struct PersonPlan
{
    PersonDef def;
    const(Body)[] stops;
    TalkRows talks;                         /// also those of others
    ubyte side;
    const(RemarkDef)[] remarks;             /// theirs

    /// Null, or what is wrong with the rows.
    string problem() const @safe
    {
        foreach (ref row; remarks)
            if (const wrong = problemOf(row, talks))
                return wrong;
        return talks.problem;
    }
}

/// Whoever lives in the places, and what they say.
struct PeopleTables
{
    PersonDef[] people;
    TalkDef[] talks;
    ConditionDef[] conditions;
    TalkOptionDef[] talkOptions;
    MissionDef[] missions;
    ObjectDef[] objects;
    RemarkDef[] remarks;
    // only because the others name their rows
    MapDef[] maps;
    ClassDef[] classes;
    LookDef[] looks;
    TalentRowDef[] talentRows;
    TalentDef[] talents;
    SpellDef[] spells;
    SpellTagDef[] tags;
    DiminishingGroupDef[] diminishingGroups;

    PersonPlan[] on(MapId map, const MapTables places) @safe
    {
        PersonPlan[] plans;
        foreach (ref person; people)
            if (person.map == map)
            {
                Body[] stops;
                foreach (name; person.stops)
                    stops ~= standingAt(places, name);
                plans ~= PersonPlan(person, stops, TalkRows(conditions, talks, talkOptions, missions), person.foe ? 1 : 0,
                    remarks.filter!((ref const row) => row.person == person.id).array.dup);
            }
        return plans;
    }

    ObjectsPlan thingsOn(MapId map, const MapTables places) @safe
    {
        ObjectPlan[] all;
        foreach (ref row; objects)
            if (row.map == map)
                all ~= ObjectPlan(row, standingAt(places, row.place));
        return ObjectsPlan(all, TalkRows(conditions, talks, talkOptions, missions));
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

    /// Whether somebody who forges clothes is near enough to them.
    bool areForgingFor(const World world, UnitId player) const
    {
        return all.any!((ref const person) => person.plan.def.forges && mayTalk(world, world.unit(player), world.unit(person.unit)));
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

    /// What they say, or nothing if this is no such person.
    TalkRows rowsOf(UnitId unit) const
    {
        foreach (ref person; all)
            if (person.unit == unit)
                return person.plan.talks;
        return TalkRows.init;
    }

    /// Who has a mission for whoever these facts are about.
    void eachMark(const TalkFacts facts, scope void delegate(UnitId unit, Mark mark) @safe tell) const
    {
        foreach (ref person; all)
            if (const mark = person.plan.talks.markOf(person.plan.def.id, facts))
                tell(person.unit, mark);
    }

    /// What one of them says to a player who is near, unasked. May says whether they want to hear it.
    TalkId remark(const World world, UnitId player, const TalkFacts facts, scope bool delegate(TalkId talk) @safe may, out UnitId speaker)
    {
        const unit = &world.unit(player);
        if (!unit.alive || unit.inCombat)
            return TalkId.init;
        foreach (ref person; all)
            foreach (ref row; person.plan.remarks)
                if (distance(world.unit(person.unit), *unit) <= row.within && person.plan.talks.hold(row.conditions, facts) && may(row.talk)
                    && canSee(world, world.unit(person.unit), *unit) && isClear(world, world.unit(person.unit), *unit))
                {
                    speaker = person.unit;
                    if (row.stops)
                        person.stroll.hear(world, player);
                    return row.talk;
                }
        return TalkId.init;
    }

    /// What this one says to a player, or nothing if they are too far away or no such person.
    TalkId answer(const World world, UnitId player, UnitId unit, const TalkFacts facts)
    {
        foreach (ref person; all)
            if (person.unit == unit && mayAnswer(world, player, unit))
            {
                person.stroll.hear(world, player);
                return person.plan.talks.greeting(person.plan.def.id, facts).id;
            }
        return TalkId.init;
    }

    /// Whether they stand near enough to each other. With a person: and the unit is that one.
    bool mayAnswer(const World world, UnitId player, UnitId unit, PersonId who = PersonId.init) const
    {
        return mayTalk(world, world.unit(player), world.unit(unit)) && (!who || all.any!((ref const person) => person.unit == unit && person.plan.def.id == who));
    }
}

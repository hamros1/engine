/// Ours. Somebody who comes to help a creature in one of its phases, and what the creature does when nobody has felled them in time.
module engine.game.helpers;

import engine.core.math : Vec3;
import engine.core.table : Key, MaxLength, Numbered, Optional, Ref, Table;
import engine.core.time : fromMs, Tick;
import engine.game.defs : ClassDef, ClassId, SpellDef, SpellId, Stat;
import engine.game.encounter : Encounter, EncounterPhaseDef;
import engine.game.events : Outcome;
import engine.game.heal : heal;
import engine.game.presence : betweenSteps;
import engine.game.sweep : sweep;
import engine.game.unit : Body, UnitId;
import engine.game.world : World;
import std.algorithm : remove;
import std.math : cos, sin;

@Table("encounter_helpers") struct EncounterHelperDef
{
    @Key @Numbered uint id;
    @Ref!EncounterPhaseDef uint phase;
    @Ref!ClassDef ClassId class_;   /// a creature with rows of its own
    @MaxLength(24) string name;
    uint afterMs;                   /// after the clock of the phase has begun
    float beside = 0;               /// yards to the left of whom it helps
    uint limitMs;                   /// after so long it goes, if it still stands
    @Ref!SpellDef SpellId late;     /// and whom it helps uses this on itself
    ubyte healPercent;              /// and gets back so much of its health
    ubyte fromForm, toForm;         /// as in encounter_phases
}

/// All helpers of one fight. Whoever runs it has them brought and taken away, since a unit comes and goes only between two steps.
struct Helpers
{
    private static struct Helper
    {
        UnitId unit, whom;
        SpellId late;
        ubyte healPercent;
        Tick until;
        bool isLate;                /// the time is up, and whom it helps is about to use that spell
    }

    private Helper[] all;

@safe:

    /// Before each step, for each creature. Bring gives back the unit that has come, with a mind of its own.
    void update(World world, UnitId whom, Encounter mind, scope UnitId delegate(const EncounterHelperDef row, Body place) @safe bring, scope void delegate(UnitId) @safe send)
    {
        if (world.ended)
            return;
        foreach (row; mind.takeCalls(world))
        {
            const who = bring(row, besides(world, whom, row.beside));
            world.unit(who).helps = whom;
            all ~= Helper(who, whom, row.late, row.healPercent, world.now + fromMs(row.limitMs));
        }
        for (size_t i = 0; i < all.length;)
        {
            const one = all[i];
            const stands = world.exists(one.unit) && world.unit(one.unit).alive, fights = world.exists(whom) && world.unit(whom).alive;
            const goes = one.isLate && Encounter.wentOff(world, world.unit(whom), one.late);
            if (one.whom != whom || stands && fights && !goes)
            {
                if (one.whom == whom && !one.isLate && world.now >= one.until)
                {
                    all[i].isLate = true;
                    mind.owe(one.late);
                }
                i++;
                continue;
            }
            all = all.remove(i);
            if (!stands)
            {
                if (one.isLate)
                    mind.owe(SpellId.init);     // felled in the last moment
                continue;
            }
            send(one.unit);
            if (!fights)
                continue;
            auto unit = &world.unit(whom);
            betweenSteps(world, { heal(world, whom, *unit, one.late, unit.stat(Stat.maxHealth) * one.healPercent / 100, Outcome.hit, false); });
        }
    }

    /// On this side of a wall, and looking the same way.
    private static Body besides(const World world, UnitId whom, float yards)
    {
        const from = world.unit(whom).body_;
        Body place = {position: sweep(world.map, world.rules.movement, from.position, from.position + Vec3(-sin(from.facing), cos(from.facing), 0) * yards).end, facing: from.facing};
        return place;
    }
}

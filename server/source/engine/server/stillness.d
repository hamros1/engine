/// Who takes part in a fight, and who only stands there. Looks at each step of an area that gives something. PLANS.md, section 70.
module engine.server.stillness;

import engine.core.time : fromMs, Tick, Ticks, toMs;
import engine.game.auras : hasAura;
import engine.game.defs : AuraKind, SpellId;
import engine.game.rounds : isBreak;
import engine.game.unit : place, Unit, UnitId;
import engine.game.world : World;
import engine.server.levelrows : ExperienceRulesDef;

package struct Stillness
{
    private static struct One
    {
        Tick acted;                         /// when its last ability let it use another
        SpellId last;
        uint steps;                         /// of this slice
        bool hasActed;                      /// in this slice
        uint slices, active;
        ulong held;                         /// steps in which it could use nothing
        ulong alive;                        /// steps
    }

    private One[] all;                      /// by unit
    private Tick seen;                      /// the last step

@safe:

    /// After each step of the area. While it waits for everybody or counts down no step is made, and nothing here is counted either.
    void follow(const World world, const ExperienceRulesDef rules)
    {
        if (world.now == seen)
            return;
        seen = world.now;
        all.length = world.units.length;
        const isOff = isBreak(world);
        foreach (i, ref unit; world.units)
        {
            auto one = &all[i];
            // a cast that has begun is an ability too, however long it takes
            const uses = unit.globalCooldownEnds > one.acted || unit.lastUsed != one.last || unit.isCasting;
            one.acted = unit.globalCooldownEnds;
            one.last = unit.lastUsed;
            if (isOff || !unit.alive || unit.gone)
                continue;                   // nobody can do anything
            one.alive++;
            one.hasActed |= uses;
            if (!uses && isHeld(world, unit))
            {
                one.held++;                 // it is not their fault, so the slice waits
                continue;
            }
            if (++one.steps >= fromMs(rules.sliceMs).count)
            {
                one.slices++;
                one.active += one.hasActed;
                one.steps = 0;
                one.hasActed = false;
            }
        }
    }

    private static bool isHeld(const World world, const ref Unit unit)
    {
        return hasAura(world, unit, AuraKind.stun) || hasAura(world, unit, AuraKind.pacifySilence) || hasAura(world, unit, AuraKind.silence);
    }

    /// To the end of the fight. The slice that it cut short counts only for whoever did something in it.
    bool stoodStill(UnitId who, const ExperienceRulesDef rules) const
    {
        if (who.place > all.length)
            return true;
        const one = &all[who.place - 1];
        const active = one.active + one.hasActed, slices = one.slices + one.hasActed;
        if (!active)
            return slices || one.steps >= one.held;     // it was over so soon, or they were held for most of it
        return active * 100 < slices * rules.activePercent;
    }

    uint aliveMs(UnitId who) const
    {
        return who.place > all.length ? 0 : cast(uint) toMs(Ticks(all[who.place - 1].alive));
    }
}

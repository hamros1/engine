/// Who takes part in a fight, and who only stands there. Looks at each step of an area that gives something. PLANS.md, section 70.
module engine.server.stillness;

import engine.core.math : length, Vec3;
import engine.core.time : fromMs, Tick, Ticks, toMs;
import engine.game.defs : SpellId;
import engine.game.rounds : isBreak;
import engine.game.unit : place, Unit, UnitId;
import engine.game.world : World;
import engine.server.levelrows : ExperienceRulesDef;

package struct Stillness
{
    private static struct One
    {
        Vec3 at;
        bool isThere;                       /// at is where it stood a step ago
        Tick acted;                         /// when its last ability let it use another
        SpellId last;
        float yards = 0;                    /// on foot, in this slice
        uint steps;                         /// of this slice
        bool hasActed;                      /// in this slice
        bool hasEverActed;
        uint slices, active;
        ulong alive;                        /// steps
    }

    private One[] all;                      /// by unit

@safe:

    /// After each step.
    void follow(const World world, const ExperienceRulesDef rules)
    {
        all.length = world.units.length;
        const isOff = isBreak(world);
        foreach (i, ref unit; world.units)
        {
            auto one = &all[i];
            const uses = unit.globalCooldownEnds > one.acted || unit.lastUsed != one.last;
            one.acted = unit.globalCooldownEnds;
            one.last = unit.lastUsed;
            if (isOff || !unit.alive || unit.gone)
            {
                one.isThere = false;        // nobody can do anything, and the way back is no walk
                continue;
            }
            if (one.isThere && unit.body_.direction != Vec3.init)
                one.yards += (unit.body_.position - one.at).length;
            one.at = unit.body_.position;
            one.isThere = true;
            one.hasActed |= uses;
            one.hasEverActed |= uses;
            one.alive++;
            if (++one.steps >= fromMs(rules.sliceMs).count)
                close(*one, rules);
        }
    }

    private static void close(ref One one, const ExperienceRulesDef rules)
    {
        one.slices++;
        one.active += one.hasActed || one.yards >= rules.sliceYards;
        one.steps = 0;
        one.yards = 0;
        one.hasActed = false;
    }

    /// To the end of the fight. The slice that it cut short counts only for whoever did something in it.
    bool stoodStill(UnitId who, const ExperienceRulesDef rules) const
    {
        if (who.place > all.length)
            return true;
        const one = &all[who.place - 1];
        const last = one.steps && (one.hasActed || one.yards >= rules.sliceYards);
        return !one.hasEverActed || (one.active + last) * 100 < (one.slices + last) * rules.activePercent;
    }

    uint aliveMs(UnitId who) const
    {
        return who.place > all.length ? 0 : cast(uint) toMs(Ticks(all[who.place - 1].alive));
    }
}

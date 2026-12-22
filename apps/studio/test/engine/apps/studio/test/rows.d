/// What the rows say, for tests about something else than the numbers. Each number is checked by hand once: running, growths and
/// Harden in growths.d, Strain in strain.d, both Lunges in lunge.d, Dash in dash.d, and the rest in livingweapon.d.
module engine.apps.studio.test.rows;

import engine.apps.studio.test.online : Pair;
import engine.core.time : fromMs, ticksPerSecond;
import engine.game.cast_ : timesOf;
import engine.game.defs : Power, SpellId;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.scene.frame : Frame;
import std.math : ceil;

package uint stepsOf(uint ms)
{
    return cast(uint) fromMs(ms).count;
}

/// The wind-up as this unit would begin it now, with its haste and stacks.
package uint castMs(const World w, UnitId who, SpellId spell)
{
    return timesOf(w, w.unit(who), w.rules.spell(spell)).castMs;
}

package uint castSteps(const World w, UnitId who, SpellId spell)
{
    return stepsOf(castMs(w, who, spell));
}

package uint cooldownSteps(const World w, SpellId spell)
{
    const def = w.rules.spell(spell);
    return stepsOf(def.maxUses ? def.rechargeMs : def.cooldownMs);      // from one stored use to the next
}

/// Of its aura, or of the lock after an interrupt.
package uint lastingSteps(const World w, SpellId spell)
{
    return stepsOf(w.rules.spell(spell).durationMs);
}

/// Whole growths left of a full pool once these are paid.
package int growthsLeft(const World w, SpellId[] paid...)
{
    int left = w.rules.powers[Power.growths].maximum;
    foreach (spell; paid)
        left -= w.rules.spell(spell).cost;
    return left;
}

/// What a full pool of growths absorbs.
package int hardenFull(const World w)
{
    return cast(int)(w.rules.powers[Power.growths].maximum * w.rules.effectsOf(SpellId(62))[0].perPowerPoint);
}

/// Yards ahead in this many steps.
package float ran(const World w, uint steps)
{
    return w.rules.movement.runSpeed * steps / ticksPerSecond;
}

/// Yards that Dash covers in one whole step, and the steps that all of it takes. The last can be a part of one.
package float dashStep(const World w)
{
    return w.rules.effectsOf(SpellId(70))[0].travelSpeed / ticksPerSecond;
}

package uint dashSteps(const World w)
{
    return cast(uint) ceil(w.rules.effectsOf(SpellId(70))[0].travelDistance / dashStep(w) - 0.0001f);
}

/// Impale from the melee's main hand with this roll, on a target with 2,326 armour. The formula is worked out in livingweapon.d.
package int impaleHit(const World w, int roll, bool critical)
{
    const bonus = w.rules.effectsOf(SpellId(55))[0].min;
    return cast(int)((roll + 4677 / 14.0 * 2.4 + bonus) * (critical ? 1.5 : 1) * 0.86752855);
}

/// Points of Strain that a round begins with.
package int strainAtStart(const World w)
{
    return w.rules.tables.powerGains[0].atStart;
}

/// Vertices of the growths and the Strain that everybody shows, measured before anybody casts.
package size_t drawnAtRest(Pair pair, size_t window = 0)
{
    Frame frame;
    pair.windows[window].show(frame, null, 16f / 9);
    // Four growths on each. From 50 Strain also a glow of 32 sectors and four tendrils, and at 75 more.
    const strain = strainAtStart(pair.connections[window].view.world);
    if (strain >= 50 && strain < 75)
        assert(frame.effects.length == (4 + 4) * 24 + 32 * 9 + 4 * 279);
    return frame.effects.length;
}

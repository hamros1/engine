/// What the rows say, for tests about something else than the numbers. Each number is checked by hand once: running, growths and
/// Harden in growths.d, Strain in strain.d, both Lunges in lunge.d, Dash in dash.d, and the rest in livingweapon.d.
module engine.apps.studio.test.rows;

import engine.apps.studio.test.online : Pair;
import engine.assets.content : Content;
import engine.core.time : fromMs, ticksPerSecond;
import engine.game.cast_ : timesOf;
import engine.game.collision : CollisionMap;
import engine.game.defs : ChoiceMoment, Power, SpellFlag, SpellId, Stat, Tables;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.rules : Rules;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.scene.frame : Frame;
import std.math : ceil;

/// The same rows without the few percent by which hits differ, so that a hit can be worked out by hand. The difference itself is tested in even.d.
package Tables even(Tables tables, bool misses = false)
{
    tables = oneFight(tables);
    tables.combatRules[0].hitSpread = 0;
    if (misses)         // what happens then still has to be right, although nobody misses by our own rows
        tables.combatRules[0].meleeMiss = tables.combatRules[0].spellMiss = 100;
    return tables;
}

/// Those rows as rules, and the court, read once for all tests of a thread. Nobody changes them: who needs rows of their own calls even.
package const(Rules) evenRules(bool misses = false)
{
    static Rules[2] kept;
    if (!kept[misses])
        kept[misses] = new Rules(even(Content.named("../..", "free").load!Tables, misses));
    return kept[misses];
}

package const(CollisionMap) court()
{
    static CollisionMap kept;
    if (!kept)
        kept = buildCollision(Content.named("../..", "free").at.load!MapTables);
    return kept;
}

/// The same rows with one fight for a match, without rounds and the break before them, for tests of something else. Rounds are tested in the modules whose
/// names begin so.
package Tables oneFight(Tables tables)
{
    foreach (ref row; tables.matchModes)
        row.roundsToWin = row.breakMs = row.pauseMs = 0;
    return tables;
}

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

/// The same on this unit, whose Control makes it longer or shorter if it holds or slows them.
package uint heldSteps(const World w, UnitId who, SpellId spell)
{
    return cast(uint)(lastingSteps(w, spell) * (1 - w.unit(who).stat(Stat.holdResist) / 100));
}

/// Whole growths left of a full pool once these are paid.
package int growthsLeft(const World w, SpellId[] paid...)
{
    int left = w.rules.powers[Power.growths].maximum;
    foreach (spell; paid)
        left = w.rules.spell(spell).flags.has(SpellFlag.usesAllPower) ? 0 : left - w.rules.spell(spell).cost;
    return left;
}

/// What a full pool of growths absorbs.
package int hardenFull(const World w)
{
    return cast(int)(w.rules.powers[Power.growths].maximum * w.rules.effectsOf(SpellId(62))[0].perPowerPoint);
}

/// Yards ahead in this many steps. Each point of Speed is 2%.
package float ran(const World w, uint steps, UnitId who = UnitId(1))
{
    return w.rules.movement.runSpeed * (1 + w.unit(who).stat(Stat.runBonus) / 100) * steps / ticksPerSecond;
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

/// Impale with four Growths and a Force of 6: 72,800. And half as much again on whoever is stunned or thrown.
package int impaleHit(const World w, bool critical = false)
{
    const blow = w.rules.effectsOf(SpellId(55))[0];
    return cast(int)((blow.min + 4 * blow.perPowerPoint) * 1.04 * (critical ? 2 : 1));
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

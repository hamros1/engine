/// Owner-only timers. A cast answer can report readiness without reporting the store.
module engine.server.cooldowns;

import engine.core.time : Tick;
import engine.game.cast_ : cooldownEnds, freeFrom;
import engine.game.auras : hasAura;
import engine.game.defs : AuraKind, SpellFlag, SpellId;
import engine.game.habits : isShown;
import engine.game.unit : Stored, Unit, UnitId;
import engine.game.uses : mostUses, stored;
import engine.game.world : World;
import engine.protocol.messages : Cooldown, OpenCooldowns;
import engine.server.translate : idOf, msUntil;
import std.algorithm : filter;
import std.array : array;

package struct Timers
{
    private Tick[SpellId] ready;
    private Stored[SpellId] uses;

    uint answer(const World world, const ref Unit unit, SpellId spell) @safe
    {
        ready[spell] = freeFrom(world, unit, spell);
        return msUntil(ready[spell], world.now);
    }

    /// An enemy is told cooldowns only: not when a locked school is free again.
    Cooldown[] changes(const World world, const ref Unit unit, const SpellId[] spells, bool toEnemy = false) @safe
    {
        Cooldown[] list;
        foreach (id; spells)
        {
            const spell = world.rules.spell(id);
            const free = toEnemy ? cooldownEnds(world, unit, spell) : freeFrom(world, unit, id);
            const old = ready.get(id, Tick.init);
            const changed = old != free && (free > world.now || old > world.now);
            const left = stored(unit, spell);
            // Of a single use that was never spent there is nothing to say.
            const news = id in uses ? uses[id] != left : left.count != 1 || mostUses(unit, spell) != 1;
            if (changed || spell.maxUses && news)
            {
                list ~= Cooldown(id.value, msUntil(free, world.now), left.count, msUntil(left.next, world.now));
                uses[id] = left;
            }
            ready[id] = free;
        }
        return list;
    }
}

/// The cooldowns of enemies who show theirs. Whoever is out of sight is told anew when they come back.
package struct OpenTimers
{
    private Timers[uint] told;      /// by unit

    /// Another one stands there now, though it has the same number.
    void forget(UnitId unit) @safe
    {
        told.remove(unit.value);
    }

    OpenCooldowns[] changes(const World world, UnitId who, scope bool delegate(UnitId) @safe knows,
        scope const(SpellId)[] delegate(UnitId) @safe spellsOf) @safe
    {
        OpenCooldowns[] news;
        foreach (ref unit; world.units)
        {
            uint number = unit.id.value;
            if (unit.side == world.unit(who).side || !knows(unit.id) || !hasAura(world, unit, AuraKind.revealed))
            {
                told.remove(number);
                continue;
            }
            auto timers = number in told ? told[number] : Timers.init;
            const list = timers.changes(world, unit, spellsOf(unit.id).filter!(id => isShown(world, unit, id)).array, true);
            told[number] = timers;
            if (list.length)
                news ~= OpenCooldowns(cast(uint) world.now.number, idOf(unit.id), list.dup);
        }
        return news;
    }
}

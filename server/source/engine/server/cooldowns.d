/// Owner-only timers. A cast answer can report readiness without reporting the store.
module engine.server.cooldowns;

import engine.core.time : Tick;
import engine.game.cast_ : freeFrom;
import engine.game.defs : SpellId;
import engine.game.unit : Stored, Unit;
import engine.game.uses : mostUses, stored;
import engine.game.world : World;
import engine.protocol.messages : Cooldown;
import engine.server.translate : msUntil;

package struct Timers
{
    private Tick[SpellId] ready;
    private Stored[SpellId] uses;

    uint answer(const World world, const ref Unit unit, SpellId spell) @safe
    {
        ready[spell] = freeFrom(world, unit, spell);
        return msUntil(ready[spell], world.now);
    }

    Cooldown[] changes(const World world, const ref Unit unit, const SpellId[] spells) @safe
    {
        Cooldown[] list;
        foreach (id; spells)
        {
            const free = freeFrom(world, unit, id);
            const old = ready.get(id, Tick.init);
            const changed = old != free && (free > world.now || old > world.now);
            const spell = world.rules.spell(id);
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

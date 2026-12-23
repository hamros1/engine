/// Ours. A place that lasts only as long as nobody strikes its owner hard. After Fujitora, whose hold broke when a blow disturbed him.
module engine.game.snapping;

import engine.game.auras : removeAuras;
import engine.game.defs;
import engine.game.events : AuraEnd;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : canFind, filter;
import std.array : array;

@safe:

/// This unit has just lost so much health in one blow. What its places have laid on others goes with them, but not a stun that came before.
void snap(World world, const ref Unit owner, int lost)
{
    const id = owner.id;
    const share = lost * 100.0 / owner.stat(Stat.maxHealth);
    uint[] broken;
    foreach (ref zone; world.zones)
    {
        const def = world.rules.zone(zone.def);
        if (zone.owner == id && def.breaksAt && share >= def.breaksAt)
            broken ~= zone.id;
    }
    foreach (gone; broken)
    {
        const at = world.zones.filter!(zone => zone.id == gone).front;
        const laid = world.rules.zone(at.def).enemySpell;
        world.zones = world.zones.filter!(zone => zone.id != gone).array;
        if (laid)
            foreach (ref unit; world.units)
                removeAuras(world, unit, AuraEnd.broken, (const ref aura) => aura.spell == laid && aura.caster == id);
    }
}

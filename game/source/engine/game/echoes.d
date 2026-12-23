/// Ours. What somebody has left standing, and which strikes when its owner does.
module engine.game.echoes;

import engine.core.math : length, Vec3;
import engine.game.defs;
import engine.game.launch : trigger;
import engine.game.modifiers : shareTag;
import engine.game.space : mayAttack;
import engine.game.unit;
import engine.game.world : World;

@safe:

/// The owner has just used this spell on the target. From there it must be near enough, and in sight.
void echo(World world, ref Unit owner, const ref SpellDef spell, UnitId target)
{
    if (!spell.tags.length || !world.exists(target))
        return;
    foreach (zone; world.zones.dup)
    {
        const def = world.rules.zone(zone.def);
        if (zone.owner != owner.id || !def.echoSpell || !shareTag(def.echoes, spell.tags) || !mayAttack(owner, world.unit(target)))
            continue;
        const up = Vec3(0, 0, world.rules.movement.bodyHeight), there = world.unit(target).body_.position;
        if (length(there - zone.at) > world.rules.spell(def.echoSpell).range || !world.map.isClear(zone.at + up, there + up))
            continue;
        const stands = owner.body_.position;
        owner.body_.position = zone.at;         // whatever asks from where it comes finds it there
        trigger(world, owner, def.echoSpell, target);
        owner.body_.position = stands;
    }
}

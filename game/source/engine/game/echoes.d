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

/// Does what stands there strike this target too? The client asks the same before it draws the shot.
bool firesAlong(const World world, const ref SpellZoneDef def, Vec3 at, const ref SpellDef spell, UnitId target)
{
    if (!def.echoSpell || !shareTag(def.echoes, spell.tags))
        return false;
    const up = Vec3(0, 0, world.rules.movement.bodyHeight), there = world.unit(target).body_.position;
    return length(there - at) <= world.rules.spell(def.echoSpell).range && world.map.isClear(at + up, there + up);
}

/// The owner has just used this spell on the target. From there it must be near enough, and in sight.
void echo(World world, ref Unit owner, const ref SpellDef spell, UnitId target)
{
    if (!spell.tags.length || !world.exists(target))
        return;
    foreach (zone; world.zones.dup)
    {
        const def = world.rules.zone(zone.def);
        if (zone.owner != owner.id || !firesAlong(world, def, zone.at, spell, target) || !mayAttack(owner, world.unit(target)))
            continue;
        const stands = owner.body_.position;
        owner.body_.position = zone.at;         // whatever asks from where it comes finds it there
        trigger(world, owner, def.echoSpell, target);
        owner.body_.position = stands;
    }
}

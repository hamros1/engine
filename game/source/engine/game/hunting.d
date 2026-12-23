/// Ours. A missile that runs over the ground after its target, a little faster than people do.
module engine.game.hunting;

import engine.core.math : length, Vec3;
import engine.core.time : ticksPerSecond;
import engine.game.events : Outcome;
import engine.game.world : Projectile, World;

@safe:

enum float bites = 1.5f;        /// yards from middle to middle

/// Its next stride. It has arrived when it bites, and misses when a wall or a dash has shaken it off, or its time is over.
void hunt(World world, ref Projectile shot)
{
    const spell = world.rules.spell(shot.spell);
    if (!spell.huntsMs)
        return;
    const target = &world.unit(shot.target);
    const up = Vec3(0, 0, world.rules.movement.bodyHeight), way = target.body_.position - shot.from;
    const gap = length(way), stride = spell.projectileSpeed / ticksPerSecond;
    const shaken = target.body_.travel.remaining && !target.body_.travel.forced;
    if (shaken || shot.arrives <= world.now || !world.map.isClear(shot.from + up, shot.from + way * (gap > stride ? stride / gap : 1) + up))
    {
        shot.impact.outcome = Outcome.miss;
        shot.arrives = world.now;
        return;
    }
    if (gap > stride)
        shot.from = shot.from + way / gap * stride;
    if (gap - stride <= bites)
        shot.arrives = world.now;
}

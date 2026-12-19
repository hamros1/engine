/// The marker chooses the hand. Only the server can say whether the missile hit.
module engine.client.view.missile;

import engine.client.view.attachments : Points;
import engine.client.view.moves : Moves;
import engine.client.view.visuals : KitEffectDef;
import engine.client.view.stage : Stage, Strike;
import engine.core.time : ticksPerSecond;
import engine.game.defs : SpellId;
import engine.game.events : CastLaunched;
import engine.game.launch : flightTime;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.core.math : Vec3, normalized, length, dot;
import std.algorithm : max, min;
import std.math : sqrt;

/// The result deadline uses the game's launch distance. The picture follows the moving target.
package double flightSeconds(const World world, CastLaunched shot)
{
    if (!shot.target || shot.target == shot.caster)
        return 0;
    const ticks = flightTime(world, world.rules.spell(shot.spell), shot.caster, shot.target);
    return double(ticks.count) / ticksPerSecond;
}

/// Results have no strike number. On the ordered stream a new launch can overtake
/// an overdue result's grace period, especially when the second trip is shorter.
package void retireOverdue(Strike[] previous, CastLaunched shot)
{
    foreach (ref s; previous)
        if (s.confirmed && !s.hit.target && s.spell == shot.spell && s.target == shot.target && s.remaining <= Stage.longest)
            s.remaining = 0;
}

struct Missile
{
    UnitId source, target;
    SpellId spell;
    const(KitEffectDef)* row;
    uint strike;
    string release;
    Vec3 at, direction;
    float speed = 0, elapsed = 0, fade = 1;
    bool missed;
    private float past = 0;

    bool follows(UnitId id, const ref Strike s) const
    {
        return source == id && target == s.target && spell == s.spell && strike == s.number;
    }

    bool arrange(const Moves moves)
    {
        source = moves.now(source);
        target = moves.now(target);
        return source && target;
    }

    bool advance(const World world, const Points[] points, float seconds)
    {
        if (!target || world.ended || !world.unit(target).alive)
            return false;
        const to = points[target.value - 1].chest;
        if (!speed)
        {
            elapsed += seconds;
            if (!release.length && elapsed < 2) // WoW UpdateDisplay, 2 s fallback
                return true;
            const from = points[source.value - 1];
            at = release == "releaseLeft" ? from.leftHand : release == "releaseChest" ? from.chest : from.hand;
            const base = world.rules.spell(spell).projectileSpeed;
            const yards = max(length(to - at), world.rules.combat.projectileDistanceMin);
            const left = yards / base - elapsed;
            speed = left > 0 ? min(2 * base, yards / left) : 2 * base;
            direction = normalized(to - at);
            return true;
        }
        const travel = seconds * speed;
        if (missed)
        {
            // The result can arrive well before contact. Clear the target before fading.
            const remaining = max(0, dot(to - at, direction));
            at += direction * travel;
            past += max(0, travel - remaining);
            fade = max(0, 1 - past / (row.length + row.trailLength));
            return fade > 0;
        }
        // Aim ahead by half the target velocity (UpdateImpactPos).
        const delta = to - at;
        Vec3 velocity = world.unit(target).body_.velocity;
        if (length(velocity) > speed)
            velocity = normalized(velocity) * speed;
        velocity *= 0.5f;
        const a = speed * speed - dot(velocity, velocity);
        const b = dot(delta, velocity);
        const lead = (b + sqrt(b * b + a * dot(delta, delta))) / a;
        direction = normalized(delta + velocity * lead, direction);
        at = travel >= length(delta) ? to : at + direction * travel;
        return true;
    }
}

/// The marker chooses the hand. Only the server can say whether the missile hit.
module engine.client.view.missile;

import engine.client.view.attachments : Points;
import engine.client.view.moves : Moves;
import engine.client.view.visuals : KitEffectDef, VisualTables;
import engine.client.view.stage : Stage, Strike;
import engine.core.time : ticksPerSecond;
import engine.game.defs : SpellId;
import engine.game.events : CastLaunched, Damaged, GameEvent;
import engine.game.launch : flightTime, reachedBy;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.core.math : cross, dot, length, normalized, Vec3;
import std.algorithm : max, min;
import std.math : cos, sin, sqrt;

/// The result deadline uses the game's launch distance. The picture follows the moving target.
package double flightSeconds(const World world, CastLaunched shot)
{
    if (!shot.target || shot.target == shot.caster)
        return 0;
    if (const most = world.rules.spell(shot.spell).huntsMs)
        return most / 1000.0;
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

/// The strikes of somebody whose place in the list, or whose enemies', has changed.
package Strike[] arranged(Strike[] strikes, UnitId id, const Moves moves)
{
    import std.algorithm : remove;
    foreach (ref s; strikes)
    {
        if (s.hit.target)
        {
            s.hit.caster = id;
            s.hit.target = moves.now(s.hit.target);
        }
        s.target = moves.now(s.target);
    }
    return strikes.remove!(s => s.confirmed && !s.target);
}

/// Several missiles from one launch, each on a way of its own. What they do comes from the server as they arrive.
package Missile[] swarmOf(const World world, CastLaunched done, const VisualTables tables)
{
    const spell = world.rules.spell(done.spell);
    const targets = !spell.missiles ? null : world.rules.needsTarget(done.spell) ? [done.target] : reachedBy(world, world.unit(done.caster), spell);
    const kit = tables.find(done.spell).swarm;
    Missile[] all;
    if (targets.length && kit)
        foreach (i; 0 .. spell.missiles)
            foreach (effect; tables.of(kit))
                all ~= Missile(done.caster, targets[i % $], done.spell, effect, 0, "releaseChest", waits: spell.missileGapMs * i / 1000f, turn: 2.4f * i, alone: true);
    return all;
}

/// Whom the blow before this heal of a leech struck, or nobody. The rules heal at once after the blow, so of the step's events the last one before it is the one.
package UnitId struckBefore(const GameEvent[] events, const ref GameEvent heal, UnitId healed)
{
    import std.sumtype : match;
    UnitId from;
    foreach (ref event; events)
    {
        if (&event is &heal)
            return from;
        event.match!((const Damaged blow) { if (blow.source == healed && !blow.periodic) from = blow.target; }, (const _) {});
    }
    return UnitId.init;
}

/// What a leech sends from whoever was hit to whom it heals: so many of each shape, on ways of their own.
package Missile[] leechedOf(const(KitEffectDef*)[] shapes, SpellId spell, UnitId from, UnitId to, const Points[] points)
{
    Missile[] all;
    const at = points[from.value - 1].chest, way = normalized(points[to.value - 1].chest - at, Vec3(0, 0, 1));
    foreach (shape; shapes)
        foreach (i; 0 .. shape.count)
            all ~= Missile(from, to, spell, shape, at: at, direction: way, speed: shape.speed, turn: 2.4f * i, alone: true);
    return all;
}

/// What the launched one has left standing fires as well, from where it stands.
package Missile[] echoesOf(const World world, CastLaunched done, const VisualTables tables)
{
    import engine.game.echoes : firesAlong;
    Missile[] all;
    if (!world.exists(done.target) || done.target == done.caster)
        return all;
    foreach (ref zone; world.zones)
    {
        const def = world.rules.zone(zone.def);
        if (zone.owner != done.caster || !firesAlong(world, def, zone.at, world.rules.spell(done.spell), done.target))
            continue;
        foreach (effect; tables.of(tables.find(def.echoSpell).flight))
            all ~= Missile(done.caster, done.target, def.echoSpell, effect, 0, "releaseChest", alone: true, placed: true,
                at: zone.at + Vec3(0, 0, world.rules.movement.bodyHeight * 0.7f));
    }
    return all;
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
    private float waits = 0;            /// seconds until it leaves
    private float turn = 0;             /// the side to which it swings out
    private bool alone;                 /// one of a swarm: it is over where it arrives, or at a wall
    private bool placed;                /// it begins where it is, and flies straight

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

    /// Over the ground, as the rules have it. It waits at their heels until the server says that it has bitten, or has lost them.
    private bool run(const World world, const Points[] points, float seconds)
    {
        const to = points[target.value - 1].feet;
        if (!speed)
        {
            speed = world.rules.spell(spell).projectileSpeed;
            at = points[source.value - 1].feet;
        }
        direction = normalized(to - at, direction);
        if (missed)
            fade = max(0, fade - 3 * seconds);
        else
            at += direction * max(0, min(seconds * speed, length(to - at) - 1));
        return fade > 0;
    }

    bool advance(const World world, const Points[] points, float seconds)
    {
        if (!target || world.ended || !world.unit(target).alive)
            return false;
        if (world.rules.spell(spell).huntsMs)
            return run(world, points, seconds);
        const to = points[target.value - 1].chest;
        if (waits > 0)
        {
            waits -= seconds;
            return true;
        }
        if (!speed)
        {
            elapsed += seconds;
            if (!release.length && elapsed < 2) // WoW UpdateDisplay, 2 s fallback
                return true;
            const from = points[source.value - 1];
            if (!placed)
                at = release == "releaseLeft" ? from.leftHand : release == "releaseChest" ? from.chest : from.hand;
            const base = world.rules.spell(spell).projectileSpeed;
            const yards = max(length(to - at), world.rules.combat.projectileDistanceMin);
            const left = yards / base - elapsed;
            speed = left > 0 ? min(2 * base, yards / left) : 2 * base;
            direction = normalized(to - at);
            return true;
        }
        const travel = seconds * speed;
        if (alone)
        {
            // It swings out wide and comes back to its mark, as swarms of missiles do in anime.
            const straight = to - at, left = length(straight);
            if (left <= travel || !world.map.isClear(at, at + direction * travel))
                return false;
            elapsed += seconds;
            const ahead = straight / left, side = normalized(cross(ahead, Vec3(0, 0, 1)), Vec3(1, 0, 0)), high = cross(side, ahead);
            const swing = placed ? 0 : min(1, max(0, left - 3) / 12) * cos(elapsed * 5);
            direction = normalized(ahead + (side * cos(turn) + high * max(0.2f, sin(turn))) * swing);
            at += direction * travel;
            return true;
        }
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

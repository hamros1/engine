/// Who takes part. Units come while the game runs, leave it, and are brought back to life. WoW takes somebody out of the world in
/// Unit::CleanupBeforeRemoveFromMap, and brings the same object back to life in Player::ResurrectPlayer.
module engine.game.presence;

import engine.core.time : Tick, Ticks, ticksPerSecond;
import engine.game.auras : addPassive, addPassives, removeAuras;
import engine.game.cast_ : stopCast;
import engine.game.channel : letGo;
import engine.game.combat : leaveCombat;
import engine.game.defs;
import engine.game.events : AuraEnd;
import engine.game.launch : endReach;
import engine.game.spirits : doze, mostOf, SetFailure, settle, whyNotWear, Worn;
import engine.game.stats : refreshStats;
import engine.game.talents : inRow, isFor, isKept, spellOf;
import engine.game.tether : tetherOf;
import engine.game.unit;
import engine.game.world : World;
import engine.game.zones : appear, loseAll, zoneOf;
import std.algorithm : all, canFind, filter;
import std.array : array;

@safe:

/// How long a place stays empty, so that a message from before cannot meet a newcomer. Ours: the 10 s of silence that a connection survives,
/// each way, and 10 s more.
enum Ticks rest = Ticks(30 * ticksPerSecond);

package UnitId spawn(World world, ClassId class_, ubyte level, ubyte side, Body body_, const SpellId[] given = null, const TalentId[] kept = null,
    const(Worn)[] wholes = null)
in (given.all!(spell => world.rules.isPassive(spell)))
{
    Unit unit = {id: freeId(world), class_: class_, level: level, side: side, start: body_, given: given.dup, wholes: wholes};
    const whole = world.rules.tables.choiceRows.length ? kept.filter!(id => isKept(world.rules, id) && mostOf(world.rules, world.rules.talent(id).row)).array : null;
    const fits = whyNotWear(world.rules, class_, whole, kept) == SetFailure.none;     // else none of it, as with a choice from a player
    foreach (id; kept)
        if (isKept(world.rules, id) && isFor(world.rules.talent(id), class_)
            && (whole.canFind(id) ? fits : !inRow(world.rules, unit.talents, world.rules.talent(id).row)))
            unit.talents ~= id;
        else if (isKept(world.rules, id) && !isFor(world.rules.talent(id), class_))
            unit.shelved ~= id;
        else if (world.rules.findTalent(id) && isFor(world.rules.talent(id), class_) && !inRow(world.rules, unit.planned, world.rules.talent(id).row))
            unit.planned ~= id;             // a wish for its row
    begin(world, unit, body_);
    if (unit.id.place > world.units.length)
        world.units ~= unit;
    else
        world.units[unit.id.place - 1] = unit;
    appear(world, unit);
    return unit.id;
}

/// An old place once it has rested and nothing names who was there, or a new one.
private UnitId freeId(const World world)
in (world.units.length < ushort.max)
{
    foreach (ref unit; world.units)
        if (unit.gone && unit.id.life < lastLife && world.now - unit.leftAt >= rest && !isNamed(world, unit.id))
            return unitId(unit.id.place, unit.id.life + 1);
    return unitId(cast(uint) world.units.length + 1, 0);
}

/// Does something still look this unit up?
private bool isNamed(const World world, UnitId id)
{
    foreach (ref unit; world.units)
        if (!unit.gone && unit.auras.canFind!((ref const aura) => aura.caster == id))
            return true;
    return world.projectiles.canFind!((ref const shot) => shot.caster == id || shot.target == id)
        || world.zones.canFind!((ref const zone) => zone.owner == id);
}

/// Its passives, full health, and the power that it starts with.
private void begin(World world, ref Unit unit, Body body_)
{
    unit.body_ = body_;
    addPassives(world, unit);
    void addOnce(SpellId spell)         // the class, a talent and whoever gives may name the same one
    {
        if (!unit.auras.canFind!((ref const aura) => aura.spell == spell))
            addPassive(world.rules, unit, spell, world.lastAuraId);
    }
    foreach (spell; unit.given)
        addOnce(spell);
    foreach (id; unit.talents)
    {
        const spell = spellOf(world, unit, id);
        if (world.rules.isPassive(spell))
            addOnce(spell);
    }
    doze(world, unit);
    settle(world.rules, unit, world.lastAuraId);
    refreshStats(world.rules, unit);
    unit.health = cast(int) unit.stat(Stat.maxHealth);
    const power = world.rules.class_(unit.class_).power;
    unit.powers[power].parts = world.rules.powers[power].startsEmpty ? 0 : world.maximumOf(unit, power) * powerUnit;
    if (auto row = world.rules.secondary(unit.class_))
        unit.powers[row.power].parts = row.atStart * powerUnit;
}

/// The same person again, dead or not: at this place, with full health and without auras. As in WoW their talents and cooldowns stay, and ours, what counts for their luck.
/// So do the passives that they were given, and from now on they have these too.
package void restore(World world, UnitId id, Body body_, const SpellId[] given = null)
in (world.exists(id) && given.all!(spell => world.rules.isPassive(spell)))
{
    betweenSteps(world, {
        renew(world, world.unit(id), body_, given);
        world.unit(id).spent = false;           // a fight is over
    });
}

/// The same in a step. Where the fallen come back they are from now on whom they have chosen to be.
package void renew(World world, ref Unit old, Body body_, const SpellId[] given = null)
{
    import engine.game.changing : forsake, takeWishes;
    part(world, old);
    if (old.nextClass)
        forsake(world, old.id);
    Unit unit = {
        id: old.id, class_: old.class_, level: old.level, side: old.side, start: old.start, talents: old.talents, planned: old.planned, shelved: old.shelved, nextClass: old.nextClass,
        wholes: old.wholes, plannedWhole: old.plannedWhole, plansWhole: old.plansWhole,
        given: old.given ~ given.dup.filter!(spell => !old.given.canFind(spell)).array, cooldowns: old.cooldowns, uses: old.uses, lockedUntil: old.lockedUntil, lockedBy: old.lockedBy, globalCooldownEnds: old.globalCooldownEnds, tallies: old.tallies, spent: old.spent,
    };
    takeWishes(world, unit);
    body_.travel = Travel.init;
    body_.travel.serial = old.body_.travel.serial;       // the next path must not look like an earlier one
    begin(world, unit, body_);
    old = unit;
    appear(world, unit);
}

/// Whoever is only there to be practised on: whole, at this place, and nobody's enemy until the next blow. Unlike above, what others are casting at it or have
/// in the air goes on. Ours.
package void makeWhole(World world, UnitId id, Body body_)
in (world.exists(id) && world.unit(id).alive)
{
    betweenSteps(world, {
        auto unit = &world.unit(id);
        removeAuras(world, *unit, AuraEnd.removed, (const ref aura) => aura.caster != id);
        leaveCombat(world, *unit);
        unit.pendingForce = PendingForce.init;
        unit.thrown = Thrown.init;
        body_.travel.serial = unit.body_.travel.serial;
        unit.body_ = body_;
        refreshStats(world.rules, *unit);
        unit.health = cast(int) unit.stat(Stat.maxHealth);
    });
}

/// A friend stands up where they lie, in a step, with this much of all health. WoW: Player::ResurrectPlayer, for Rebirth 20484. As above their
/// cooldowns stay. What a long match lays on everybody goes with death, so they take as much of it as whoever raises them bears.
package void raise(World world, ref Unit old, const ref Unit by, double percent)
in (!old.alive && !old.gone && by.alive)
{
    import engine.game.changing : plansFor;
    import engine.game.unit : Aura;
    import std.algorithm : max;
    part(world, old);
    Unit unit = {
        id: old.id, class_: old.class_, level: old.level, side: old.side, start: old.start, talents: old.talents, planned: old.planned, shelved: old.shelved, wholes: old.wholes, plannedWhole: old.plannedWhole, plansWhole: old.plansWhole,
        given: old.given, cooldowns: old.cooldowns, uses: old.uses, tallies: old.tallies, spent: old.spent,
    };
    if (old.nextClass)                  // they stand up as who they were
        unit.planned = plansFor(world.rules, old.planned, old.class_);
    begin(world, unit, old.body_);
    foreach (ref const aura; by.auras)
        if (world.rules.tables.dampening.canFind!((ref const row) => row.spell == aura.spell))
        {
            Aura same = {id: ++world.lastAuraId, spell: aura.spell, caster: unit.id, ends: aura.ends, stacks: aura.stacks, effects: aura.effects.dup, length: aura.length};
            unit.auras ~= same;
        }
    refreshStats(world.rules, unit);
    unit.health = max(1, cast(int)(unit.stat(Stat.maxHealth) * percent / 100));
    const power = world.rules.class_(unit.class_).power;
    unit.powers[power] = PowerPool.init;
    old = unit;
    appear(world, unit);
    world.risen ~= unit.id;
}

/// Everybody at once for a new round, in a step: as they came, where they first stood. Only their talents and what they were given stay. What lies on the
/// ground or flies is gone, and nothing has a cooldown.
package void bringBack(World world)
{
    import engine.game.changing : takeWishes;
    foreach (ref unit; world.units)
        if (!unit.gone)
            part(world, unit);
    world.projectiles = null;
    world.lates = null;
    world.zones = null;
    foreach (ref old; world.units)
    {
        if (old.gone)
            continue;
        Unit unit = {id: old.id, class_: old.class_, level: old.level, side: old.side, start: old.start, talents: old.talents, planned: old.planned, shelved: old.shelved, nextClass: old.nextClass,
            wholes: old.wholes, plannedWhole: old.plannedWhole, plansWhole: old.plansWhole, given: old.given};
        takeWishes(world, unit);
        Body body_ = old.start;
        body_.travel.serial = old.body_.travel.serial;
        begin(world, unit, body_);
        old = unit;
    }
}

/// Nobody dies of it. The record stays as it was, for what the unit has left on others: that runs on with the numbers that it had.
package void leave(World world, UnitId id)
in (world.exists(id))
{
    betweenSteps(world, {
        auto unit = &world.unit(id);
        part(world, *unit);
        world.projectiles = world.projectiles.filter!(shot => shot.caster != id).array;
        foreach (ref other; world.units)
            if (!other.gone && other.id != id)
                removeAuras(world, other, AuraEnd.removed, (const ref aura) => aura.caster == id
                    && (aura.ends == forever || world.rules.spell(aura.spell).flags.has(SpellFlag.onePatient)));
        unit.alive = false;
        unit.gone = true;
        unit.leftAt = world.now;
        unit.queued = Cast.init;
        unit.waitingStop = WaitingStop.init;
        unit.attacking = UnitId.init;
        unit.pendingForce = PendingForce.init;
        unit.thrown = Thrown.init;
        unit.rush = Rush.init;
        appear(world, *unit);
    });
}

/// Ends what is under way between this unit and all others: what needs both of them, what flies to it, and what they were about to do to it.
private void part(World world, ref Unit unit)
{
    const id = unit.id;
    if (unit.isCasting)
        stopCast(world, unit, id);
    letGo(world, id);
    leaveCombat(world, unit);
    world.projectiles = world.projectiles.filter!(shot => shot.target != id).array;
    loseAll(world, id);
    endReach(world, unit);
    foreach (ref other; world.units)
    {
        if (other.gone || other.id == id)
            continue;
        removeAuras(world, other, AuraEnd.removed, (const ref aura) => aura.caster == id && tetherOf(world, aura.spell) !is null);
        // WoW's Spell::update cancels at once. What has laid its place down no longer asks for its target, see whyNot.
        if (other.isCasting && other.cast_.target == id && !zoneOf(world, other.id, other.cast_.spell))
            stopCast(world, other, other.id);
        if (other.queued.target == id)
            other.queued = Cast.init;
        if (other.waitingStop.target == id)
            other.waitingStop = WaitingStop.init;
        if (other.attacking == id)
            other.attacking = UnitId.init;
        if (other.comboTarget == id)
        {
            other.comboTarget = UnitId.init;
            other.comboPoints = 0;
        }
        if (other.reaching.target == id)
            other.reaching = Reaching.init;
        if (other.thrown.by == id)
            other.thrown = Thrown.init;
    }
}

/// Nobody hears what is emitted after a step. So it is kept, and told first in the next.
package void betweenSteps(World world, scope void delegate() @safe change)
{
    auto told = world.events;
    world.events = world.unheard;
    change();
    world.unheard = world.events;
    world.events = told;
}

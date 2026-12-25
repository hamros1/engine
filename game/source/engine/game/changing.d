/// Another class or other talents in the middle of a match: while one is dead, or at one's own start (DESIGN.md). Only where the fallen come back.
module engine.game.changing;

import engine.core.math : length, Vec3;
import engine.game.auras : removeAuras;
import engine.game.defs;
import engine.game.events : AuraEnd, TalentGained;
import engine.game.presence : renew;
import engine.game.rounds : isBreak, isPause, modeOf;
import engine.game.rules : Rules;
import engine.game.spirits : isWhole, mostOf, openIn, SetFailure, wearing, whyNotWear, wornFor;
import engine.game.talents : inRow, isFor, opensAt;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import std.algorithm : canFind, filter;
import std.array : array;
import std.math : abs;

@safe:

/// So near to where one first stood is one's own start, and no further up or down. Ours, in yards.
private enum float nearStart = 10, levelWithStart = 3;

/// Whether this one may choose anew what has been decided.
bool mayChange(const World world, const ref Unit unit)
{
    if (!modeOf(world).waveMs || unit.gone || world.ended)
        return false;
    if (!unit.alive)
        return true;
    if (isBreak(world))
        return !isPause(world);
    const away = unit.body_.position - unit.start.position;
    return !unit.inCombat && length(Vec3(away.x, away.y, 0)) <= nearStart && abs(away.z) <= levelWithStart;
}

/// As whom one fights next.
ClassId classToBe(const ref Unit unit)
{
    return unit.nextClass ? unit.nextClass : unit.class_;
}

/// People play it, and not only the computer.
private bool isForPeople(const Rules rules, ClassId id)
{
    return rules.tables.classes.canFind!((ref const row) => row.id == id) && !rules.tables.creatures.canFind!((ref const row) => row.class_ == id);
}

/// From a player, so nothing in it is trusted. Whoever is dead comes back as this one, and whoever lives is it at once.
package void chooseClass(World world, ref Unit unit, ClassId id)
{
    if (!mayChange(world, unit) || !isForPeople(world.rules, id) || id == classToBe(unit))
        return;
    unit.nextClass = id == unit.class_ ? ClassId.init : id;
    unit.planned = plansFor(world.rules, unit.planned, id);
    if (!unit.alive)
        return;
    renew(world, unit, unit.body_);
    world.returned ~= unit.id;
}

/// Those of these talents that this class can have.
package TalentId[] plansFor(const Rules rules, const TalentId[] planned, ClassId id)
{
    return planned.filter!(talent => isFor(rules.talent(talent), id)).array.dup;
}

/// Nothing that they left on others or have in the air goes on under another class. Before they are made anew.
package void forsake(World world, UnitId id)
{
    world.projectiles = world.projectiles.filter!(shot => shot.caster != id).array;
    foreach (ref other; world.units)
        if (!other.gone && other.id != id)
            removeAuras(world, other, AuraEnd.removed, (const ref aura) => aura.caster == id);
}

/// The vow, the spirits and the nature of the class that it is from now on, and those of the one before are kept for later. An ordinary vow is for everybody and goes along
/// where nothing else is kept.
private TalentId[] wholeAs(const World world, ref Unit unit, ClassId before, const TalentId[] beside)
{
    const rules = world.rules, ground = openIn(rules, world.mode).ground;
    const(TalentId)[] own = unit.talents.filter!(id => mostOf(rules, rules.talent(id).row)).array;
    unit.wholes = wearing(unit.wholes, before, ground, own);
    const next = wornFor(unit.wholes, unit.class_, ground);
    const(TalentId)[] all = next.length ? next : isWhole(rules, own) ? null : own;
    return whyNotWear(rules, unit.class_, all, beside) == SetFailure.none ? all.dup : null;
}

/// What was wished for while dead comes true, before the passives do. What they had as another class waits until they are that again.
package void takeWishes(World world, ref Unit unit)
{
    if (!modeOf(world).waveMs)
        return;
    if (unit.nextClass)
    {
        const all = unit.talents ~ unit.shelved, before = unit.class_;
        unit.class_ = unit.nextClass;
        unit.nextClass = ClassId.init;
        unit.shelved = null;
        unit.talents = wholeAs(world, unit, before, all);
        unit.tallies = null;
        unit.plansWhole = false;
        unit.plannedWhole = null;
        foreach (id; all)
        {
            const talent = world.rules.talent(id);
            if (mostOf(world.rules, talent.row))
                continue;
            if (isFor(talent, unit.class_) && !inRow(world.rules, unit.talents, talent.row))
                unit.talents ~= id;
            else
                unit.shelved ~= id;
        }
    }
    TalentId[] still;
    foreach (id; unit.planned)
    {
        const row = world.rules.talent(id).row;
        if (world.rules.talentRow(row).moment == ChoiceMoment.inCalm || opensAt(world, row) > world.now)
        {
            still ~= id;
            continue;
        }
        unit.talents = unit.talents.filter!(other => world.rules.talent(other).row != row).array ~ id;
        world.emit(TalentGained(unit.id, id));
    }
    unit.planned = still;
}

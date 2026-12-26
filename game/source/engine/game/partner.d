/// A unit that the computer plays: whom it fights, and how. Without a mind it walks up and tries a random legal attack.
module engine.game.partner;

import engine.game.mind : Mind;
import engine.game.pointways : Errand, errandOf, goThere, standing;
import engine.core.math : length, Vec3;
import engine.core.random : Random;
import engine.core.time : fromMs, Tick;
import engine.game.auras : hasAura;
import engine.game.cast_ : whyNot;
import engine.game.channel : heldBy;
import engine.game.defs : AuraKind, SpellFlag, SpellId;
import engine.game.events : CastFailure;
import engine.game.forms : current;
import engine.game.kindstops : stopOf;
import engine.game.space : canSee, distance, inMeleeReach, isClear, mayAttack;
import engine.game.step : Command, Move, StartAttack, StopAttack, UseSpell;
import engine.game.unit : place, Unit, UnitId;
import engine.game.world : World;
import std.algorithm : min;
import std.math : atan2;

/// Whom it goes for. Ward: for one person, past everybody else, and for the nearest while that one cannot be seen or is dead. Others: the nearest who
/// is not that person, whom it leaves alone while it sees anybody else. Turns: one of them for so long, and then the next, wherever they stand, but never in the middle of a cast.
enum Aim : ubyte { nearest, ward, others, turns }

/// Yards within which somebody can harm or help. Ours: the same for whoever is escorted and stands still, in mission.d.
package enum float reachesWithin = 15;

struct Partner
{
    bool fights;                        /// otherwise it only stands there
    Mind mind;
    Aim aim;
    UnitId ward;                        /// for the two aims that know one
    enum uint turnMs = 12_000;          /// ours
    private Random random = Random(7);

    private UnitId enemy;
    private Tick since;                 /// it goes for this one
    private UnitId watched, left;       /// whom it looks after, and whom it went for before
    private Tick looked;
    private bool began;                 /// it has gone for its ward once
    private bool wasHidden;             /// when it last looked
    private int turn = 1;               /// the side on which it walked around the last thing on its way to a place

    /// For the next match.
    void reset()
    {
        enemy = watched = left = UnitId.init;
        began = false;
        if (mind)
            mind.reset();
    }

    UnitId goesFor() const @safe
    {
        return enemy;
    }

    /// What it does in this step, against whom it finds. It stays with that one until somebody else is less than half as far, or nearer while that one stays behind something.
    Command[] think(const World world, UnitId self)
    {
        const unit = &world.unit(self);
        if (enemy && !world.exists(enemy))      // it has left. The mind goes on where it was, against somebody else
            enemy = UnitId.init;
        if (aim == Aim.turns)
        {
            const holds = enemy && mayAttack(*unit, world.unit(enemy)) && canSee(world, *unit, world.unit(enemy));
            if (!holds || world.now >= since + fromMs(turnMs) && !unit.isCasting)     // a blow that has begun is still for the one before
                if (const next = after(world, *unit))       // with nobody to be seen it keeps the one it had, as with every other aim
                {
                    enemy = next;
                    since = world.now;
                }
            return pursue(world, self);
        }
        // Ours. Whoever has come to help an enemy goes first, but not while that enemy winds up what only enough kinds of attack stop.
        foreach (ref other; world.units)
            if (aim != Aim.ward && other.helps && mayAttack(*unit, other) && canSee(world, *unit, other))
            {
                const whom = world.exists(other.helps) ? &world.unit(other.helps) : null;
                enemy = whom && stopOf(world, whom.cast_.spell) && mayAttack(*unit, *whom) && canSee(world, *unit, *whom) ? whom.id : other.id;
                return pursue(world, self);
            }
        if (aim == Aim.ward && waits(world, *unit))
        {
            enemy = UnitId.init;
            return pursue(world, self);
        }
        UnitId near;
        float gap = float.infinity;
        foreach (ref other; world.units)
            if (distance(*unit, other) < gap && maySeek(world, *unit, other))
            {
                near = other.id;
                gap = distance(*unit, other);
            }
        if (near && enemy && world.exists(enemy) && hasAura(world, world.unit(enemy), AuraKind.lost))      // nobody wakes whoever sleeps while somebody else is awake
            enemy = near;
        if (aim == Aim.others && enemy == ward && near)
            enemy = near;
        if ((aim == Aim.ward || aim == Aim.others && !near) && world.exists(ward) && mayAttack(*unit, world.unit(ward)) && canSee(world, *unit, world.unit(ward)))
            enemy = ward;
        else if (!enemy || near && (!mayAttack(*unit, world.unit(enemy)) || !canSee(world, *unit, world.unit(enemy)) || 2 * gap < distance(*unit, world.unit(enemy))))
            enemy = near;
        if (aim != Aim.ward || enemy != ward)
            enemy = inTheOpen(world, *unit);
        return pursue(world, self);
    }

    /// Ours. It begins only once somebody is near enough to help its ward, near that one or near itself, or once it is attacked. Until then it goes for
    /// nobody, so that no ward falls before anybody has seen it. With nobody who could come there is nothing to wait for.
    private bool waits(const World world, const ref Unit unit)
    {
        if (began || !world.exists(ward) || !world.unit(ward).alive)
            return false;
        const guarded = &world.unit(ward);
        bool any;
        began = unit.inCombat;
        foreach (ref other; world.units)
            if (other.id != ward && other.side == guarded.side && other.alive && !other.gone)
            {
                any = true;
                began |= min(distance(*guarded, other), distance(unit, other)) <= reachesWithin;
            }
        return any && !began;
    }

    private bool maySeek(const World world, const ref Unit unit, const ref Unit other) const
    {
        return mayAttack(unit, other) && canSee(world, unit, other) && !(aim == Aim.others && other.id == ward) && !hasAura(world, other, AuraKind.lost);
    }

    /// Ours. Whoever was behind something at two looks, its reaction time apart, is left for the nearest in the open, if that one is nearer.
    /// Whoever is farther would only be left again for the first one. Never back to the one it had before: two who step in and out in turn would have it run to and fro.
    private UnitId inTheOpen(const World world, const ref Unit unit)
    {
        if (enemy != watched)
        {
            left = watched;
            watched = enemy;
            looked = world.now;
            wasHidden = false;
        }
        const reacts = fromMs(mind ? mind.reactMs : 0);
        if (!enemy || !reacts.count || world.now < looked + reacts)
            return enemy;
        looked = world.now;
        const before = wasHidden;
        wasHidden = !isClear(world, unit, world.unit(enemy));
        if (!before || !wasHidden || unit.isCasting)
            return enemy;
        UnitId open = enemy;
        float gap = distance(unit, world.unit(enemy));
        foreach (ref other; world.units)
            if (other.id != enemy && other.id != left && distance(unit, other) < gap && maySeek(world, unit, other) && isClear(world, unit, other))
            {
                open = other.id;
                gap = distance(unit, other);
            }
        return open;
    }

    private Command[] pursue(const World world, UnitId self)
    {
        const unit = &world.unit(self);
        const errand = fights ? errandOf(world, *unit) : Errand.fight;
        if (errand == Errand.go && (unit.isCasting || heldBy(world, self).spell))
            return finish(world, *unit);
        if (errand == Errand.go)
            return goThere(world, *unit, turn);
        if (enemy)
            return errand == Errand.stay ? standing(think(world, self, enemy)) : think(world, self, enemy);
        return unit.alive ? [Command(self, typeof(Command.action)(Move(Vec3.init, unit.body_.facing)))] : null;
    }

    /// What it casts or holds comes first. It stands, looks at its enemy, and begins nothing new.
    private Command[] finish(const World world, const ref Unit unit) const
    {
        float facing = unit.body_.facing;
        if (enemy)
        {
            const to = world.unit(enemy).body_.position - unit.body_.position;
            facing = cast(float) atan2(to.y, to.x);
        }
        return [Command(unit.id, typeof(Command.action)(Move(Vec3.init, facing)))];
    }

    /// Whoever comes after its enemy in the order of the units, and after the last one the first. That enemy again if there is nobody else.
    private UnitId after(const World world, const ref Unit unit)
    {
        UnitId first, next;
        foreach (ref other; world.units)
            if (mayAttack(unit, other) && canSee(world, unit, other))
            {
                if (!first)
                    first = other.id;
                if (!next && other.id.place > enemy.place)
                    next = other.id;
            }
        return next ? next : first;
    }

    /// The same against this enemy.
    Command[] think(const World world, UnitId self, UnitId enemy)
    {
        if (mind)
            return mind.think(world, self, enemy, fights);
        const unit = world.unit(self), other = world.unit(enemy);
        if (!unit.alive)
            return null;
        Command give(T)(T action)
        {
            return Command(self, typeof(Command.action)(action));
        }
        if (!fights || !other.alive || !canSee(world, unit, other))
            return [give(Move(Vec3.init, unit.body_.facing)), give(StopAttack())];
        const to = other.body_.position - unit.body_.position;
        const facing = cast(float) atan2(to.y, to.x);

        SpellId[] possible;
        float reach = 0;                // of its farthest harmful spell
        foreach (ref row; world.rules.tables.classSpells)
        {
            if (row.class_ != unit.class_ || world.rules.isPassive(row.spell) || !world.rules.isHarmful(row.spell)
                || world.rules.displacement(row.spell))      // it walks up by itself
                continue;
            const id = current(world, unit, row.spell);
            const spell = world.rules.spell(id);
            if (!spell.flags.has(SpellFlag.meleeRange) && spell.range > reach)
                reach = spell.range;
            if (whyNot(world, unit, id, enemy, false) == CastFailure.none)
                possible ~= id;
        }
        const near = isClear(world, unit, other)
            && (reach > 0 ? distance(unit, other) < reach - 5 : inMeleeReach(world, unit, other) && distance(unit, other) < 3);
        auto commands = [give(Move(near || unit.isCasting ? Vec3.init : to, facing)), give(StartAttack(enemy))];
        if (possible.length && near && random.below(60) == 0)       // about once a second, as somebody slow would
            commands ~= give(UseSpell(possible[random.below(cast(uint) possible.length)], enemy));
        return commands;
    }
}

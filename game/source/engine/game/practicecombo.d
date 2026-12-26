/// What the computer does one after the other, once all of it is ready: the rows of `practice_moves` with `inCombo`. It knows no spell. All ours.
module engine.game.practicecombo;

import engine.core.time : fromMs, Tick;
import engine.game.cast_ : cooldownEnds, whyNot, whyUnusable;
import engine.game.controlling : isBurning, isTaken;
import engine.game.defs : AuraKind, SpellId;
import engine.game.events : CastFailure;
import engine.game.helpless : isHelpless;
import engine.game.rules : Rules;
import engine.game.space : canSee, mayAttack;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import std.algorithm : all, among, any, canFind, map, maxElement;

package enum Now : ubyte { nothing, waits, presses, stops }

/// The first steps draw out what frees the enemy and then hold them. The last is a great blow with a long wind-up, which only strikes whoever is held.
package struct Combo
{
    private enum uint patienceMs = 5000;    /// for one step

    private const(SpellId)[] steps;
    private UnitId target;                  /// none while it does something else
    private size_t at;                      /// the step that comes next, or is under way
    private Tick since;                     /// it waits for this step
    private Tick free;                      /// the enemy got loose, or none

    this(const(SpellId)[] steps)
    {
        this.steps = steps;
    }

    void check(const Rules rules, string name) const
    {
        import std.exception : enforce;
        enforce(!steps.length || steps.length > 1 && steps.all!(step => rules.spell(step).cooldownMs > 0), name ~ " needs two steps or more, each with a cooldown");
    }

    void reset() @safe
    {
        target = UnitId.init;
    }

    /// It stays with whom it has begun with, also when they are out of the fight for a while, but not when they are gone from its sight.
    UnitId staysWith(const World world, const ref Unit unit, UnitId enemy)
    {
        if (target && !(world.exists(target) && mayAttack(unit, world.unit(target)) && canSee(world, unit, world.unit(target))))
            ends();
        return target ? target : enemy;
    }

    /// Does it keep this for the combo? A step, or what would go on hurting the enemy and so end the hold, if all is ready again before that is.
    bool saves(const World world, const ref Unit unit, UnitId enemy, SpellId move) const
    {
        if (!steps.length || !isPaid(world, unit) || isTaken(world, unit, world.unit(enemy)) || hasOthersWounds(world, unit, enemy))
            return false;
        const ready = steps.map!(step => cooldownEnds(world, unit, world.rules.spell(step))).maxElement;
        const spell = world.rules.spell(move);
        const lasts = steps.canFind(move) ? spell.cooldownMs
            : world.rules.effectsOf(move).any!((ref const row) => row.aura == AuraKind.periodicDamage) ? spell.durationMs : 0;
        return lasts && ready < world.now + fromMs(lasts);
    }

    /// What it does in this step, with which spell.
    Now next(const World world, const ref Unit unit, UnitId enemy, uint reactMs, out SpellId spell)
    {
        if (!steps.length || !world.exists(enemy))
            return Now.nothing;
        if (!target)
        {
            if (unit.isCasting || !begins(world, unit, enemy))
                return Now.nothing;
            target = enemy;
            at = 0;
            since = world.now;
        }
        const whom = &world.unit(target);
        while (at < steps.length && cooldownEnds(world, unit, world.rules.spell(steps[at])) > world.now)       // it is out
        {
            ++at;
            since = world.now;
            free = Tick.init;
        }
        if (at == steps.length || !whom.alive || !mayAttack(unit, *whom) || world.now - since > fromMs(patienceMs))
            return ends;
        if (isHelpless(world, unit))
            return Now.nothing;                 // first it frees itself
        const last = at + 1 == steps.length;
        if (isHelpless(world, *whom))
            free = Tick.init;
        else if (!free.number)
            free = world.now;
        const isLoose = last && free.number && world.now - free >= fromMs(reactMs);
        if (unit.isCasting)
        {
            if (unit.cast_.spell != steps[at] || !last)
                return Now.nothing;
            if (!isLoose)
                return Now.waits;
            ends();
            return Now.stops;                   // it would miss, and what it costs is kept
        }
        if (isLoose)
            return ends;
        if (last && (free.number || world.now - since < fromMs(reactMs)))
            return Now.waits;                   // nobody knows at once whether they are held
        spell = steps[at];
        switch (whyNot(world, unit, spell, target, false))
        {
            case CastFailure.none: return Now.presses;
            case CastFailure.moving, CastFailure.notFacing, CastFailure.globalCooldown: return Now.waits;
            default: return ends;
        }
    }

    private Now ends()
    {
        target = UnitId.init;
        return Now.nothing;
    }

    private bool begins(const World world, const ref Unit unit, UnitId enemy) const
    {
        return !isHelpless(world, world.unit(enemy)) && !isTaken(world, unit, world.unit(enemy)) && !isBurning(world, world.unit(enemy))
            && steps.all!(step => isReady(world, unit, step) && whyNot(world, unit, step, enemy, false).among(CastFailure.none, CastFailure.moving, CastFailure.notFacing, CastFailure.globalCooldown));
    }

    /// Can the last step be paid for, and is it ready?
    private bool isPaid(const World world, const ref Unit unit) const
    {
        return isReady(world, unit, steps[$ - 1]);
    }

    private static bool isReady(const World world, const ref Unit unit, SpellId step)
    {
        return whyUnusable(world, unit, step) == CastFailure.none && cooldownEnds(world, unit, world.rules.spell(step)) <= world.now;
    }

    private static bool hasOthersWounds(const World world, const ref Unit unit, UnitId enemy)
    {
        return world.unit(enemy).auras.any!((ref const aura) => aura.caster != unit.id
            && aura.effects.any!((ref const effect) => world.rules.effect(effect.def).aura == AuraKind.periodicDamage));
    }
}

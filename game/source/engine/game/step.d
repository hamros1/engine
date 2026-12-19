/// One step of the game: what players asked for goes in, what happened comes out.
module engine.game.step;

import engine.core.time : Ticks;
import engine.game.auras : removeAuras, updateAuras;
import engine.game.cast_ : requestCast, stopCast, updateCast;
import engine.game.combat : updateCombat;
import engine.game.defs : SpellId;
import engine.game.events;
import engine.game.launch : updateProjectiles;
import engine.game.match : updateMatch;
public import engine.game.movement : Move;
import engine.game.movement : steer;
import engine.game.powers : regenerate;
import engine.game.space : canSee, mayAttack, mayTurn, move;
import engine.game.swing : updateSwings;
import engine.game.unit;
import engine.game.world : World;
import std.math : isFinite;
import std.sumtype : match, SumType;

/// The request is the player's number for it, and comes back in the events.
struct UseSpell { SpellId spell; UnitId target; uint request; }

/// Without a number it stops whatever is cast.
struct StopCasting { uint request; }
struct StartAttack { UnitId target; }
struct StopAttack {}
struct CancelAura { SpellId spell; }

/// Comes from a player, so nothing in it is trusted.
struct Command
{
    UnitId unit;
    SumType!(Move, UseSpell, StopCasting, StartAttack, StopAttack, CancelAura) action;
}

const(GameEvent)[] step(World world, const Command[] commands) @safe
{
    world.events = null;
    if (world.ended)
        return null;
    world.now = world.now + Ticks(1);
    import engine.game.uses : recharge;
    foreach (ref unit; world.units)
        recharge(world, unit);
    foreach (ref command; commands)
        if (world.exists(command.unit) && world.unit(command.unit).alive)
            obey(world, world.unit(command.unit), command);

    inTurn!move(world);
    inTurn!updateCast(world);
    updateProjectiles(world);
    inTurn!updateAuras(world);
    inTurn!updateSwings(world);
    inTurn!regenerate(world);
    inTurn!updateCombat(world);
    updateMatch(world);
    return world.events;
}

/// Another unit goes first in every step, so that no place in the list is an advantage.
private void inTurn(alias update)(World world) @safe
{
    const count = world.units.length;
    foreach (i; 0 .. count)
        update(world, world.units[cast(size_t)((world.now.number + i) % count)]);
}

private void obey(World world, ref Unit unit, const ref Command command) @safe
{
    command.action.match!(
        (const Move move) {
            const d = move.direction;
            if (!isFinite(d.x) || !isFinite(d.y) || !isFinite(d.z) || !isFinite(move.facing))
                return;
            steer(unit.body_, move, mayTurn(world, unit));
        },
        (const UseSpell use) => requestCast(world, unit, use.spell, use.target, use.request),
        (const StopCasting stop) {
            if (stop.request && unit.queued.request == stop.request)
                unit.queued = Cast.init;
            if (unit.isCasting && (!stop.request || unit.cast_.request == stop.request))
                stopCast(world, unit, unit.id);
        },
        (const StartAttack attack) {
            if (world.exists(attack.target) && mayAttack(unit, world.unit(attack.target))
                && canSee(world, unit, world.unit(attack.target)))
                unit.attacking = attack.target;
        },
        (const StopAttack _) { unit.attacking = UnitId.init; },
        (const CancelAura cancel) {
            const id = unit.id;
            removeAuras(world, unit, AuraEnd.removed, (const ref aura) =>
                aura.caster == id && aura.spell == cancel.spell && !world.rules.isPassive(aura.spell));
        },
    );
}

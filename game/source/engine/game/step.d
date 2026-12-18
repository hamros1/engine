/// One step of the game: what players asked for goes in, what happened comes out.
module engine.game.step;

import engine.core.math : lengthSquared, normalized, Vec3;
import engine.core.time : Ticks;
import engine.game.auras : hasAura, removeAuras, updateAuras;
import engine.game.cast_ : requestCast, stopCast, updateCast;
import engine.game.combat : updateCombat;
import engine.game.defs : AuraKind, SpellId;
import engine.game.events;
import engine.game.launch : updateProjectiles;
import engine.game.match : updateMatch;
import engine.game.powers : regenerate;
import engine.game.space : canSee, mayAttack, move;
import engine.game.swing : updateSwings;
import engine.game.unit;
import engine.game.world : World;
import std.math : isFinite;
import std.sumtype : match, SumType;

struct Move { Vec3 direction; float facing = 0; bool jump; }
struct UseSpell { SpellId spell; UnitId target; }
struct StopCasting {}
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
            const squared = lengthSquared(d);
            unit.body_.direction = isFinite(squared) && squared > 1e-6f ? normalized(d) : Vec3.init;
            if (!hasAura(world, unit, AuraKind.stun))
                unit.body_.facing = move.facing;
            unit.body_.jump |= move.jump;
        },
        (const UseSpell use) => requestCast(world, unit, use.spell, use.target),
        (const StopCasting _) {
            if (unit.isCasting)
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

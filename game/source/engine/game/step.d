/// One step of the game: what players asked for goes in, what happened comes out.
module engine.game.step;

import engine.core.time : Ticks;
import engine.game.auras : removeAuras, updateAuras;
import engine.game.channel : updateHeld;
import engine.game.brim : updateBrim;
import engine.game.cast_ : needsMovementDecision, requestCast, stopCast, updateCast, whyNot;
import engine.game.combat : updateCombat;
import engine.game.changing : chooseClass, mayChange;
import engine.game.control : MoveInput;
import engine.game.defs : ClassId, SpellFlag, SpellId, TalentId;
import engine.game.events;
import engine.game.force : settleForces, strikeWall;
import engine.game.forms : current;
import engine.game.habits : feintOf, strikeLate;
import engine.game.launch : reach, startCooldown, updateProjectiles;
import engine.game.match : updateMatch;
public import engine.game.movement : Move;
import engine.game.movement : steer;
import engine.game.powers : regenerate;
import engine.game.powersteps : updatePowerSteps;
import engine.game.puppets : lead;
import engine.game.respawning : comeBack;
import engine.game.rounds : updateBreak;
import engine.game.rush : updateRush;
import engine.game.space : canSee, mayAttack, mayTurn, move;
import engine.game.spirits : chooseWhole, openWhole;
import engine.game.stops : resolve, waitForStop;
import engine.game.swing : updateSwings;
import engine.game.talents : choose, openRows, ripen;
import engine.game.tether : updateTethers;
import engine.game.unit;
import engine.game.verdicts : stepped, updateVerdicts;
import engine.game.world : World;
public import engine.game.yielding : GiveUp;
import engine.game.yielding : giveUp, watchBorder;
import engine.game.zones : updateZones;
import std.math : isFinite;
import std.sumtype : match, SumType;

/// The request is the player's number for it, and comes back in the events.
struct UseSpell
{
    SpellId spell;
    UnitId target;
    uint request;
    uint stopAt;            /// neutral input verified by the server, zero for ordinary admission
    MoveInput travelInput;
    bool again;             /// pressed once more while its player saw it being cast. Only this makes a feint
}

/// Resolve only the request carried into this actor's turn.
struct ResolveStop { uint request; bool reached; }

/// Without a number it stops whatever is cast.
struct StopCasting { uint request; }
struct StartAttack { UnitId target; }
struct StopAttack {}
struct CancelAura { SpellId spell; }
struct ChooseTalent { TalentId talent; }
struct ChooseClass { ClassId class_; }
/// A whole choice of spirits and their vow, which counts or is refused as one.
struct ChooseWhole { const(TalentId)[] all; }

/// Comes from a player, so nothing in it is trusted.
struct Command
{
    UnitId unit;
    SumType!(Move, UseSpell, ResolveStop, StopCasting, StartAttack, StopAttack, CancelAura, ChooseTalent, ChooseClass, ChooseWhole, GiveUp) action;
}

const(GameEvent)[] step(World world, const Command[] commands) @safe
{
    world.events = null;
    if (world.ended)
        return null;
    world.events = world.unheard;
    world.unheard = null;
    world.risen = world.returned = null;
    world.now = world.now + Ticks(1);
    if (updateBreak(world))
    {
        foreach (ref command; commands)
            if (world.exists(command.unit))
                command.action.match!((const ChooseTalent wanted) { choose(world, world.unit(command.unit), wanted.talent); },
                    (const ChooseClass wanted) { chooseClass(world, world.unit(command.unit), wanted.class_); },
                    (const ChooseWhole wanted) { chooseWhole(world, world.unit(command.unit), wanted.all); }, (const _) {});
        updateMatch(world);
        return world.events;
    }
    comeBack(world);
    import engine.game.uses : recharge;
    foreach (ref unit; world.units)
    {
        unit.forcedStep = false;
        unit.travelStarts = null;
        recharge(world, unit);
    }
    // A movement command can also follow the cast. Inspect only the jump bit.
    bool[UnitId] pendingJump;
    foreach (ref command; commands)
        command.action.match!(
            (const Move move) {
                if (move.jump && valid(move) && world.exists(command.unit))
                    pendingJump[command.unit] = true;
            },
            (const _) {});

    Deferred[] deferred;
    size_t[UnitId] queuedAt;
    void follow(World current, ref Unit unit) @safe
    {
        foreach (index, ref command; commands)
            if (command.unit == unit.id && (unit.alive || isChoice(command) && mayChange(current, unit)))
                obey(current, unit, command, index, (unit.id in pendingJump) !is null, deferred, queuedAt);
    }
    // Two presses in one step: whoever goes first changes with every step, and not with the seat.
    inTurn!follow(world);

    inTurn!ripen(world);
    inTurn!openRows(world);
    inTurn!openWhole(world);
    void walk(World current, ref Unit unit) @safe
    {
        const from = unit.body_.position;
        move(current, unit);
        unit.came = unit.body_.position - from;
        stepped(current, unit, from);
    }
    inTurn!walk(world);
    inTurn!strikeWall(world);
    inTurn!lead(world);
    inTurn!updateTethers(world);
    inTurn!updateRush(world);
    inTurn!reach(world);
    foreach (ref pending; deferred)
    {
        if (!pending.unit || pending.index < queuedAt.get(pending.unit, 0))
            continue;
        auto caster = &world.unit(pending.unit);
        auto use = pending.use;
        use.spell = current(world, *caster, use.spell);
        const reason = whyNot(world, *caster, use.spell, use.target, false, true);
        requestCast(world, *caster, use.spell, use.target, use.request, reason);
    }
    DeferredTravel[] contested;
    void finish(World current, ref Unit unit) @safe
    {
        auto queued = updateCast(current, unit);
        if (queued.spell)
            contested ~= DeferredTravel(unit.id, queued);
    }
    inTurn!finish(world);
    foreach (ref pending; contested)
    {
        auto caster = &world.unit(pending.unit);
        auto use = pending.cast_;
        use.spell = current(world, *caster, use.spell);
        const reason = whyNot(world, *caster, use.spell, use.target, false, true, use.travelInput);
        requestCast(world, *caster, use.spell, use.target, use.request, reason, use.travelInput);
    }
    inTurn!updateHeld(world);
    updateProjectiles(world);
    strikeLate(world);
    updateZones(world);
    inTurn!updateAuras(world);
    inTurn!updateBrim(world);
    inTurn!updateVerdicts(world);
    inTurn!updateSwings(world);
    import engine.game.burning : updateBurning;
    inTurn!updateBurning(world);
    inTurn!updatePowerSteps(world);     // first, or a power that falls by itself would never be seen full
    inTurn!regenerate(world);
    inTurn!updateCombat(world);
    import engine.game.past : remember;
    inTurn!remember(world);
    inTurn!watchBorder(world);
    updateMatch(world);
    settleForces(world);
    if (world.ended)
        foreach (ref unit; world.units)
            unit.waitingStop = WaitingStop.init;
    return world.events;
}

/// The order turns round in every step. So of any two units, each goes before the other every second time.
private void inTurn(alias update)(World world) @safe
{
    const count = world.units.length;
    foreach (i; 0 .. count)
    {
        auto unit = &world.units[world.now.number % 2 ? count - 1 - i : i];
        if (!unit.gone)
            update(world, *unit);
    }
}

private struct DeferredTravel
{
    UnitId unit;
    Cast cast_;
}

private struct Deferred
{
    UnitId unit;
    UseSpell use;
    size_t index;
}

/// What one can also ask for while dead, where the fallen come back.
private bool isChoice(const ref Command command) @safe
{
    return command.action.match!((const ChooseTalent _) => true, (const ChooseClass _) => true, (const _) => false);
}

private bool valid(const Move move) @safe
{
    const d = move.direction;
    return isFinite(d.x) && isFinite(d.y) && isFinite(d.z) && isFinite(move.facing);
}

private void obey(World world, ref Unit unit, const ref Command command, size_t index,
    bool pendingJump, ref Deferred[] deferred, ref size_t[UnitId] queuedAt) @safe
{
    command.action.match!(
        (const Move move) {
            if (valid(move))
                steer(unit.body_, move, mayTurn(world, unit));
        },
        (const UseSpell pressed) {
            UseSpell use = pressed;
            import engine.game.cast_ : letsGo;
            if (letsGo(world, unit, pressed.spell, pressed.again))
                return;
            use.spell = current(world, unit, pressed.spell);
            const reason = whyNot(world, unit, use.spell, use.target, false, false, use.travelInput);
            if (needsMovementDecision(world, unit, use.spell, reason, pendingJump))
                deferred ~= Deferred(unit.id, use, index);
            else if (!waitForStop(world, unit, use, reason, pendingJump) &&
                requestCast(world, unit, use.spell, use.target, use.request, reason, use.travelInput))
                queuedAt[unit.id] = index;
        },
        (const ResolveStop decision) {
            resolve(world, unit, decision, pendingJump);
        },
        (const StopCasting stop) {
            if (stop.request && unit.waitingStop.request == stop.request)
                unit.waitingStop = WaitingStop.init;
            if (stop.request)
                foreach (ref pending; deferred)
                    if (pending.unit == unit.id && pending.use.request == stop.request)
                        pending.unit = UnitId.init;
            if (stop.request && unit.queued.request == stop.request)
                unit.queued = Cast.init;
            if (unit.isCasting && (!stop.request || unit.cast_.request == stop.request))
            {
                const stopped = unit.cast_.spell;
                stopCast(world, unit, unit.id);
                if (const costs = feintOf(world.rules, unit, world.rules.spell(stopped)))       // a feint, whichever key ended it
                    startCooldown(world, unit, world.rules.spell(stopped), costs);
            }
        },
        (const StartAttack attack) {
            if (world.exists(attack.target) && mayAttack(unit, world.unit(attack.target))
                && canSee(world, unit, world.unit(attack.target)))
                unit.attacking = attack.target;
        },
        (const StopAttack _) { unit.attacking = UnitId.init; },
        (const ChooseTalent choice) { choose(world, unit, choice.talent); },
        (const ChooseClass choice) { chooseClass(world, unit, choice.class_); },
        (const ChooseWhole choice) { chooseWhole(world, unit, choice.all); },
        (const GiveUp _) { giveUp(world, unit); },
        (const CancelAura cancel) {
            const id = unit.id;
            removeAuras(world, unit, AuraEnd.removed, (const ref aura) =>
                aura.caster == id && aura.spell == cancel.spell && !world.rules.isPassive(aura.spell)
                    && !world.rules.spell(aura.spell).flags.has(SpellFlag.cannotCancel));
        },
    );
}

/// One grounded release. Ordinary starts and queue reservations take priority.
module engine.game.stops;

import engine.game.cast_ : requestCast, whyNot, whyUnusable;
import engine.game.events : CastFailed, CastFailure;
import engine.game.forms : current;
import engine.game.step : ResolveStop, UseSpell;
import engine.game.unit : Medium, Unit, WaitingStop;
import engine.game.world : World;

package bool waitForStop(World world, ref Unit caster, const UseSpell use,
    CastFailure reason, bool pendingJump) @safe
{
    if (!use.stopAt || !use.request || reason != CastFailure.moving || pendingJump ||
        caster.queued.spell || caster.body_.medium != Medium.ground)
        return false;
    // Movement precedes cost in whyNot. An unaffordable press cannot replace a wait.
    if (whyUnusable(world, caster, use.spell))
        return false;
    caster.waitingStop = WaitingStop(use.spell, use.target, use.request, use.stopAt);
    return true;
}

package void resolve(World world, ref Unit caster, const ResolveStop decision, bool pendingJump) @safe
{
    auto old = caster.waitingStop;
    if (!old.request || old.request != decision.request)
        return;
    caster.waitingStop = WaitingStop.init;
    old.spell = current(world, caster, old.spell);
    const valid = decision.reached && !pendingJump && caster.body_.medium == Medium.ground;
    const reason = valid ? whyNot(world, caster, old.spell, old.target, false) : CastFailure.moving;
    if (reason)
        world.emit(CastFailed(caster.id, old.spell, reason, old.request));
    else
        requestCast(world, caster, old.spell, old.target, old.request, reason);
}

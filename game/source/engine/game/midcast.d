/// What can happen during one's own cast: a second press of its button, and a spell with `keepsCast` (ours, after WoW's attributesExD 0x80).
module engine.game.midcast;

import engine.core.time : fromMs, Ticks, toMs;
import engine.game.defs : SpellId;
import engine.game.events : CastDelayed;
import engine.game.forms : baseOf;
import engine.game.habits : feintOf;
import engine.game.unit : Unit;
import engine.game.world : World;

@safe:

/// Is this step one of the path that began during the cast and keeps it? No other way does: steps, jumps, a throw and any other path break it as always.
/// The last step of a path counts, also when a wall ends it.
bool rides(const ref Unit caster) pure nothrow @nogc
{
    const path = caster.body_.travel;
    const serial = caster.travelled ? caster.movingSerial : path.remaining > 0 ? path.serial : 0;
    return serial && serial == caster.cast_.path && !caster.tookOff;
}

/// May the cast go on through a leap that begins now? Not once its line lies on the ground: who is in it must see from where it comes.
bool goesOn(const World world, const ref Unit caster)
{
    import engine.game.zones : zoneOf;
    return !zoneOf(world, caster.id, caster.cast_.spell);
}

/// A line is laid from where its caster lands. Only the landing tells where that is, for a root or a wall can end the leap at any step.
/// So the cast waits meanwhile, and the line lies as long as always.
package bool waitsToLand(World world, ref Unit caster)
{
    if (!rides(caster) || caster.body_.travel.remaining <= 0)
        return false;
    enum one = Ticks(1);
    caster.cast_.ends = caster.cast_.ends + one;
    world.emit(CastDelayed(caster.id, caster.cast_.spell, toMs(one)));
    return true;
}

/// A press of the button whose spell is held lets it go, as soon as its wind-up is over. One in the cast of a spell with a feint makes it one,
/// and nobody else is told before the end. Is that what this press was?
/// A held cast takes no second press in its first moments. A feint is only a press that says it is one: on the way to the server presses bunch up,
/// so only the player's own client knows a hammered key from a second thought. Any other press during the cast does nothing.
package bool letsGo(const World world, ref Unit caster, SpellId pressed, bool again) @safe
{
    enum uint early = 300;                  // ours, ms
    if (!world.rules.exists(pressed))
        return false;
    // a second thought about something that never began, or is over, is no first one
    if (again && feintOf(world.rules, caster, world.rules.spell(pressed)) && (!caster.isCasting || baseOf(world.rules.spell(pressed)) != baseOf(world.rules.spell(caster.cast_.spell))))
        return true;
    if (!caster.isCasting)
        return false;
    const feints = feintOf(world.rules, caster, world.rules.spell(caster.cast_.spell)) > 0;
    if (!caster.cast_.ripe.number && !feints
        || baseOf(world.rules.spell(pressed)) != baseOf(world.rules.spell(caster.cast_.spell)))
        return false;
    if (feints)
        caster.cast_.feint |= again;
    else if (world.now >= caster.cast_.begins + fromMs(early))
        caster.cast_.letGo = true;
    return true;
}

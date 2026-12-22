/// Whom a helpful ability goes to.
module engine.client.helping;

import engine.game.defs : SpellFlag, SpellId;
import engine.game.space : mayHelp;
import engine.game.unit : UnitId;
import engine.game.world : World;

/// The chosen friend, otherwise the player: WoW's autoSelfCast. What cannot be cast on oneself goes to the only friend there is. Ours.
UnitId recipientOf(const World world, UnitId own, UnitId chosen, SpellId spell) @safe
{
    if (!world.rules.helps(spell))
        return chosen;
    const unit = &world.unit(own);
    const others = world.rules.spell(spell).flags.has(SpellFlag.othersOnly);
    if (chosen && world.exists(chosen) && mayHelp(*unit, world.unit(chosen)) && !(others && chosen == own))
        return chosen;
    if (!others)
        return own;
    UnitId only;
    foreach (ref other; world.units)
        if (other.id != own && mayHelp(*unit, other))
        {
            if (only)
                return UnitId.init;
            only = other.id;
        }
    return only;
}

/// Whom a helpful ability goes to.
module engine.client.helping;

import engine.game.defs : SpellFlag, SpellId;
import engine.game.space : mayHelp, mayRaise;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;

/// The chosen friend, otherwise the player: WoW's autoSelfCast. What cannot be cast on oneself goes to the only friend there is. Ours.
UnitId recipientOf(const World world, UnitId own, UnitId chosen, SpellId spell) @safe
{
    if (!world.rules.helps(spell))
        return chosen;
    const unit = &world.unit(own);
    const raises = world.rules.raises(spell);
    bool mayGet(const ref Unit other) { return raises ? mayRaise(*unit, other) : mayHelp(*unit, other); }
    const others = world.rules.spell(spell).flags.has(SpellFlag.othersOnly);
    if (chosen && world.exists(chosen) && mayGet(world.unit(chosen)) && !(others && chosen == own))
        return chosen;
    if (!others)
        return own;
    UnitId only;
    foreach (ref other; world.units)
        if (other.id != own && mayGet(other))
        {
            if (only)
                return UnitId.init;
            only = other.id;
        }
    return only;
}

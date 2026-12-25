/// Whom the small frames show: everybody in sight on one's own side and on the other.
module engine.client.partyframes;

import engine.game.space : canSee;
import engine.game.unit : Unit;
import engine.game.world : World;
import engine.uimodel.views : UnitView;

package void listSides(const World world, const ref Unit own, ref UnitView[] friends, ref UnitView[] enemies,
    scope UnitView delegate(const ref Unit unit) @safe viewOf) @safe
{
    size_t against;
    foreach (ref other; world.units)
    {
        if (other.apart)
            continue;
        against += other.side != own.side;
        if (world.mode && other.id != own.id && canSee(world, own, other))
            (other.side == own.side ? friends : enemies) ~= viewOf(other);
    }
    if (against < 2)            // the target's frame is enough
        enemies = null;
}

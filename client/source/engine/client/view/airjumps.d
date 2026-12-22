/// Who has just jumped again in the air. The bit of the body says so, for the player's own as for everybody else's.
module engine.client.view.airjumps;

import engine.client.view.moves : Moves;
import engine.core.math : Vec3;
import engine.game.collision : CollisionMap;
import engine.game.unit : Medium, UnitId;
import engine.game.world : World;

struct AirJumps
{
    private bool[] shown;

    void arrange(const Moves moves)
    {
        shown.length = moves.before.length > shown.length ? moves.before.length : shown.length;
        shown = moves.arranged(shown);
    }

    /// Once for each time off the ground: a correction that takes the bit back for a moment shows nothing twice.
    UnitId[] begun(const World world)
    {
        shown.length = world.units.length;
        UnitId[] who;
        foreach (i, ref unit; world.units)
        {
            const inAir = unit.alive && unit.body_.medium == Medium.air;
            if (inAir && unit.body_.airJumped && !shown[i])
                who ~= unit.id;
            shown[i] = inAir && (shown[i] || unit.body_.airJumped);
        }
        return who;
    }
}

/// The height of the floor under these feet, or far below them.
float floorUnder(const CollisionMap map, Vec3 feet)
{
    enum float ball = 0.05f, up = 0.3f, down = 12;      // ours, yards
    const ground = map.below(feet + Vec3(0, 0, up), ball, up + down);
    return feet.z + up - ball - (ground.found ? ground.drop : up + down);
}

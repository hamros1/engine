/// What one player knows of everybody's talents. A plan is nobody's business but the player's own.
module engine.server.talents;

import engine.game.defs : TalentId;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol : Talents;
import engine.server.translate : idOf;
import std.algorithm : map;
import std.array : array;

package struct TalentNews
{
    private Talents[uint] told;     /// by unit

    Talents[] changes(const World world, UnitId who, scope bool delegate(UnitId) @safe knows) @safe
    {
        Talents[] news;
        foreach (ref unit; world.units)
        {
            uint number = unit.id.value;
            if (!knows(unit.id))
            {
                told.remove(number);
                continue;
            }
            const old = told.get(number, Talents.init);
            auto now = Talents(cast(uint) world.now.number, idOf(unit.id), numbers(unit.talents),
                unit.id == who ? numbers(unit.planned) : null);
            if (now.active == old.active && now.planned == old.planned)
                continue;
            told[number] = now;
            news ~= now;
        }
        return news;
    }
}

private uint[] numbers(const TalentId[] ids) @safe
{
    return ids.map!(id => uint(id.value)).array;
}

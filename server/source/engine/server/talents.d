/// What one player knows of everybody's talents, and what is on offer. A plan and an offer are nobody's business but the player's own.
module engine.server.talents;

import engine.game.defs : TalentId;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.game.rounds : isBreak;
import engine.game.talents : onOffer;
import engine.protocol : Offer, Talents;
import engine.server.translate : fitting, idOf, msUntil;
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

/// Of the rows of which one cannot always have everything. Where nobody can win nothing is chosen, and nothing said.
package struct OfferNews
{
    private uint[][uint] told;      /// by row

    Offer[] changes(const World world, UnitId who) @safe
    {
        Offer[] news;
        if (!world.mode)
            return news;
        foreach (ref row; world.rules.tables.talentRows)
        {
            if (!row.offers)
                continue;
            const now = numbers(onOffer(world, world.unit(who), row.id));
            const old = row.id.value in told;
            if (old && *old == now)
                continue;
            told[row.id.value] = now.dup;
            news ~= Offer(cast(uint) world.now.number, row.id.value,
                now.length && isBreak(world) ? fitting!ushort(msUntil(world.rounds.begins, world.now)) : ushort(0), now.dup);
        }
        return news;
    }
}

private uint[] numbers(const TalentId[] ids) @safe
{
    return ids.map!(id => uint(id.value)).array;
}

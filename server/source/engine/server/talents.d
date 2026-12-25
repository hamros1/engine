/// What one player knows of everybody's talents. A plan is nobody's business but the player's own, and neither are the cheaper spirits.
module engine.server.talents;

import engine.game.defs : TalentId;
import engine.game.spirits : shownOf, termsOf;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import engine.protocol : Talents;
import engine.server.translate : idOf;
import std.algorithm : any, filter, map;
import std.array : array;

package struct TalentNews
{
    private Talents[uint] told;     /// by unit

    /// Another one stands there now, though it has the same number.
    void forget(UnitId unit) @safe
    {
        told.remove(unit.value);
    }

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
            auto now = Talents(cast(uint) world.now.number, idOf(unit.id), numbers(unit.id == who ? unit.talents : shownOf(world.rules, unit.talents)),
                unit.id == who ? numbers(unit.planned) : null, numbers(laterOf(world, unit)));
            if (now.active == old.active && now.planned == old.planned && now.later == old.later)
                continue;
            told[number] = now;
            news ~= now;
        }
        return news;
    }
}

private TalentId[] laterOf(const World world, const ref Unit unit) @safe
{
    return unit.talents.filter!((id) {
        const later = world.rules.talent(id).laterSpell;
        const terms = termsOf(world.rules, id);
        return later && unit.auras.any!(aura => aura.spell == later) || terms && terms.sleepsMs && !unit.asleep;
    }).array.dup;
}

private uint[] numbers(const TalentId[] ids) @safe
{
    return ids.map!(id => uint(id.value)).array;
}

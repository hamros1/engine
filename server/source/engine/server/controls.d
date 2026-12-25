/// What one player knows of everybody's shortened stuns and roots, and of schools that an interrupt locked.
module engine.server.controls;

import engine.core.time : Tick;
import engine.game.defs : School, SpellId;
import engine.game.unit : Diminishing, Unit, UnitId;
import engine.game.world : World;
import engine.protocol : ControlState, Diminished;
import engine.server.translate : fitting, idOf, msUntil;
import std.algorithm : max;
import std.traits : EnumMembers;

package struct ControlNews
{
    private struct Known
    {
        const(Diminishing)[] groups;
        Tick[School.max + 1] locked;
    }

    private Known[uint] told;       /// by unit

@safe:

    /// Another one stands there now, though it has the same number.
    void forget(UnitId unit)
    {
        told.remove(unit.value);
    }

    ControlState[] changes(const World world, scope bool delegate(UnitId) @safe knows)
    {
        ControlState[] news;
        foreach (ref unit; world.units)
        {
            uint number = unit.id.value;
            if (!knows(unit.id))
            {
                told.remove(number);
                continue;
            }
            const old = number in told;
            if (old ? old.groups == unit.diminishing && old.locked == unit.lockedUntil : !unit.diminishing.length && !unit.lockedBy)
                continue;
            told[number] = Known(unit.diminishing.dup, unit.lockedUntil);
            news ~= stateOf(world, unit);
        }
        return news;
    }
}

private ControlState stateOf(const World world, const ref Unit unit) @safe
{
    ControlState state = {tick: cast(uint) world.now.number, unit: idOf(unit.id)};
    foreach (ref entry; unit.diminishing)
        if (entry.active || entry.resets > world.now)
            state.groups ~= Diminished(cast(ubyte) entry.group.value, entry.uses, entry.active ? 0 : fitting!ushort(msUntil(entry.resets, world.now)));
    Tick last = world.now;
    foreach (school; EnumMembers!School)
        if (unit.lockedUntil[school] > world.now)
        {
            state.lockedSchools |= 1 << school;
            last = max(last, unit.lockedUntil[school]);
        }
    if (state.lockedSchools)
    {
        state.lockedBy = unit.lockedBy.value;
        state.lockedMs = fitting!ushort(msUntil(last, world.now));
    }
    return state;
}

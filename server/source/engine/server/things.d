/// The things of one area that can be used: hands every wish on to the rules, and tells everybody how they stand.
module engine.server.things;

import engine.game.objects : ObjectId, Objects, ObjectsPlan;
import engine.game.step : Command;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol : encodeFacing, ObjectRow, ObjectState;
import engine.server.area : Area;

package struct Things
{
    Objects objects;
    private ObjectRow[] told;

@safe:

    this(const ObjectsPlan plan)
    {
        objects = Objects(plan);
        told = rows;
    }

    /// Those that were used in this step.
    ObjectId[] after(Area area, World world)
    {
        auto done = objects.after(world);
        auto all = rows;
        if (all != told)
        {
            told = all;
            area.tellAll(state(world));
        }
        return done;
    }

    ObjectState state(const World world) const
    {
        return ObjectState(cast(uint) world.now.number, told.dup);
    }

    bool isEmpty() const
    {
        return !told.length;
    }

    private ObjectRow[] rows() const
    {
        ObjectRow[] all;
        objects.each((ref plan, used) {
            const at = plan.place.position;
            all ~= ObjectRow(plan.def.id.value, used, [at.x, at.y, at.z], encodeFacing(plan.place.facing));
        });
        return all;
    }
}

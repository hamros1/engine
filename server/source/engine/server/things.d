/// The things of one area that can be used: hands every wish on to the rules, and tells everybody how they stand.
module engine.server.things;

import engine.game.events : CastFailure;
import engine.game.objects : ObjectId, Objects, ObjectsPlan;
import engine.game.step : Command;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol : encodeFacing, ObjectRow, ObjectState, UseObject;
import engine.server.area : Area;
import engine.server.errand : Errand;
import engine.server.player : Player, Request;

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

    /// A wish to use one. If that takes a spell, the answer is that of a cast.
    void use(ref Player player, World world, UnitId who, const UseObject message)
    {
        const object = ObjectId(message.object), spell = objects.spellOf(object);
        if (spell)
        {
            if (message.request <= player.newestRequest)
                return;
            player.newestRequest = message.request;
            player.open ~= Request(message.request, spell);
        }
        const reason = objects.use(world, who, object, spell ? message.request : 0);
        if (spell && reason != CastFailure.none)
            player.answer(world, who, message.request, spell, reason);
    }

    void command(const ref Errand errand, World world, ref Command[] commands)
    {
        if (errand.isOn)
            objects.close(id => errand.mission.isClosed(id));
        objects.command(world, commands);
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
        objects.each((ref plan, used, closed) {
            const at = plan.place.position;
            all ~= ObjectRow(plan.def.id.value, used, closed, [at.x, at.y, at.z], encodeFacing(plan.place.facing));
        });
        return all;
    }
}

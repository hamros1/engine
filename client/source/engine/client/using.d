/// The things around the player that can be used: what the server says of them, and what a click on one does.
module engine.client.using;

import engine.client.online : Online;
import engine.client.play : Play;
import engine.client.view.things : Thing;
import engine.core.math : Vec3;
import engine.game.objects : mayReach, ObjectId;
import engine.game.unit : Body;
import engine.protocol.world : ObjectRow, UseObject;

package final class Using
{
    private Online online;
    private uint asked;                     /// the player lays hands on this one

    this(Online online)
    {
        this.online = online;
    }

    /// The order is that of somebody who is spoken to: first the distance, then the question.
    void use(Play play, uint object)
    {
        const row = find(object);
        if (!row || !play.world.unit(play.own).alive)
            return;
        if (!isNear(play, object))
            return play.presentation.hud.error("You are too far away");
        asked = play.presentation.looks.errands.object(object).spell ? object : 0;
        online.send(UseObject(object));
    }

    /// Whether the player still stands near enough.
    bool isNear(Play play, uint object) const
    {
        const row = find(object);
        return row && mayReach(play.world, play.own, Body(Vec3(row.position[0], row.position[1], row.position[2])));
    }

    /// Puts everything where the server says that it stands.
    void follow(Play play)
    {
        const isCasting = play.world.unit(play.own).isCasting;
        Thing[] all;
        foreach (ref row; online.client.world.objects)
        {
            const def = &play.presentation.looks.errands.object(row.object);
            all ~= Thing(row.object, def.name, row.used ? def.usedThing : def.restThing, Vec3(row.position[0], row.position[1], row.position[2]), row.facing * (6.283185307f / 65_536));
            if (row.object == asked && row.used)
            {
                if (isCasting && play.world.unit(play.own).cast_.spell == def.spell)
                    play.presentation.hud.error("Somebody was faster");
                asked = 0;
            }
        }
        play.presentation.things.all = all;
    }

    private const(ObjectRow)* find(uint object) const
    {
        foreach (i, ref row; online.client.world.objects)
            if (row.object == object)
                return &online.client.world.objects[i];
        return null;
    }
}

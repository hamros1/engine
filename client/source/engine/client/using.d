/// The things around the player that can be used: what the server says of them, and what a click on one does.
module engine.client.using;

import engine.client.online : Online;
import engine.client.play : Play;
import engine.client.view.things : Thing;
import engine.core.math : Vec3;
import engine.game.objects : mayReach, ObjectId;
import engine.game.unit : Body;
import engine.protocol.world : ObjectRow, UseObject;
import wire = engine.protocol.messages;
import std.algorithm : any, filter, map, sort, uniq;
import std.array : array;

package final class Using
{
    private Online online;
    private uint asked, request;            /// the player lays hands on this one, and the number of that cast

    this(Online online)
    {
        this.online = online;
    }

    /// The order is that of somebody who is spoken to: first the distance, then the question. What takes a spell is a cast, whose refusal says why.
    void use(Play play, uint object)
    {
        const row = find(object);
        const own = &play.world.unit(play.own);
        if (!row || row.used || !own.alive || online.client.world.match.phase == wire.MatchPhase.over)
            return;
        const def = &play.presentation.looks.errands.object(object);
        if (!isNear(play, object))
            return play.presentation.hud.error("You are too far away");
        if (row.closed)
            return play.presentation.hud.error(def.notYet);
        if (!def.spell)
            return online.send(UseObject(object));
        if (asked == object && own.isCasting && own.cast_.spell == def.spell)
            return;                         // they are at it
        asked = object;
        request = online.client.press(def.spell, 0, 0, 0, true).request;
        online.client.world.casts.submitted(request);
        online.send(UseObject(object, request));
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
        const world = &online.client.world;
        const rows = &play.presentation.looks.errands;
        const spell = asked ? rows.object(asked).spell.value : 0;
        /// Whether the cast for it is over, and like this.
        bool isOver(bool done)
        {
            return world.ended.any!(end => end.caster == world.area.you && end.spell == spell && (end.how == wire.CastEnd.launched) == done);
        }
        if (asked && isOver(true))
            asked = 0;                      // it was the player
        Thing[] all;
        foreach (ref row; world.objects)
        {
            const def = &rows.object(row.object);
            string[] hanging(bool leads)
            {
                return rows.papers.filter!(paper => paper.object.value == row.object && paper.leads == leads
                    && leads == online.client.book.any!(one => one.taken && one.mission == paper.mission.value)).map!(paper => paper.thing.idup).array.sort.uniq.array;
            }
            const isWanted = !row.used && world.mission.goals.any!(goal => goal.have < goal.need && rows.objectOf(goal.goal) == row.object);
            all ~= Thing(row.object, def.name, row.used ? def.usedThing : def.restThing, Vec3(row.position[0], row.position[1], row.position[2]),
                row.facing * (6.283185307f / 65_536), hanging(false), row.used, isWanted, hanging(true), rows.wayTo(row.object));
            if (row.object == asked && row.used)
            {
                play.presentation.hud.error("Somebody was faster");
                asked = 0;
            }
        }
        if (asked && (isOver(false) || world.answers.any!(answer => answer.request == request && answer.result != wire.CastResult.done)))
            asked = 0;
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

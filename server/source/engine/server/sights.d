/// Who looks into which other place: a village into its duels, and whoever duels around a flag into the village and into the other duels there.
module engine.server.sights;

import engine.game.unit : UnitId;
import engine.protocol.flags : crowdFrom, watchedEach, zonesEach;
import engine.protocol.duels : watchedFrom, watchedZones;
import engine.server.area : Outgoing;
import engine.server.areamaker : Running;
import engine.server.gate : Gate;
import engine.server.travel : Person;
import engine.server.watching : Watching;
import std.algorithm : any, canFind;

package struct Sights
{
    private enum uint crowd = uint.max;             /// instead of a number of its own: the village

    private static struct Sight
    {
        Running from, to;
        uint slot;                                  /// the numbers that those in to know it by
        Watching watching;
        bool[uint] told;                            /// who has been told of it, by session
    }

    private Sight[] all;

    /// Whoever is in to sees from now on what happens in from.
    void open(Running from, Running to)
    {
        uint slot;
        if (to.around is from)
            slot = crowd;
        else
            while (all.any!(one => one.to is to && one.slot == slot))
                slot++;
        const place = to.around ? to.around : to;   // where people meet: it never ends
        const first = slot == crowd ? crowdFrom : watchedFrom + slot * watchedEach;
        assert(slot == crowd || first + watchedEach <= crowdFrom && from.area.state.units.length < watchedEach);
        all ~= Sight(from, to, slot, new Watching(from.area, to.area, place.area, to.row.kind.sendEvery, first, watchedZones + (slot == crowd ? 100 : slot) * zonesEach));
    }

    /// How those in to call one who is in from. 0: they do not see them.
    ushort numberOf(const Running from, UnitId who, const Running to) const
    {
        foreach (ref one; all)
            if (one.from is from && one.to is to)
                return one.watching.known(who);
        return 0;
    }

    /// After everybody has heard of their own place, so that a newcomer knows already where they are.
    void tell(Gate gate, Running[] running, Person[uint] present)
    {
        Sight[] left;
        foreach (ref one; all)
        {
            if (!running.canFind!(area => area is one.to))
            {
                one.watching.end;
                continue;
            }
            const isThere = running.canFind!(area => area is one.from);
            const news = isThere ? one.watching.take : one.watching.farewell;
            const(Outgoing)[] whole;
            bool[uint] here;
            foreach (session, person; present)
            {
                if (person.loading || person.where !is one.to)
                    continue;
                const knows = session in one.told;
                if (!knows && !isThere)
                    continue;
                if (!knows && !whole.length)
                    whole = one.watching.introduction;
                foreach (ref message; knows ? news : whole)
                    gate.send(session, message.op, message.channel, message.body_);
                here[session] = true;
            }
            one.told = here;
            if (isThere)
                left ~= one;
        }
        all = left;
    }
}

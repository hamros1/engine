/// What the server says about the place itself: how the match or the mission stands, what lies on the ground, what is said there and where it leads. Handlers of ClientState, which mixes them in.
module engine.client.areanews;

import engine.protocol;

package mixin template AreaNews()
{
    @Handles(State.inArea) void on(in MatchState m)
    {
        heard(m.tick);
        world.hasMatch = true;
        world.match = MatchState(m.tick, m.phase, m.secondsLeft, m.winner, m.deaths.dup, m.startsInMs, m.round, m.won.dup, m.begins);
        if (m.phase == MatchPhase.over)
        {
            world.casts.finish();
            if (world.own)
                world.own.reset(world.reported);
            foreach (id, ref unit; world.units)
                if (!isWatched(id))             // it is not over for them
                    unit.track.finish();
        }
    }

    @Handles(State.inArea) void on(in MissionState m)
    {
        heard(m.tick);
        world.mission = MissionState(m.tick, m.mission, m.stage, m.outcome, m.goals.dup);
    }

    @Handles(State.inArea) void on(in ZoneAppeared m)
    {
        heard(m.tick);
        ZoneAppeared zone = m;
        if (zone.zone >= watchedZones)
            zone.side = world.sideOf(ushort.max, zone.side);
        world.zones[m.zone] = zone;
    }

    @Handles(State.inArea) void on(in ZoneGone m)
    {
        heard(m.tick);
        world.zones.remove(m.zone);
        world.zonesGone ~= m;
    }

    @Handles(State.inArea) void on(in TalkPage m)
    {
        known(m.unit);
        world.talk = m;
    }

    @Handles(State.inArea) void on(in PlaceList m)
    {
        world.places = m.all.dup;
        world.placesTold++;
    }
}

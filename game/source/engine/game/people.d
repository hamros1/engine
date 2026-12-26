/// People whom the computer plays: where they live and walk. What they say is in talks.
module engine.game.people;

import engine.core.ids : Id;
import engine.core.math : length, Vec3;
import engine.core.table : Key, MaxLength, Optional, Ref, Table;
import engine.core.time : fromMs, Tick;
import engine.game.defs : ClassDef, ClassId, MapId;
import engine.game.mapdata : MapDef;
import engine.game.looks : LookDef, LookId;
import engine.game.movement : Move;
import engine.game.space : distance;
import engine.game.unit : Body, Unit, UnitId;
import engine.game.world : World;
import std.algorithm : max;
import std.math : atan2;

alias PersonId = Id!"person";

@Table("people") struct PersonDef
{
    @Key PersonId id;
    @Optional @Ref!MapDef MapId map;        /// in every area on it, but not in a match. None: they come only when a mission brings them
    @MaxLength(24) string name;
    @Ref!ClassDef ClassId class_;           /// whose health they have, and whose body if they have none of their own
    ubyte level;
    @Optional @Ref!LookDef LookId look;     /// whose look they have, if not that of their class
    @MaxLength(8) string[] stops;           /// markers of the map. With one they stand there, with more they walk to each in turn and begin again
    uint restMs;                            /// at each stop. A foe uses the first spell of its class so often, or never
    uint listenMs;                          /// so long they stand and look at whoever spoke to them
    bool keeps;                             /// what found no room in somebody's bags, and gives it to them when they speak
    bool forges;                            /// clothes for whoever stands near. docs/PLANS.md, section 65
    bool foe;                               /// ours: stands on the other side at its one stop, for whoever wants to practise. It takes no step, and is whole again after a fight
}

/// Near enough to speak to each other: from middle to middle, as in the client's CGPlayer_C::HandleOnRightClick. The server asks the same.
bool mayTalk(const World world, const ref Unit one, const ref Unit other) @safe
{
    const rules = &world.rules.combat;
    return one.alive && other.alive && distance(one, other) <= rules.combatReach + rules.talkReach;
}

/// The way of one person, from stop to stop at a walk. It knows nothing of walls: the stops have to be in sight of each other. All ours.
struct Stroll
{
    private const(Body)[] stops;
    private uint restMs, listenMs;
    private size_t at;                      /// the stop where it is or goes
    private bool there;
    private Tick leaves;                    /// this stop
    private Tick tires;                     /// of a way that something blocks, and takes the next one
    private uint failed;                    /// so many ways in a row that did not end where they should
    private UnitId speaker;
    private Tick listens;                   /// until then
    private Tick held, restless;            /// since when they have been listening, and until when they walk on whoever speaks
    enum uint longestMs = 30_000, restlessMs = 10_000;      // ours: nobody can hold them for ever

@safe:

    this(const(Body)[] stops, uint restMs, uint listenMs)
    in (stops.length)
    {
        this.stops = stops;
        this.restMs = restMs;
        this.listenMs = listenMs;
    }

    void hear(const World world, UnitId speaker)
    {
        if (world.now < restless)
            return;                         // they answer, and go on
        this.speaker = speaker;
        if (world.now >= listens)
            held = world.now;
        const last = held + fromMs(longestMs);
        auto ends = world.now + fromMs(listenMs);
        if (stops.length > 1 && ends >= last)
        {
            ends = last;
            restless = last + fromMs(restlessMs);
        }
        if (tires.number)
            tires = tires + (ends - max(listens, world.now));   // standing is no reason to give the way up
        listens = ends;
    }

    Move next(const World world, const ref Unit unit)
    {
        const here = unit.body_.position;
        if (world.now < listens && world.exists(speaker))
        {
            const to = world.unit(speaker).body_.position - here;
            return Move(Vec3.init, atan2(to.y, to.x));
        }
        enum float near = 0.3f;
        auto way = stops[at].position - here;
        way.z = 0;
        if (length(way) <= near)
        {
            if (!there)
                leaves = world.now + fromMs(restMs);
            there = true;
            failed = 0;
            if (stops.length == 1 || world.now < leaves)
                return Move(Vec3.init, stops[at].facing);
            way = begin(world, here);
        }
        else if (there || !tires.number)
        {
            there = false;                  // something has moved it away, or it has just come
            tires = patience(world, way);
        }
        else if (world.now >= tires)
        {
            failed++;
            way = begin(world, here);
        }
        return Move(way, atan2(way.y, way.x), false, true);
    }

    /// They have been carried to where no way leads back, and somebody has to put them at this stop.
    bool isLost(out Body stop) const
    {
        enum uint enough = 3;                   // ours
        stop = stops[at];
        return failed >= enough;
    }

    private Vec3 begin(const World world, Vec3 here)
    {
        at = (at + 1) % stops.length;
        there = false;
        auto way = stops[at].position - here;
        way.z = 0;
        tires = patience(world, way);
        return way;
    }

    /// Twice as long as the way takes, and 5 s.
    private static Tick patience(const World world, Vec3 way)
    {
        return world.now + fromMs(cast(uint)(2000 * length(way) / world.rules.movement.walkSpeed) + 5000);
    }
}

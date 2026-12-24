/// One world that a player builds, while it is open: what stands there, who may do what, what is still to be saved, and what everybody there was told.
module engine.server.innerworld;

import engine.core.bytes : ByteWriter;
import engine.core.placing : NumberedPiece, Piece;
import engine.game.builtmap : BuildChange, BuiltMap;
import engine.game.building : Building, BuildFault, GuestRights, Right, Visitors;
import engine.game.collision : CollisionMap;
import engine.game.defs : MovementDef;
import engine.game.travel : endTravel;
import engine.game.unit : Body, Medium, UnitId;
import engine.game.worldrows : WorldTables;
import engine.protocol;
import engine.server.areamaker : Running;
import engine.server.arearows : AreaPlan;
import engine.server.characters : Blueprint, NamedAccount, WorldAnswer, WorldAsk, WorldState;
import engine.server.gate : Gate;
import engine.server.travel : Person;
import std.algorithm : canFind, filter, map, min, sort;
import std.array : array;

// the rules and the wire count the same things
static assert(cast(BuildRefusal)(BuildFault.tooManyPieces + 1) == BuildRefusal.tooManyPieces && cast(BuildRefusal)(BuildFault.changedSince + 1) == BuildRefusal.changedSince
    && BuildFault.max == BuildFault.changedSince);
static assert(Right.max == Right.own && cast(WorldRight) Right.visit == WorldRight.visit && cast(WorldRight) Right.build == WorldRight.build && cast(WorldRight) Right.own == WorldRight.own);
static assert(Visitors.max == Visitors.named && cast(WhoVisits) Visitors.friends == WhoVisits.friends && cast(WhoVisits) Visitors.named == WhoVisits.named);

package BuildRefusal refusalOf(BuildFault fault) @safe
{
    return cast(BuildRefusal)(fault + 1);
}

package final class InnerWorld
{
    /// What one person there has been told, by session.
    private static struct Guest
    {
        UnitId unit;                        /// another one of the same session is told everything anew
        uint sent;                          /// all pieces up to this number
        bool hasAll;
        const(Blueprint)[] prints;          /// still to be told
    }

    private static struct Step
    {
        BuildChange change;
        UnitId by;
        uint request;
    }

    const ulong owner;
    const string ownerName;
    package Building building;
    package GuestRights rights;
    package uint mood;
    package const(AreaPlan)* plan;          /// with a map of its own
    package Running where;                  /// null until the first one comes
    package double emptySince;
    private const WorldTables rows;
    private BuiltMap map;
    private Guest[uint] guests;
    private Step[] steps;                   /// since the last time that everybody was told
    private bool isMoodNew, areRightsNew;

    // saving
    private bool isStateNew, isAsked, isUrgent;
    private BuildChange onItsWay;
    private double dirtyAt;

    /// As it was saved, or empty.
    this(const WorldTables rows, const(AreaPlan)* row, ulong owner, string ownerName, const WorldAnswer saved)
    {
        this.rows = rows;
        this.owner = owner;
        this.ownerName = ownerName;
        building = new Building(rows, saved.pieces, saved.state.last);
        mood = saved.isNew ? rows.moods[0].id.value : saved.state.mood;
        rights.visitors = saved.state.visitors;
        foreach (one; saved.state.named)
            rights.named[one.account] = one.right;
        map = new BuiltMap(row.map, rows);
        map.put(BuildChange(saved.pieces.dup));
        map.commit();
        map.forgetSettled();
        plan = new const AreaPlan(row.area, row.kind, map.map, row.starts, row.people);
    }

    // ---- building

    /// It is done: solid with the next step, and told after it.
    package void changed(BuildChange change, UnitId by, uint request)
    {
        steps ~= Step(change, by, request);
        map.put(change);
    }

    package void setMood(uint mood)
    {
        this.mood = mood;
        isMoodNew = isStateNew = true;
    }

    package void setRights(GuestRights rights)
    {
        this.rights = rights;
        areRightsNew = isStateNew = true;
    }

    /// Between two steps of its area, before the next: what was built is there, and whoever stood in its way stands beside it. Whoever has fallen out of the
    /// space, or for whom there is no room, stands at the door again.
    package void step(const ref MovementDef movement)
    {
        if (steps.length)
            map.commit();
        const low = rows.rules[0].low, high = rows.rules[0].high;
        where.area.eachBody((ref Body one) @trusted {
            const at = one.position;
            const isInside = at.x >= low.x && at.x <= high.x && at.y >= low.y && at.y <= high.y && at.z >= low.z;
            if (isInside && (!steps.length || map.settle(movement, one)))
                return;
            endTravel(one);
            one.position = placeNear(movement, plan.starts[0].position);
            one.facing = plan.starts[0].facing;
            one.velocity = one.velocity.init;
            one.medium = Medium.air;            // the next step finds the ground
        });
        map.forgetSettled();
    }

    /// Where whoever comes stands: at the door, or beside what somebody has built there.
    package typeof(Body.position) placeNear(const ref MovementDef movement, typeof(Body.position) at) const
    {
        return map.placeNear(movement, at);
    }

    // ---- telling

    /// After the area has told its own. Name gives the name of somebody whom the owner knows, or nothing.
    package void tell(Gate gate, const Person[] here, Right delegate(ulong) rightOf, string delegate(ulong) nameOf)
    {
        Guest[uint] still;
        const tick = where.area.now;
        foreach (person; here)
        {
            void send(T)(const T message)
            {
                ByteWriter writer;
                encode(writer, message);
                gate.send(person.session, messageInfoFor!T.op, messageInfoFor!T.channel, writer.bytes);
            }
            const right = cast(WorldRight) rightOf(person.account);
            void tellRights()
            {
                NamedRight[] named;
                if (person.account == owner)
                    foreach (account; rights.named.keys.sort)
                        if (const name = nameOf(account))
                            named ~= NamedRight(name, cast(WorldRight) rights.named[account]);
                send(WorldRights(right, person.account == owner ? cast(WhoVisits) rights.visitors : WhoVisits.init, named));
            }
            auto known = person.session in guests;
            auto guest = known && known.unit == person.unit ? *known : Guest(person.unit);
            if (!known || known.unit != person.unit)
            {
                send(WorldBegins(tick, ownerName, right, mood, cast(ushort) min(building.pieces.length, ushort.max), cast(ushort) rows.rules[0].pieces));
                tellRights();
            }
            else
            {
                foreach (ref step; steps)
                    send(PiecesChanged(stepped, where.area.numberOf(step.by), step.by == person.unit ? step.request : 0, step.change.pieces, step.change.gone));
                if (isMoodNew)
                    send(SetMood(mood));
                if (areRightsNew)
                    tellRights();
            }
            if (!guest.hasAll)
                sendPart(guest, (const WorldPieces part) { send(part); });
            else if (guest.prints.length)
            {
                send(Blueprints(guest.prints[0].place, guest.prints[0].name, guest.prints[0].pieces.dup));
                guest.prints = guest.prints[1 .. $];
            }
            still[person.session] = guest;
        }
        foreach (session; guests.byKey)
            if (session !in still)
                isUrgent = true;
        guests = still;
        steps = null;
        isMoodNew = areRightsNew = false;
    }

    /// So many in each step, so nobody else waits for whoever has just come.
    private void sendPart(ref Guest guest, scope void delegate(const WorldPieces) send) const
    {
        enum atOnce = 100;
        const all = building.pieces;
        size_t from, to = all.length;
        while (from < to)
        {
            const middle = (from + to) / 2;
            if (all[middle].number <= guest.sent)
                from = middle + 1;
            else
                to = middle;
        }
        const part = all[from .. min(from + atOnce, $)];
        guest.hasAll = from + part.length == all.length;
        if (part.length)
            guest.sent = part[$ - 1].number;
        send(WorldPieces(guest.hasAll, part.dup));
    }

    /// What this one keeps. Told one in each step, after the pieces.
    package void tellPrints(uint session, const Blueprint[] prints)
    {
        if (auto guest = session in guests)
            guest.prints ~= prints;
    }

    // ---- saving

    private bool isDirty() const
    {
        return isStateNew || building.hasUnsaved;
    }

    /// Everything is saved, and nothing is on its way.
    package bool isSaved() const
    {
        return !isAsked && !isDirty;
    }

    /// Whether something is to be saved now: some time after the first change, or at once when somebody has left. One after the other, so what comes last is what stays.
    package bool mustSave(double now, out WorldAsk ask)
    {
        if (!isDirty)
        {
            isUrgent = false;
            return false;
        }
        if (dirtyAt != dirtyAt)
            dirtyAt = now;
        if (isAsked || !isUrgent && (now - dirtyAt) * 1000 < rows.rules[0].saveMs)
            return false;
        onItsWay = building.takeUnsaved;
        ask.kind = WorldAsk.Kind.keep;
        ask.owner = owner;
        ask.state = WorldState(mood, building.lastNumber, rights.visitors, rights.named.keys.sort.map!(account => NamedAccount(account, rights.named[account])).array);
        ask.pieces = onItsWay.pieces;
        ask.gone = onItsWay.gone;
        isAsked = true;
        isStateNew = isUrgent = false;
        dirtyAt = double.nan;
        return true;
    }

    /// What was refused is tried again with what comes next.
    package void saved(bool isDone)
    {
        isAsked = false;
        if (!isDone)
        {
            building.giveBack(onItsWay);
            isStateNew = true;
        }
        onItsWay = BuildChange.init;
    }

    /// The tick before the step in which the steps became solid.
    private uint stepped() const
    {
        return where.area.now ? where.area.now - 1 : 0;
    }
}

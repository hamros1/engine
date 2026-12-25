/// A server where players build worlds. Its village is flat: people come at 0 and 5 yards in turn, the red door is at 20 and leads back to 15. The island is the
/// real one, 60 by 60 yards: one comes to it at y -20, and its door is at -25.
module engine.server.test.worldtown;

import engine.core.math : Quat, Vec3;
import engine.core.placing : Piece, placingOf;
import engine.game.mapdata : buildCollision, MapSolidDef, MapTables, SolidKind;
import engine.game.defs : MapId;
import engine.game.unit : Body, Medium;
import engine.protocol;
import engine.server.arearows;
import engine.server.gate : GateRules;
import engine.server.items.bags : ItemRules;
import engine.server.test.house;
import engine.server.test.support;
import std.algorithm : filter, map;
import std.array : array;
import std.conv : text;
import std.math : PI;
import std.range : iota;

/// What a client knows of the world where it stands.
package struct Seen
{
    WorldBegins begins;
    Piece[uint] pieces;
    bool isWhole;
    size_t parts;
    PiecesChanged[] steps;
    BuildRefused[] refusals;
    WorldRights rights;
    Blueprints[] prints;
    uint mood;

    void read(ref Guest guest)
    {
        foreach (packet; guest.built)
            switch (packet.op)
            {
            case Opcode.worldBegins:
                const old = refusals;
                this = Seen(decode!WorldBegins(packet.body_));
                refusals = old.dup;
                mood = begins.mood;
                break;
            case Opcode.worldPieces:
                const part = decode!WorldPieces(packet.body_);
                assert(!isWhole && part.pieces.length <= 100);
                foreach (one; part.pieces)
                    pieces[one.number] = one.piece;
                isWhole = part.isLast;
                parts++;
                break;
            case Opcode.piecesChanged:
                auto step = decode!PiecesChanged(packet.body_);
                foreach (one; step.pieces)
                    pieces[one.number] = one.piece;
                foreach (uint gone; step.gone)
                    pieces.remove(gone);
                steps ~= step;
                break;
            case Opcode.buildRefused:
                refusals ~= decode!BuildRefused(packet.body_);
                break;
            case Opcode.worldRights:
                rights = decode!WorldRights(packet.body_);
                break;
            case Opcode.blueprints:
                prints ~= decode!Blueprints(packet.body_);
                break;
            case Opcode.setMood:
                mood = decode!SetMood(packet.body_).mood;
                break;
            default:
                assert(0);
            }
        guest.built = null;
    }
}

package struct Town
{
    House house;
    Guest[] guests;
    Seen[] seen;
    private uint request, input;

    this(size_t many, const ItemRules items = null)
    {
        auto rows = areaRows;
        const kind = rows.kinds.filter!(row => row.entry == AreaEntry.door).front;
        MapTables island;
        island.solids = [MapSolidDef(1, SolidKind.box, Vec3(0, 0, -6), Vec3(60, 60, 6))];
        AreaDef row = {id: AreaId(22), kind: kind.id, map: MapId(7), gate: GateId(2)};
        const AreaPlan beyond = {area: row, kind: kind, map: buildCollision(island), starts: [Body(Vec3(0, -20, 0), PI / 2)]};
        assert(!beyond.problem, beyond.problem);
        const GatePlan[] gates = [GatePlan(GateDef(GateId(2), rows.areas[1].map, "world_door", 1.2), Body(Vec3(20, 0, 0)), Body(Vec3(15, 0, 0))),
            GatePlan(GateDef(GateId(3), MapId(7), "door", 1.2), Body(Vec3(0, -25, 0)), Body(Vec3(0, -20, 0)))];
        house = House.open(GateRules.init, true, null, false, null,
            ["Anna", "Bodil", "Carl", "Doris", "Erik", "Frida", "Gustav", "Hedda", "Ivar", "Jonna", "Kalle", "Lisa", "Maja"], [beyond], gates, items);
        foreach (i; 0 .. many)
        {
            guests ~= house.login(cast(ubyte)(i + 1));
            seen ~= Seen();
        }
        run(0.3);
    }

    void run(double seconds)
    {
        for (; seconds > 0; seconds -= 1)
        {
            if (seconds >= 1)
                foreach (ref guest; guests)
                    guest.send(Ping(1, 1));
            house.run(seconds < 1 ? seconds : 1, guests.length.iota.map!(i => &guests[i]).array);
        }
        foreach (i, ref guest; guests)
        {
            guest.read();
            seen[i].read(guest);
        }
    }

    void tell(T)(size_t who, const T message)
    {
        guests[who].send(message);
        run(0.1);
    }

    void befriend(size_t a, size_t b)
    {
        tell(a, Relate(Wish.ask, nameOf(b)));
        tell(b, Relate(Wish.ask, nameOf(a)));
        assert(guests[a].others[nameOf(b)].kind == RelationKind.friend);
    }

    string nameOf(size_t who)
    {
        return house.memory is null ? null : ["Anna", "Bodil", "Carl", "Doris", "Erik", "Frida", "Gustav", "Hedda", "Ivar", "Jonna", "Kalle", "Lisa", "Maja"][who];
    }

    bool isIn(size_t who, string owner)
    {
        return guests[who].area.map == 7 && seen[who].begins.owner == owner;
    }

    Vec3 place(size_t who)
    {
        const person = personOf(who);
        return person.where.area.state.unit(person.unit).body_.position;
    }

    bool isAt(size_t who, Vec3 where)
    {
        import engine.core.math : length;

        return length(place(who) - where) < 0.01f;
    }

    private auto personOf(size_t who)
    {
        return house.matches.people[who + 1];
    }

    /// They are there, and fall if there is nothing below.
    void put(size_t who, Vec3 where)
    {
        auto person = personOf(who);
        person.where.area.put(person.unit, where);
        person.where.area.eachBody((ref one) { one.medium = Medium.air; });
    }

    /// The step that this wish came to, or why it was refused.
    BuildRefusal wish(T)(size_t who, T message)
    {
        message.request = ++request;
        const before = seen[who].refusals.length;
        tell(who, message);
        if (seen[who].refusals.length > before)
        {
            assert(seen[who].refusals[$ - 1].request == request);
            return seen[who].refusals[$ - 1].why;
        }
        assert(seen[who].steps[$ - 1].request == request, text(seen[who].steps));
        return cast(BuildRefusal) 0;
    }
}

package Piece post(float x, float y = 0, float z = 0)
{
    return Piece(3, placingOf(Vec3(x, y, z), Quat.init, 1), 0, true);
}

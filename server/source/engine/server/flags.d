/// The flags that stand where somebody was challenged, from the question to the end of the duel, and who has been told of them and of their border.
module engine.server.flags;

import engine.core.bytes : ByteWriter;
import engine.core.math : length, Vec3;
import engine.game.collision : Capsule, CollisionMap;
import engine.game.defs : MovementDef;
import engine.game.unit : Body, Medium;
import engine.protocol;
import engine.server.areamaker : Running;
import engine.server.gate : Gate;
import engine.server.translate : fitting, msUntil;
import engine.server.travel : Person;
import std.algorithm : any, canFind, count;
import std.math : atan2;

package final class Flags
{
    private static struct Flag
    {
        DuelFlag shown;
        Running around, duel;               /// no duel before a yes
        ulong[uint] told;                   /// by session: where they were, and how it stood
    }

    private Flag[] all;
    private uint last;
    private uint[uint] borders;             /// by session: when they will have fled, as they were told

    size_t countIn(const Running around) const
    {
        return all.count!(one => one.around is around && one.shown.state == FlagState.standing);
    }

    bool isNear(const Running around, Vec3 place, float yards) const
    {
        return all.any!(one => one.around is around && one.shown.state != FlagState.gone && length(placeOf(one) - place) < yards);
    }

    /// Between the two, or 0, 0, 0 without such a flag.
    Vec3 of(uint number) const
    {
        foreach (ref one; all)
            if (one.shown.number == number)
                return placeOf(one);
        return Vec3.init;
    }

    uint plant(Running around, const Body place, const DuelSide[2] sides)
    {
        Flag flag = {around: around};
        flag.shown = DuelFlag(++last, FlagState.standing, DuelEnd.none, false, [place.position.x, place.position.y, place.position.z], encodeFacing(place.facing), sides.dup);
        all ~= flag;
        return last;
    }

    void begin(uint number, Running duel)
    {
        foreach (ref one; all)
            if (one.shown.number == number)
                one.duel = duel;
    }

    /// Nobody fights here after all.
    void pull(uint number)
    {
        foreach (ref one; all)
            if (one.shown.number == number)
                one.shown.state = FlagState.gone;
    }

    /// It falls towards whoever has lost, who is named last.
    void fall(const Running duel, DuelEnd end, const DuelSide[] sides, Vec3 loser)
    {
        foreach (ref one; all)
        {
            if (one.duel !is duel)
                continue;
            one.shown.state = FlagState.fallen;
            one.shown.end = end;
            if (sides.length)
            {
                const way = loser - placeOf(one);
                one.shown.sides = sides.dup;
                one.shown.facing = encodeFacing(atan2(way.y, way.x));
            }
        }
    }

    /// Everybody in the place where they stand, and whoever duels there.
    void tell(Gate gate, Running[] running, Person[uint] present)
    {
        Flag[] left;
        foreach (ref one; all)
        {
            if (one.duel && !running.canFind!(area => area is one.duel))
                one.shown.state = FlagState.gone;
            const gone = one.shown.state == FlagState.gone;
            foreach (session, person; present)
            {
                if (person.loading || !person.where || person.where !is one.around && !(person.where.around is one.around && person.where.isAtFlag))
                    continue;
                const place = ulong(person.where.number.area) << 8, before = one.told.get(session, 0);
                if (before == (place | one.shown.state) || gone && before >> 8 != place >> 8)
                    continue;
                auto news = one.shown;
                news.yours = person.where is one.duel;
                send(gate, session, news);
                one.told[session] = place | one.shown.state;
            }
            if (!gone)
                left ~= one;
        }
        all = left;
        foreach (session, person; present)
            tellBorder(gate, session, person);
        foreach (session; borders.keys)
            if (session !in present)
                borders.remove(session);
    }

    private void tellBorder(Gate gate, uint session, const Person person)
    {
        const isIn = !person.loading && person.where && person.where.isAtFlag && !person.where.area.isOver;
        const world = isIn ? person.where.area.state : null;
        const until = isIn ? cast(uint) world.unit(person.unit).awayUntil.number : 0;
        if (until == borders.get(session, 0))
            return;
        borders[session] = until;
        if (isIn)                           // elsewhere they have been told of another place, and that is all
            send(gate, session, DuelBorder(until ? fitting!ushort(msUntil(world.unit(person.unit).awayUntil, world.now)) : ushort(0)));
    }

    private static Vec3 placeOf(const ref Flag flag)
    {
        const at = flag.shown.position;
        return Vec3(at[0], at[1], at[2]);
    }

    private static void send(T)(Gate gate, uint session, const T message)
    {
        ByteWriter writer;
        encode(writer, message);
        gate.send(session, messageInfoFor!T.op, messageInfoFor!T.channel, writer.bytes);
    }
}

@safe:

/// Halfway between the two, as in WoW, and on the ground there. In a wall, or over nothing, it stands with whoever asked.
Body flagPlace(const CollisionMap map, const ref MovementDef rules, const Body asks, const Body asked)
{
    import std.algorithm : max;
    enum thin = 0.3f, deep = 10;                    // yards. Ours
    Body found = {position: (asks.position + asked.position) * 0.5f, facing: asks.facing};
    auto from = found.position;
    from.z = max(asks.position.z, asked.position.z) + rules.stepHeight + thin;
    const ground = map.below(from, thin, deep);
    if (ground.found)
    {
        found.position.z = from.z - thin - ground.drop;
        const pole = Capsule(found.position + Vec3(0, 0, 0.05f), thin, rules.bodyHeight);
        if (map.isClear(asks.position + Vec3(0, 0, rules.bodyHeight), from, true) && map.deepest(pole).depth < 0.1f)
            return found;
    }
    return grounded(map, rules, asks);
}

/// The same place on the ground straight below: nobody hangs in the air while it counts down. Whoever swims, or has nothing below, stays.
Body grounded(const CollisionMap map, const ref MovementDef rules, const Body who)
{
    enum deep = 100;                                // yards. Ours: deeper than any map
    Body found = {position: who.position, facing: who.facing, medium: who.medium};
    if (who.medium != Medium.air)
        return found;
    const ground = map.below(who.position + Vec3(0, 0, rules.bodyRadius), rules.bodyRadius, deep);
    if (ground.found)
    {
        found.position.z -= ground.drop;
        found.medium = Medium.ground;
    }
    return found;
}

/// Can somebody stand, fall or swim here, without being in anything solid?
bool isPlace(const CollisionMap map, const ref MovementDef rules, const Body who)
{
    const feet = who.position;
    return map.deepest(Capsule(feet, rules.bodyRadius, rules.bodyHeight)).depth < rules.bodyRadius / 2
        && (who.medium == Medium.water || map.below(feet + Vec3(0, 0, rules.bodyRadius), rules.bodyRadius, 100).found);
}

@safe unittest // 10 yards apart on level ground it stands at 5. With a wall there it stands with whoever asked. Who is 3 yards up comes down
{
    import engine.game.mapdata : buildCollision, MapSolidDef, MapTables, SolidKind;
    MovementDef rules = {bodyRadius: 0.4, bodyHeight: 2, stepHeight: 1};
    MapTables tables = {solids: [MapSolidDef(1, SolidKind.box, Vec3(0, 0, -1), Vec3(100, 100, 1))]};
    const open = buildCollision(tables);
    const Body one = {position: Vec3(0, 0, 0)}, other = {position: Vec3(10, 0, 0)}, up = {position: Vec3(0, 0, 3), medium: Medium.air};
    const between = flagPlace(open, rules, one, other).position;
    assert(length(between - Vec3(5, 0, 0)) < 0.01f);
    const down = grounded(open, rules, up);
    assert(length(down.position) < 0.01f && down.medium == Medium.ground);
    assert(isPlace(open, rules, one));
    tables.solids ~= MapSolidDef(2, SolidKind.box, Vec3(5, 0, 0), Vec3(2, 20, 10));
    const walled = buildCollision(tables);
    assert(flagPlace(walled, rules, one, other).position == one.position);
    const Body inside = {position: Vec3(3.9f, 0, 0)};
    assert(!isPlace(walled, rules, inside) && isPlace(walled, rules, one));
}

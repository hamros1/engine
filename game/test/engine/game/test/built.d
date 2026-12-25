/// The solid side of what players build, on the real rows: changed block by block it is the same as made at once, and nobody stays inside anything.
module engine.game.test.built;

import engine.core.math : length, Quat, Vec3;
import engine.core.placing : NumberedPiece, Piece, Placing, placingOf;
import engine.core.random : Random;
import engine.core.table : Table;
import engine.core.tabletext : loadTables, rowNames;
import engine.core.time : ticksPerSecond;
import engine.game.builtmap : BuildChange, BuiltMap;
import engine.game.collision : CollisionMap;
import engine.game.defs : MovementDef;
import engine.game.mapdata : buildCollision, MapSolidDef, MapTables, SolidKind;
import engine.game.movement : capsuleAt, Move, MoveLimits, steer, stepBody;
import engine.game.rules : Rules;
import engine.game.test.support : baseline;
import engine.game.unit : Body, Medium;
import engine.game.worldrows : WorldTables;
import std.algorithm : countUntil;
import std.conv : text;
import std.math : abs, PI;
import std.traits : getUDAs;

package WorldTables worldRows() @safe
{
    string[string] files;
    static foreach (i; 0 .. WorldTables.tupleof.length)
    {{
        enum name = getUDAs!(typeof(WorldTables.tupleof[i][0]), Table)[0].name;
        files[name] = import(name ~ ".txt");
    }}
    return loadTables!WorldTables(files);
}

package uint thing(string name) @safe
{
    static immutable names = rowNames("world_things", import("world_things.txt"));
    return worldRows.things[names.countUntil(name)].id.value;
}

package Piece piece(string name, Vec3 at, float turn = 0, float scale = 1) @safe
{
    return Piece(thing(name), placingOf(at, Quat.around(Vec3(0, 0, 1), turn * PI / 180), scale), 0, true);
}

/// The island: 60 by 60 yards, and its top at 0.
private CollisionMap island() @safe
{
    MapTables map;
    map.solids = [MapSolidDef(1, SolidKind.box, Vec3(0, 0, -6), Vec3(60, 60, 6))];
    return buildCollision(map);
}

private Piece anyPiece(ref Random random, const WorldTables rows) @safe
{
    float within(float low, float high) { return low + (high - low) * random.below(10_000) / 10_000; }
    const axis = Vec3(within(-1, 1), within(-1, 1), within(-1, 1));
    const long_ = length(axis);
    const turning = random.below(3) ? Quat.around(long_ > 0.1f ? axis / long_ : Vec3(1, 0, 0), within(-PI, PI)) : Quat.init;
    return Piece(rows.things[random.below(cast(uint) rows.things.length)].id.value,
        placingOf(Vec3(within(-24, 24), within(-24, 24), within(-0.5f, 7)), turning, within(0.3f, 2)), 0, random.below(8) != 0);
}

@safe unittest // the rows are right, and there are 60 things in the six groups of the plan
{
    import engine.game.worldrows : ThingGroup;
    import std.algorithm : count;

    const rows = worldRows;
    assert(rows.problem is null, rows.problem);
    foreach (i, many; [16, 10, 10, 8, 8, 8])
        assert(rows.things.count!((ref const one) => one.group == cast(ThingGroup) i) == many);
}

@safe unittest // 400 pieces, 300 changes and three times 20 s of walking over them: the same blocks as made at once, and every step of the walk the same to the last bit
{
    const rows = worldRows;
    const movement = new Rules(baseline).movement;
    const ground = island;
    auto random = Random(60);
    auto grown = new BuiltMap(ground, rows);
    Piece[uint] now;
    uint last;
    foreach (round; 0 .. 3)
    {
        foreach (i; 0 .. round ? 0 : 400)
        {
            now[++last] = anyPiece(random, rows);
            grown.put(BuildChange([NumberedPiece(last, now[last])]));
        }
        foreach (i; 0 .. 100)
        {
            uint number = 1 + random.below(last);
            if (random.below(3))
            {
                now[number] = anyPiece(random, rows);
                grown.put(BuildChange([NumberedPiece(number, now[number])]));
            }
            else
            {
                now.remove(number);
                grown.put(BuildChange(null, [number]));
            }
            if (i % 7 == 0)
                grown.commit();
        }
        grown.commit();
        auto whole = new BuiltMap(ground, rows);
        foreach_reverse (number; 1 .. last + 1)     // in another order too
            if (auto one = number in now)
                whole.put(BuildChange([NumberedPiece(number, *one)]));
        whole.commit();
        assert(grown.isSameAs(whole));

        auto a = Body(Vec3(0, 0, 14)), b = a;
        a.medium = b.medium = Medium.air;
        size_t climbed;
        foreach (i; 0 .. 20 * ticksPerSecond)
        {
            if (i % 45 == 0)
            {
                const facing = random.below(628) / 100.0f;
                import std.math : cos, sin;
                const move = Move(Vec3(cos(facing), sin(facing), 0), facing, random.below(2) == 0);
                steer(a, move, true);
                steer(b, move, true);
            }
            stepBody(grown.map, movement, a, MoveLimits.init);
            stepBody(whole.map, movement, b, MoveLimits.init);
            assert(a == b);
            climbed += a.position.z > 0.5f;
            if (a.position.z < -20)
                a = b = Body(Vec3(0, 0, 14));
        }
        assert(climbed > 60, text(climbed));        // it did walk over pieces
    }
    foreach (number; 1 .. last + 1)
        grown.put(BuildChange(null, [number]));
    grown.commit();
    assert(grown.isSameAs(new BuiltMap(ground, rows)));
}

@safe unittest // ground with nothing on it is the ground: every step the same as on the map alone
{
    const movement = new Rules(baseline).movement;
    const ground = island;
    const built = new BuiltMap(ground, worldRows);
    auto a = Body(Vec3(-20, 3, 0)), b = a;
    steer(a, Move(Vec3(1, 0.3f, 0), 0, true), true);
    steer(b, Move(Vec3(1, 0.3f, 0), 0, true), true);
    foreach (_; 0 .. 600)
    {
        stepBody(ground, movement, a, MoveLimits.init);
        stepBody(built.map, movement, b, MoveLimits.init);
        assert(a == b);
    }
}

@safe unittest // by hand: a wall stops at its side less the body's radius, turned and larger too. What is not solid does not, and a plate that lies is walked on
{
    const movement = new Rules(baseline).movement;
    auto built = new BuiltMap(island, worldRows);
    Body walk(float seconds)
    {
        auto one = Body(Vec3(-5, 0, 0));
        steer(one, Move(Vec3(1, 0, 0), 0), true);
        foreach (_; 0 .. cast(int)(seconds * ticksPerSecond))
            stepBody(built.map, movement, one, MoveLimits.init);
        return one;
    }
    // 4 long, 0.25 through: turned by 90 degrees it is 0.125 before its middle, and twice as large 0.25
    built.put(BuildChange([NumberedPiece(1, piece("wall", Vec3(0, 0, 0), 90))]));
    built.commit();
    assert(abs(walk(2).position.x - (-0.125f - 1.0f / 3)) < 0.001f);
    built.put(BuildChange([NumberedPiece(1, piece("wall", Vec3(0, 0, 0), 90, 2))]));
    built.commit();
    assert(abs(walk(2).position.x - (-0.25f - 1.0f / 3)) < 0.001f);
    auto passes = piece("wall", Vec3(0, 0, 0), 90);
    passes.solid = false;
    built.put(BuildChange([NumberedPiece(1, passes)]));
    built.commit();
    assert(abs(walk(1).position.x - 2) < 0.02f);
    // a wall that lies on its side: a quarter turn about x takes its height, 3 yards, to y. It is 0.25 high then, and its lower side is 0.125 below 0
    built.put(BuildChange([NumberedPiece(1, Piece(thing("wall"), placingOf(Vec3(0, 1.5f, 0.5f), Quat.around(Vec3(1, 0, 0), PI / 2), 1), 0, true))]));
    built.commit();
    auto top = walk(5.0f / 7);
    assert(abs(top.position.x) < 0.2f && abs(top.position.z - 0.625f) < 0.001f && top.medium == Medium.ground, text(top.position));
}

@safe unittest // whoever stands where something solid appears ends on top of it or beside it, and never below a floor. Whose floor is taken away falls
{
    const movement = new Rules(baseline).movement;
    auto built = new BuiltMap(island, worldRows);
    Body put(Body one, uint number, const Piece what)
    {
        built.put(BuildChange([NumberedPiece(number, what)]));
        built.commit();
        assert(built.settle(movement, one));
        built.forgetSettled();
        const body_ = capsuleAt(movement, one.position);
        assert(built.map.deepest(body_).depth < 0.011f && built.map.isClear(body_.bottom, body_.top, true));
        return one;
    }
    // a chest of 0.625: up on it is nearer than beside it, which is 0.5 + 0.333 along x and 0.3125 + 0.333 along y. In steps of a quarter both are 0.75, and up comes first
    const onChest = put(Body(Vec3(0, 0, 0)), 1, piece("chest", Vec3(0, 0, 0)));
    assert(abs(onChest.position.z - 0.625f) < 0.001f && onChest.position.x == 0 && onChest.medium == Medium.ground, text(onChest.position));
    // inside a rock of 3 across and 2.5 high, 1 from its middle: 0.5 + 0.333 to the side, at 1 for a step of a quarter
    const beside = put(Body(Vec3(11, 0, 0)), 2, piece("large_rock", Vec3(10, 0, 0)));
    assert(abs(beside.position.x - 12) < 0.01f && abs(beside.position.z) < 0.001f, text(beside.position));
    // in the middle of a cliff ten times as large nothing is near
    auto lost = Body(Vec3(-10, 0, 0));
    built.put(BuildChange([NumberedPiece(3, piece("cliff", Vec3(-10, 0, -1), 0, 10))]));
    built.commit();
    assert(!built.settle(movement, lost));
    // and whoever comes there stands on top of it, 80 yards higher and 1 lower
    assert(abs(built.placeNear(movement, Vec3(-10, 0, 0)).z - 79) < 0.01f && built.placeNear(movement, Vec3(-10, 25, 0)) == Vec3(-10, 25, 0));
    built.put(BuildChange(null, [3]));
    built.commit();
    built.forgetSettled();
    // a room: whoever stands on its upper floor stays above it when a rock comes, and whoever is below does not come up through it
    foreach (x; [-2, 2])
        foreach (y; [-2, 2])
            built.put(BuildChange([NumberedPiece(10 + (x + 2) / 2 + (y + 2) / 4 * 5, piece("large_plate", Vec3(x, 20 + y, 3)))]));
    built.commit();
    built.forgetSettled();
    const above = put(Body(Vec3(0, 20, 3.25f)), 4, piece("small_rock", Vec3(0, 20, 3.25f)));
    assert(above.position.z >= 3.25f - 0.001f);
    const below = put(Body(Vec3(1, 21, 0)), 5, piece("large_rock", Vec3(1, 21, 0)));
    assert(below.position.z < 1, text(below.position));
    // the plates are taken away under whoever stands on them
    built.put(BuildChange(null, [4, 5, 10, 11, 12, 13, 14, 15, 16, 17, 18]));
    built.commit();
    auto falls = Body(Vec3(1, 19, 3.25f));
    assert(built.settle(movement, falls) && falls.medium == Medium.air && falls.position == Vec3(1, 19, 3.25f));
}

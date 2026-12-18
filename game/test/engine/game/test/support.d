/// The real data, and small helpers for tests of the rules.
module engine.game.test.support;

import engine.core.ids : Id;
import engine.core.math : Vec3;
import engine.core.table : Table;
import engine.core.tabletext : loadTables;
import engine.core.time : fromMs;
import engine.game.collision : CollisionMap;
import engine.game.defs;
import engine.game.events;
import engine.game.mapdata;
import engine.game.rules : Rules;
import engine.game.step;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : filter, map;
import std.array : array;
import std.conv : to;
import std.math : PI;
import std.string : indexOf, lineSplitter, startsWith, strip;
import std.sumtype : match;
import std.traits : getUDAs;

enum mage = ClassId(1), rogue = ClassId(2);
enum elimination = ModeId(1);

Tables baseline() @safe
{
    return load!Tables;
}

MapTables smallArena() @safe
{
    return load!MapTables;
}

private T load(T)() @safe
{
    string[string] files;
    static foreach (i; 0 .. T.tupleof.length)
    {{
        enum name = getUDAs!(typeof(T.tupleof[i][0]), Table)[0].name;
        files[name] = import(name ~ ".txt");
    }}
    return loadTables!T(files);
}

/// Level ground and nothing on it.
CollisionMap flatGround() @safe
{
    MapTables map;
    map.solids = [MapSolidDef(1, SolidKind.box, Vec3(0, 0, -1), Vec3(400, 400, 1))];
    return buildCollision(map);
}

/// The id of a row of spells.txt, so that tests can say which spell they mean.
SpellId spell(string name) @safe
{
    uint[string] ids;
    string row;
    foreach (line; import("spells.txt").lineSplitter)
    {
        if (line.startsWith("["))
            row = line[1 .. line.indexOf(']')];
        else if (line.startsWith("id = "))
            ids[row] = line[5 .. $].strip.to!uint;
    }
    return SpellId(ids[name]);
}

/// Everything hits, nothing is critical, and what happens only sometimes never does: the rest can be worked out by hand.
Tables withoutLuck() @safe
{
    auto tables = baseline();
    tables.combatRules[0].meleeMiss = tables.combatRules[0].spellMiss = -1000;
    foreach (ref row; tables.classStats)
        if (row.stat == Stat.meleeCrit || row.stat == Stat.spellCrit || row.stat == Stat.dodge || row.stat == Stat.parry)
            row.value = -1000;
    tables.classStats ~= ClassStatDef(cast(uint) tables.classStats.length + 1, rogue, 80, Stat.spellCrit, -1000);
    foreach (ref row; tables.procs)
    {
        row.perMinute = 0;
        if (row.chance < 100)
            row.chance = 0;
    }
    return tables;
}

/// The proc of this aura always happens.
Tables always(Tables tables, string aura) @safe
{
    foreach (ref row; tables.procs)
        if (row.spell == spell(aura))
        {
            row.perMinute = 0;
            row.chance = 100;
        }
    return tables;
}

/// Two units facing each other.
World duel(Tables tables, ClassId a, ClassId b, float yards, ulong seed = 1) @safe
{
    auto world = new World(new Rules(tables), flatGround(), elimination, seed);
    world.spawn(a, 80, 0, Body(Vec3(0, 0, 0), 0));
    world.spawn(b, 80, 1, Body(Vec3(yards, 0, 0), PI));
    return world;
}

enum first = UnitId(1), second = UnitId(2);

Command use(UnitId unit, string name, UnitId target = UnitId.init) @safe
{
    return Command(unit, typeof(Command.action)(UseSpell(spell(name), target)));
}

/// Only this, without the auto attack that some abilities begin.
Command[] useOnly(UnitId unit, string name, UnitId target) @safe
{
    return [use(unit, name, target), order(unit, StopAttack())];
}

Command order(T)(UnitId unit, T action) @safe
{
    return Command(unit, typeof(Command.action)(action));
}

/// The commands are given in the first of the steps.
GameEvent[] play(World world, uint ms, const Command[] commands...) @safe
{
    GameEvent[] all;
    foreach (i; 0 .. fromMs(ms).count)
        all ~= step(world, i == 0 ? commands : null).dup;
    return all;
}

T[] only(T)(const GameEvent[] events) @safe
{
    T[] found;
    foreach (ref event; events)
        event.match!((const T e) { found ~= e; }, (const _) {});
    return found;
}

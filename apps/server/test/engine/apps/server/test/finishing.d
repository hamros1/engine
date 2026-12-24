/// A computer that wants to go to the place finishes what it casts or holds, on the real rows of our own classes.
module engine.apps.server.test.finishing;

import engine.assets.content : Content;
import engine.core.math : Vec3;
import engine.game.channel : heldBy;
import engine.game.defs;
import engine.game.launch : trigger;
import engine.game.mapdata : buildCollision, MapSolidDef, MapTables, SolidKind;
import engine.game.partner : Partner;
import engine.game.rules : Rules;
import engine.game.step : step;
import engine.game.unit : Body, UnitId;
import engine.game.world : World;
import std.conv : text;
import std.math : PI;

unittest // what a class holds on somebody ends when it looks away. The enemy goes from 14.9 to 15.1 yards, the point lies behind, and nothing tears
{
    const rules = new Rules(Content.named("../..", "free").load!Tables);
    MapTables flat;
    flat.solids = [MapSolidDef(1, SolidKind.box, Vec3(0, 0, -1), Vec3(400, 400, 1))];
    const one = UnitId(1), enemy = UnitId(2);
    uint seen;
    foreach (ref row; rules.tables.classSpells)
    {
        const spell = rules.spell(row.spell);
        if (!spell.flags.has(SpellFlag.channelled) || !rules.isHarmful(row.spell))
            continue;
        auto world = new World(rules, buildCollision(flat), ModeId(4), 1);
        world.spawn(row.class_, 80, 0, Body(Vec3(10, 0, 0), 0));
        world.spawn(ClassId(3), 80, 1, Body(Vec3(24.9f, 0, 0), PI));
        auto partner = Partner(true);
        foreach (_; 0 .. 481)
            step(world, null);
        trigger(world, world.unit(one), row.spell, enemy);
        step(world, null);
        if (!heldBy(world, one).spell)
            continue;
        seen++;
        world.unit(enemy).body_.position.x = 25.1f;
        foreach (_; 0 .. 30)
        {
            step(world, partner.think(world, one));
            assert(heldBy(world, one).spell == row.spell, text(row.spell));
        }
    }
    assert(seen, "no class holds anything");
}

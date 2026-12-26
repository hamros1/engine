/// What fills the whole screen, with a few on a side and with many, on the real rows.
module engine.apps.studio.test.crowds;

import engine.apps.studio.screen : hudOf;
import engine.apps.studio.tables : LookTables, visualsOf;
import engine.apps.studio.test.effects : armed;
import engine.apps.studio.test.livingweapon : duel;
import engine.apps.studio.test.tooltips : testFonts;
import engine.assets.content : Content;
import engine.client.view.crowd : crowdOf;
import engine.client.view.eclipse : Eclipse;
import engine.client.view.stage : Stage;
import engine.client.view.visuals : Visuals;
import engine.core.math : Mat4, Vec3, Vec4;
import engine.game.defs : ClassId, SpellId;
import engine.game.unit : Body, UnitId;
import engine.game.world : World;
import engine.uimodel.views : RecapLine, RecapView, ScreenView, UnitView;
import std.algorithm : find, max;
import std.conv : text;
import std.math : abs;

private World fight(int each)
{
    auto world = duel(ClassId(4));
    foreach (i; 2 .. 2 * each)
        world.spawn(ClassId(3), 80, cast(ubyte)(i % 2), Body(Vec3(i, 5, 0), 0));
    return world;
}

unittest // Four on one side are a crowd and three are none, nor is the fourth who only looks on
{
    const rows = Content.named("../..", "free").load!LookTables.crowds;
    assert(crowdOf(rows, fight(1)) is null && crowdOf(rows, fight(3)) is null);
    auto world = fight(4);
    assert(crowdOf(rows, world) !is null);
    world.units[$ - 1].apart = true;
    assert(crowdOf(rows, world) !is null);
    world.units[$ - 2].apart = true;
    assert(crowdOf(rows, world) is null);
}

unittest // The black frame of a great power is for everybody among six. Among eight only its caster has it. What it shows at its place is for all
{
    const looks = Content.named("../..", "free").load!LookTables;
    auto fighter = armed();
    const kit = looks.visualKits.find!(row => row.forAll && row.blackMs)[0].id;
    foreach (each; [3, 4])
        foreach (own; [1, 2])
        {
            auto stage = new Stage(looks.weaponMotions, looks.spellMotions);
            foreach (i; 0 .. 2 * each)
                stage.add(fighter.look, 0);
            auto fx = new Visuals(visualsOf(looks), stage, UnitId(own), 2 * each, fight(each));
            fx.airJump(UnitId(2), kit, 0);
            assert(fx.drama.black(1) == (each == 3 || own == 2) && fx.active.length, text(each, " ", own));
        }
}

unittest // The light goes out within half a second for whoever winds up a blow against all, and for the other side. In a crowd it does not for a friend of theirs
{
    auto world = fight(4);                      // the first, third, fifth and seventh are on one side
    world.units[0].cast_.spell = SpellId(614);
    foreach (i, own; [UnitId.init, UnitId(1), UnitId(2), UnitId(3)])
    {
        Eclipse eclipse;
        eclipse.advance(world, 0.5f, own);
        assert(eclipse.dark == (i < 3 ? 1 : 0), text(own));
    }
}

private ScreenView six()
{
    ScreenView view;
    foreach (i; 1 .. 12)
    {
        UnitView one = {there: true, unit: i + 1, name: "Somebody", alive: true, health: 50, maxHealth: 100, hostile: i > 5};
        (i > 5 ? view.enemies : view.friends) ~= one;
    }
    return view;
}

unittest // The sheet of whoever fell, with twelve lines, stands in the middle of the left side, but never higher than under the five frames of the team, and ends on the screen
{
    const content = Content.named("../..", "free");
    const rows = content.load!LookTables;
    foreach (size; [[1600, 900], [1280, 720], [800, 900]])
    {
        auto hud = hudOf(rows, content);
        hud.resize(size[0], size[1], testFonts(rows), hud.unitIn(size[0], size[1]));
        Vec4 place(ScreenView view)
        {
            foreach (i; 0 .. 2)             // the places are those of the last picture
            {
                hud.show(view, 0.1f);
                hud.draw(Mat4.init, unit => Vec3(0, 0, 0));
            }
            return hud.sheet;
        }
        RecapView recap = {fell: true, lines: new RecapLine[12], unused: ["Harden"], seconds: 10};
        hud.showRecap(recap);
        const alone = place(ScreenView.init), under = place(six), unit = (alone.z - alone.x) / 420;
        // the frames begin 60 from the top at the scale of the large ones, 0.8, which is 48, and are 42 apart. The title takes 20, and 8 are free
        assert(abs(under.y / unit - max(48 + 5 * 42 + 20 + 8, alone.y / unit)) < 1 && under.w <= size[1], text(size, " ", under, " ", unit));
        assert(abs(alone.y + alone.w - size[1]) < 2, text(alone));
    }
}

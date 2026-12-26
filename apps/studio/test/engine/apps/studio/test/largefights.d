/// The small frames of a fight with many on a side, on the real rows of the interface.
module engine.apps.studio.test.largefights;

import engine.apps.studio.screen : hudOf;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.tooltips : testFonts;
import engine.assets.content : Content;
import engine.client.hud : Hud, Spot;
import engine.core.math : Mat4, Vec3, Vec4;
import engine.uimodel.views : ScreenView, UnitView;
import std.algorithm : any, min;
import std.conv : text;
import std.math : abs;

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

unittest // Six against six at 1600 by 900 and at 800 by 900: everybody has a frame that takes a click, and nothing of them lies in the middle third of the picture
{
    const content = Content.named("../..", "free");
    const rows = content.load!LookTables;
    foreach (width; [1600, 800])
    {
        auto hud = hudOf(rows, content);
        // 900 / 768 * 0.9, or less where the bars, 1136 wide, would not fit
        const unit = min(width / 1136.0f, 900 / 768.0f * 0.9f);
        hud.resize(width, 900, testFonts(rows), hud.unitIn(width, 900));
        hud.show(six, 0.1f);
        hud.draw(Mat4.init, unit => Vec3(0, 0, 0));
        // friends begin 20 from the left and 60 from the top, enemies end 100 from the right and begin 120 from the top. They are 158 wide and 42 apart
        foreach (i; 0 .. 11)
        {
            const enemy = i > 4, x = enemy ? width - (100 + 79) * unit : (20 + 79) * unit, y = ((enemy ? 120 + 42 * (i - 5) : 60 + 42 * i) + 10) * unit;
            assert(hud.spotAt(x, y) == Spot(Spot.Kind.member, i + 2), text(width, " ", i, " ", hud.spotAt(x, y)));
        }
        // two marks beside them: 5 + 28 + 4 + 22
        assert((20 + 158 + 59) * unit < width / 3.0f && (100 + 158 + 59) * unit < width / 3.0f, text(unit));
        // two enemies have the large frames again, which begin elsewhere
        auto few = six;
        few.friends.length = 1;
        few.enemies.length = 2;
        hud.show(few, 0.1f);
        hud.draw(Mat4.init, unit => Vec3(0, 0, 0));
        assert(hud.spotAt(width - (100 + 30) * unit, (120 + 10) * unit).kind != Spot.Kind.member);
    }
}

unittest // Each of the eleven others has the colour of their own class in the small frames too, dark at the bottom of the bar: seven tenths of it and three of the ink, 0.03, 0.02 and 0.05
{
    const content = Content.named("../..", "free");
    const rows = content.load!LookTables;
    auto hud = hudOf(rows, content);
    hud.resize(1600, 900, testFonts(rows), hud.unitIn(1600, 900));
    auto view = six;
    foreach (i, ref one; view.friends)
        one.healthColour = Vec4(0, 0.1f * (i + 1), 1, 1);
    foreach (i, ref one; view.enemies)
        one.healthColour = Vec4(1, 0.1f * (i + 1), 0, 1);
    hud.show(view, 0.1f);
    const paint = hud.draw(Mat4.init, unit => Vec3(0, 0, 0)).triangles;
    bool there(Vec4 full)
    {
        return paint.any!((ref const corner) => abs(corner.colour.x - full.x * 0.7f - 0.009f) < 0.002f && abs(corner.colour.y - full.y * 0.7f - 0.006f) < 0.002f && abs(corner.colour.z - full.z * 0.7f - 0.015f) < 0.002f);
    }
    foreach (ref one; view.friends ~ view.enemies)
        assert(there(one.healthColour), text(one.unit));
    assert(!there(Vec4(0, 0.6f, 1, 1)));
}

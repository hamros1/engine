/// How large the texts over the fight are in a small window and in a wide one, on the real rows. Worked out by hand from data/ui.
module engine.apps.studio.test.textsizes;

import engine.apps.studio.screen : hudOf;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.tooltips : testFonts;
import engine.assets.content : Content;
import engine.client.banner : Banner, Mood;
import engine.client.hud : Hud;
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.scene.flat : DrawList, FlatVertex;
import engine.ui.ui : Ui;
import engine.uimodel.views : CastEnd, CastView, FrameOf, HeldView, ScreenView;
import std.algorithm : canFind, max, min;
import std.conv : text;
import std.math : abs;

private enum uint[2][3] windows = [[3440, 1440], [1600, 900], [1280, 720]];

unittest // In pixels. Over the heads the diagonal of 3729, 1836 and 1469 has 1280 units, and elsewhere a unit is 1.6875, 1.0547 and 0.9375. Over the heads the least counts in the two small ones
{
    const content = Content.named("../..", "free");
    const rows = content.load!LookTables;
    const names = content.namesIn("text_styles");
    void are(string name, uint[3] pixels)
    {
        foreach (i, size; windows)
            foreach (n, ref style; rows.textStyles)
                if (names[n] == name)
                    assert(Ui.pixelsOf(style, size[0], size[1]) == pixels[i], text(name, " ", size, " ", Ui.pixelsOf(style, size[0], size[1])));
        assert(names.canFind(name));
    }
    foreach (n, ref style; rows.textStyles)
        assert(content.files.has(style.font), text(names[n], " has no font in this set"));
    are("plateName", [25, 12, 12]);
    are("plateLevel", [22, 11, 11]);
    are("plateCast", [24, 12, 10]);
    are("error", [23, 14, 13]);
    are("heldWords", [22, 14, 12]);
    are("hit", [41, 25, 23]);
    are("hitCritical", [61, 38, 34]);
}

unittest // The name of a strong control, for whoever put it there, is 81 units high and 123 longer than its letters, which are 0.62 of that. Its middle is 230.5 from the top, 27 in 100 of the height of a large window, where it was. The longest of the four leaves a quarter of a wide window free, and all fit into a small one
{
    const content = Content.named("../..", "free");
    const rows = content.load!LookTables;
    foreach (i, size; windows)
    {
        const width = size[0], height = size[1];
        auto ui = new Ui(rows.widgets, rows.textStyles, rows.colours);
        const swept = ui.create("swept");
        ui.resize(width, height, testFonts(rows));
        ui.draw;
        const place = ui.placeOf(swept), unit = [1.6875f, 1.0546875f, 0.9375f][i];
        assert(abs(place.w - place.y - 81 * unit) < 0.01f && abs((place.y + place.w) / 2 - 230.5f * unit) < 0.01f, text(place));
        foreach (word; ["SLEEP", "SWALLOW", "BLACKOUT", "STONE PRISON"])
        {
            Banner banner;
            banner.say(word, Mood.order);
            banner.show(0.4f);
            FlatVertex[] paint;
            banner.draw(paint, Vec2(width, height), place, 0);
            float left = width, right = 0, top = height, foot = 0;
            foreach (ref corner; paint)
            {
                left = min(left, corner.place.x);
                right = max(right, corner.place.x);
                top = min(top, corner.place.y);
                foot = max(foot, corner.place.y);
            }
            assert(left > 0 && right < width && foot - top < 110 * unit, text(size, word, [left, right, top, foot]));
            assert(i || right - left < 0.5f * width, text(word, right - left));
        }
    }
}

unittest // Whoever is caught in the middle of a cast reads the card, and nothing of the broken cast lies on it. Once they are free it is there again for the rest of its second
{
    const content = Content.named("../..", "free");
    const rows = content.load!LookTables;
    size_t[2] drawn(bool casts, bool held)
    {
        auto hud = hudOf(rows, content);
        hud.resize(1600, 900, testFonts(rows));
        ScreenView view;
        if (casts)
        {
            view.player.cast_ = CastView(true, "Beam", "", 1, 2);
            hud.show(view, 0);
            hud.castEnded(FrameOf.player, CastEnd.interrupted);
            view.player.cast_ = CastView.init;
        }
        if (held)
            view.held = HeldView("Sleep", "Any damage wakes you", 300, 0.8f, 5);
        hud.show(view, 0.1f);
        const list = hud.draw(Mat4.init, unit => Vec3.init);
        return [list.quads.length, list.triangles.length];
    }
    const nothing = drawn(false, false);
    assert(drawn(true, false)[0] > nothing[0] && drawn(true, false)[1] > nothing[1]);
    assert(drawn(true, true) == drawn(false, true) && drawn(false, true)[1] > nothing[1]);
}

unittest // What flies up from a blow is 85 in 100 of what it was: 0.0102 of the diagonal for the lightest and 0.0221 for the heaviest, which is 19 and 41 pixels in 1600 by 900
{
    const rows = Content.named("../..", "free").load!LookTables;
    auto ui = new Ui(rows.widgets, rows.textStyles, rows.colours);
    const root = ui.create("flying");
    const light = ui[root].size.y / 1280, heaviest = ui[ui.part(root, "heaviest")].size.y / 1280;
    assert(abs(light - 0.0102f) < 1e-6 && abs(heaviest - 0.0221f) < 1e-6, text(light, " ", heaviest));
}

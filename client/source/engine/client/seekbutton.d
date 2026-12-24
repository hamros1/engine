/// The button to look for a match, drawn by code: a torn strip of paper with a red seal. While one looks it is ink with a burning edge. All ours.
module engine.client.seekbutton;

import engine.client.ink;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : SeekView;
import std.algorithm : max;
import std.conv : text;
import std.math : sin;

package struct SeekButton
{
    private enum Vec4 red = Vec4(0.80f, 0.10f, 0.10f, 1), warm = Vec4(1, 0.72f, 0.28f, 1);

    WidgetId root;
    private SeekView view;
    private string words;           /// while nobody looks
    private float clock = 0, pressed = 0;

    this(Ui ui, WidgetId root, string words)
    {
        this.root = root;
        this.words = words;
    }

    /// It gives way for a moment.
    void press()
    {
        pressed = 0.12f;
    }

    void show(Ui ui, SeekView view, float seconds)
    {
        this.view = view;
        clock += seconds;
        pressed = max(0, pressed - seconds);
        ui[root].shown = view.there;
    }

    void draw(Ui ui, ref FlatVertex[] paint, float unquiet) const
    {
        if (!view.there)
            return;
        const place = ui.placeOf(root), one = (place.w - place.y) / ui[root].size.y * (pressed > 0 ? 0.94f : 1);
        const middle = Vec2((place.x + place.z) / 2, (place.y + place.w) / 2), half = Vec2(place.z - place.x, place.w - place.y) * 0.5f;
        const share = pressed > 0 ? 0.94f : 1;
        const box = Vec4(middle.x - half.x * share, middle.y - half.y * share, middle.x + half.x * share, middle.y + half.y * share);
        const number = drawing(23, clock, view.on && unquiet > 0);
        const strip = Strip(box, 14 * one, 0, number);
        strip.draw(paint, black, 0, 1, 2 * one);
        if (view.on)
            strip.draw(paint, warm, 0, 1, 0.8f * one);
        strip.draw(paint, view.on ? mixed(black, red, 0.35f) : paper);
        strip.tear(paint, view.on ? warm : paper, 1, 12 * one);
        // the seal, which turns while somebody looks
        const seal = Vec2(box.x + 34 * one, middle.y);
        const beat = view.on ? 1 + 0.10f * sin(clock * 5) : 1;
        star(paint, seal, Vec2(24, 24) * (one * beat), 9, number + 5, black);
        star(paint, seal, Vec2(20, 20) * (one * beat), 9, number + 5, red);
        write(paint, view.on ? view.together > 1 ? text("SEEKING, ", view.together) : "SEEKING" : words, Vec2(box.x + 64 * one, middle.y), 20 * one, -1, view.on ? warm : paper, 71);
    }
}

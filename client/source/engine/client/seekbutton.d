/// The button to look for a match, drawn by code: a torn strip of paper with a red seal. While one looks it is ink with a burning edge. For whoever has a
/// mission it is small, and still one button. All ours.
module engine.client.seekbutton;

import engine.client.ink;
import engine.client.lettering : stepOf;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : SeekView;
import std.algorithm : max, min;
import std.array : replace;
import std.conv : text;
import std.math : sin;

package struct SeekButton
{
    private enum Vec4 red = Vec4(0.80f, 0.10f, 0.10f, 1), warm = Vec4(1, 0.72f, 0.28f, 1);

    private enum float narrow = 160;        // units. Ours
    private enum Vec2 small = Vec2(176, 28);

    WidgetId root;
    private SeekView view;
    private string which;           /// match, in words
    private string[string] wording;
    private float clock = 0, pressed = 0, high;
    private Vec2 whole;             /// its size while it is not small
    private float foot_ = 0;

    this(Ui ui, WidgetId root)
    {
        this.root = root;
        whole = ui[root].size;
        high = ui[root].offset.y;
        foreach (part; ["find", "seeking", "party", "ready"])
            wording[part] = ui[ui.part(root, part)].text.idup;
    }

    /// How far down it reaches in the upper right corner, in units, or 0: what stands there too begins below it.
    float foot() const { return view.there ? foot_ : 0; }

    /// So far from the middle of the screen, no wider than there is room, and below what reaches so far down there. Where there is next to no room it stays in the middle.
    void stand(Ui ui, float x, float room, float under = 0)
    {
        const fits = room >= narrow;
        const size = view.small ? small : whole;
        ui[root].size = Vec2(fits ? min(size.x, room) : size.x, size.y);
        ui[root].offset = Vec2(fits ? x : 0, fits && under > 0 ? -under : high);
        foot_ = fits && room < float.infinity ? ui[root].size.y - ui[root].offset.y + 8 : 0;
    }

    /// It gives way for a moment.
    void press()
    {
        pressed = 0.12f;
    }

    /// Which: match is looked for, in words.
    void show(Ui ui, const ref SeekView view, string which, float seconds)
    {
        this.view = SeekView(view.there, view.on, view.together, view.mode, view.size, view.rated, view.ready, view.asked, small: view.small);
        this.which = which;
        clock += seconds;
        pressed = max(0, pressed - seconds);
        ui[root].shown = view.there;
    }

    /// How the search stands.
    string said() const
    {
        if (!view.on)
            return wording["find"];
        if (view.asked)
            return wording["ready"].replace("{ready}", text(view.ready)).replace("{all}", text(view.asked));
        return view.together > 1 ? wording["party"].replace("{number}", text(view.together)) : wording["seeking"];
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
        const strip = Strip(box, (view.small ? 8 : 14) * one, 0, number);
        strip.draw(paint, black, 0, 1, 2 * one);
        if (view.on)
            strip.draw(paint, warm, 0, 1, 0.8f * one);
        strip.draw(paint, view.on ? mixed(black, red, 0.35f) : paper);
        strip.tear(paint, view.on ? warm : paper, 1, (view.small ? 7 : 12) * one);
        // the seal, which turns while somebody looks
        const share_ = view.small ? 0.5f : 1;           // of the seal and of the room beside it
        const seal = Vec2(box.x + 34 * share_ * one, middle.y);
        const beat = view.on ? 1 + 0.10f * sin(clock * 5) : 1;
        star(paint, seal, Vec2(24, 24) * (one * beat * share_), 9, number + 5, black);
        star(paint, seal, Vec2(20, 20) * (one * beat * share_), 9, number + 5, red);
        // a line that is too long for the strip is smaller
        void line(string words, float down, float height, Vec4 colour)
        {
            float width = 0;
            foreach (dchar code; words)
                width += stepOf(code);
            write(paint, words, Vec2(box.x + 64 * share_ * one, middle.y + down * one), min(height * one, (box.z - box.x - 84 * share_ * one) / width), -1, colour, 71);
        }
        if (view.small)
            line(said, 0, 11, view.on ? warm : paper);
        else if (view.on)
        {
            line(said, -11, 17, warm);
            line(which, 11, 15, paper);
        }
        else
            line(said, 0, 20, paper);
    }
}

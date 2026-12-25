/// The window where the player chooses what others see of what they have done: one title, one shadow, one ring, or none of a kind. The last line is for their own
/// eyes: whether they want to see the shadows of anybody. All ours.
module engine.client.showwindow;

import engine.core.math : Vec2, Vec4;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : ShowView;
import std.algorithm : min;

final class ShowWindow
{
    private enum size_t most = 12;          /// lines that fit
    private enum float first = 46, perLine = 28;

    bool seesShadows = true;
    void delegate(bool) keep;               /// takes whether they want to see shadows, when that changes
    ShowView[] wishes;                      /// what was clicked, chosen or not any more, until whoever sends it has heard it
    package WidgetId root;
    private WidgetId none, shadows;
    private WidgetId[] lines;
    private WidgetId[] places;              /// of the lines, and the last of the shadows
    private float height;
    private ShowView[] all;

    this(Ui ui)
    {
        keep = (on) {};
        root = ui.create("shows");
        none = ui.part(root, "none");
        height = ui[root].size.y;
        foreach (_; 0 .. most + 1)
        {
            places ~= ui.create("showLine", root);
            lines ~= ui.create("option", places[$ - 1]);
        }
        shadows = lines[$ - 1];
        lines = lines[0 .. most];
        ui[ui.part(shadows, "label")].text = ui[ui.part(root, "shadows")].text;
        open(ui, false);
    }

    void open(Ui ui, bool on)
    {
        ui[root].shown = on;
    }

    bool isOpen(Ui ui) const { return ui[root].shown; }

    /// The number of a line, the one after the last for the shadows of others, or none for the window itself.
    bool find(WidgetId clicked, out size_t number) const
    {
        number = size_t.max;
        foreach (i, line; lines)
            if (line == clicked)
                number = i;
        if (clicked == shadows)
            number = most;
        return number != size_t.max || clicked == root;
    }

    void press(size_t number)
    {
        if (number == most)
            keep(seesShadows = !seesShadows);
        else if (number < all.length)
        {
            auto wish = all[number];
            wish.chosen = !wish.chosen;
            wishes ~= wish;
        }
    }

    /// Colours are of a line, of one that is chosen, and of one that is not. Gold is for a title that was earned so.
    void show(Ui ui, const ShowView[] view, float[2] pointer, const Vec4[3] colours, Vec4 gold)
    {
        if (!isOpen(ui))
            return;
        all = view[0 .. min($, most)].dup;
        ui[none].shown = !all.length;
        void line(WidgetId one, WidgetId row, size_t place, bool chosen, Vec4 bright)
        {
            ui[row].offset = Vec2(0, -(first + perLine * place));
            ui[ui.part(one, "label")].colour = chosen ? bright : colours[2];
            ui[ui.part(one, "light")].shown = ui.contains(one, pointer);
        }
        foreach (i, one; lines)
        {
            ui[places[i]].shown = i < all.length;
            if (i >= all.length)
                continue;
            ui[ui.part(one, "label")].text = all[i].title;
            line(one, places[i], i, all[i].chosen, all[i].golden ? gold : colours[1]);
        }
        const last = all.length ? all.length : 2;      // what stands there instead has two lines or three
        line(shadows, places[$ - 1], last, seesShadows, colours[1]);
        ui[root].size.y = height + perLine * (last - 1);
    }
}

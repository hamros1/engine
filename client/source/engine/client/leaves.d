/// The names at the head of a window, of which one is open: its leaves, or the grounds that one chooses for. Ours.
module engine.client.leaves;

import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.client.ink : triangle;
import engine.ui.ui : Ui, WidgetId;

/// In this order at the head of the nature and of the spirits.
enum Leaf : size_t { nature, spirits }

struct Leaves
{
    private enum float wide = 96;           // ours
    private WidgetId[] roots;

    /// The first begins at this place from the left edge of the window.
    this(Ui ui, WidgetId window, float left, const string[] names)
    {
        foreach (i, name; names)
        {
            const root = ui.create("leaf", window);
            ui[root].offset = Vec2(left + i * wide, ui[root].offset.y);
            ui[ui.part(root, "line")].text = ui[ui.part(root, name)].text;
            roots ~= root;
        }
    }

    bool find(WidgetId clicked, out size_t number) const
    {
        foreach (i, root; roots)
            if (root == clicked)
            {
                number = i;
                return true;
            }
        return false;
    }

    /// Colours are of a name, of what counts, and of what is less.
    void show(Ui ui, bool shown, size_t open, float[2] pointer, const Vec4[3] colours)
    {
        foreach (i, root; roots)
        {
            ui[root].shown = shown;
            ui[ui.part(root, "line")].colour = i == open ? colours[1] : ui.contains(root, pointer) ? colours[0] : colours[2];
            ui[ui.part(root, "mark")].shown = i == open;
        }
    }
}

/// A window whose content is drawn by code: pictures lie over whatever is drawn, so a picture as its sheet would cover all of it. The colours are of the edge, the back, the
/// head and the line under it.
void sheet(ref FlatVertex[] paint, Vec4 box, float pixel, const Vec4[4] colours)
{
    void part(float left, float top, float right, float foot, Vec4 colour)
    {
        triangle(paint, Vec2(left, top), Vec2(right, top), Vec2(left, foot), colour);
        triangle(paint, Vec2(right, top), Vec2(right, foot), Vec2(left, foot), colour);
    }
    const low = 2 * pixel;
    part(box.x, box.y, box.z, box.w, colours[0]);
    part(box.x + low, box.y + low, box.z - low, box.w - low, colours[1]);
    part(box.x + low, box.y + low, box.z - low, box.y + 36 * pixel, colours[2]);
    part(box.x + low, box.y + 36 * pixel, box.z - low, box.y + 38 * pixel, colours[3]);
}

/// The colours of its sheet, which stand in the rows of a window as pictures that are not shown.
Vec4[4] sheetColours(Ui ui, WidgetId window)
{
    Vec4[4] all;
    foreach (i, part; ["edge", "back", "head", "rule"])
        all[i] = ui[ui.part(window, part)].colour;
    return all;
}

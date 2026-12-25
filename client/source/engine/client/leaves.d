/// The names at the head of a window, of which one is open. Ours.
module engine.client.leaves;

import engine.core.math : Vec2, Vec4;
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

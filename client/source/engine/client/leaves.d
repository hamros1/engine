/// The names at the head of a window, of which one is open. Ours.
module engine.client.leaves;

import engine.core.math : Vec2, Vec4;
import engine.ui.ui : Ui, WidgetId;

/// What one is, in one window: in this order at its head.
enum Leaf : size_t { talents, nature, spirits }

package enum size_t leafCount = Leaf.max + 1;

struct Leaves
{
    private enum float left = 186, wide = 72;       // from the left edge of the window, beside its title. Ours
    private static immutable string[leafCount] names = ["talents", "nature", "spirits"];
    private WidgetId[leafCount] roots;

    this(Ui ui, WidgetId window)
    {
        foreach (i, name; names)
        {
            roots[i] = ui.create("leaf", window);
            ui[ui.part(roots[i], "line")].text = ui[ui.part(roots[i], name)].text;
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

    /// There: which of them this world has. One alone needs no name. Colours are of a name, of what counts, and of what is less.
    void show(Ui ui, const bool[leafCount] there, size_t open, float[2] pointer, const Vec4[3] colours)
    {
        size_t count;
        foreach (i, root; roots)
        {
            ui[root].offset.x = left + count * wide;
            count += there[i];
            ui[ui.part(root, "line")].colour = i == open ? colours[1] : ui.contains(root, pointer) ? colours[0] : colours[2];
            ui[ui.part(root, "mark")].shown = i == open;
        }
        foreach (i, root; roots)
            ui[root].shown = there[i] && count > 1;
    }
}

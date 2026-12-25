/// The last error, for a moment. The widget survives a rematch, its message does not.
module engine.client.errorlines;

import engine.ui.ui : Ui, WidgetId;
import std.algorithm : max, min;

package struct ErrorLines
{
    WidgetId root;
    private WidgetId line;
    private string message;
    private float left = 0;

    this(Ui ui)
    {
        root = ui.create("errors");
        line = ui.part(root, "line1");
    }

    void clear()
    {
        left = 0;
    }

    /// What stands there, or nothing.
    string shown() const
    {
        return left > 0 ? message : null;
    }

    /// A new one takes the place of the last.
    void add(string message)
    {
        enum float seconds = 2; // ours
        this.message = message;
        left = seconds;
    }

    void show(Ui ui, float seconds)
    {
        left = max(0, left - seconds);
        ui[line].shown = left > 0;
        ui[line].text = message;
        ui[line].alpha = min(1, left); // ours, the last second fades
    }
}

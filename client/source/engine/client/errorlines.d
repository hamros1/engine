/// The last error, for a moment. The widget survives a rematch, its message does not.
module engine.client.errorlines;

import engine.client.questionstrip : QuestionStrip;
import engine.core.math : Vec2;
import engine.ui.ui : Ui, WidgetId;
import std.algorithm : max, min;

package struct ErrorLines
{
    WidgetId root;
    private WidgetId line;
    private string message;
    private float left = 0;
    private Vec2 start;             /// as in the rows

    this(Ui ui)
    {
        root = ui.create("errors");
        line = ui.part(root, "line1");
        start = ui[root].offset;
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

    /// Not under what somebody asks, nor under what a fight has given.
    void show(Ui ui, const ref QuestionStrip question, WidgetId gives, float seconds)
    {
        const under = Vec2(ui[gives].offset.x, ui[gives].offset.y - ui[gives].size.y);
        ui[root].offset = question.clearOf(ui, ui[gives].shown ? under : start);
        left = max(0, left - seconds);
        ui[line].shown = left > 0;
        ui[line].text = message;
        ui[line].alpha = min(1, left); // ours, the last second fades
    }
}

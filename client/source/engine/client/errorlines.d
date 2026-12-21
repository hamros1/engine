/// Short-lived errors. The widgets survive a rematch, their messages do not.
module engine.client.errorlines;

import engine.ui.ui : Ui, WidgetId;
import std.algorithm : max, min;
import std.conv : text;

package struct ErrorLines
{
    private struct Message
    {
        string line;
        float left = 0;
    }
    private WidgetId[3] lines;
    private Message[lines.length] messages; // newest first

    this(Ui ui)
    {
        const root = ui.create("errors");
        foreach (i, ref line; lines)
            line = ui.part(root, text("line", i + 1));
    }

    void clear()
    {
        messages[] = Message.init;
    }

    void add(string line)
    {
        enum float seconds = 5; // ours
        foreach (ref one; messages)
            if (one.line == line && one.left > 0)
            {
                one.left = seconds; // repeat without filling the screen
                return;
            }
        foreach_reverse (i; 1 .. messages.length)
            messages[i] = messages[i - 1];
        messages[0] = Message(line, seconds);
    }

    void show(Ui ui, float seconds)
    {
        foreach (i, ref one; messages)
        {
            one.left = max(0, one.left - seconds);
            ui[lines[i]].shown = one.left > 0;
            ui[lines[i]].text = one.line;
            ui[lines[i]].alpha = min(1, one.left); // ours, the last second fades
        }
    }
}

/// The window at the end of a match with its last seconds.
module engine.client.recapwindow;

import engine.client.figures : figure;
import engine.core.math : Vec2, Vec4;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : RecapLine, RecapView;
import std.array : join, replace;
import std.conv : text;
import std.format : format;

final class RecapWindow
{
    bool isOpen;
    private WidgetId root;
    private WidgetId[] rows;
    private float top;              /// of the first row, below the title
    private string[string] wording;

    this(Ui ui)
    {
        root = ui.create("recap");
        top = ui[root].size.y;      // the row in the table is as high as the empty window
        foreach (part; ["won", "lost", "draw", "sum", "unused", "attack", "absorbed", "held", "interrupted", "before"])
            wording[part] = ui[ui.part(root, part)].text.idup;
    }

    void close(Ui ui)
    {
        ui[root].shown = isOpen = false;
    }

    /// Colours are of what the player did, and of what was done to them.
    void open(Ui ui, const RecapView view, const Vec4[2] colours)
    {
        ui[root].shown = isOpen = true;
        ui[ui.part(root, "title")].text = wording[view.draw ? "draw" : view.won ? "won" : "lost"];
        while (rows.length < view.lines.length)
            rows ~= ui.create("recapRow", root);
        float y = top;
        foreach (i, row; rows)
        {
            ui[row].shown = i < view.lines.length;
            if (i >= view.lines.length)
                continue;
            const line = &view.lines[i];
            ui[row].offset = Vec2(ui[row].offset.x, -y);
            y += ui[row].size.y;
            ui[ui.part(row, "before")].text = wording["before"].replace("{seconds}", format!"%.1f"(line.before));
            const icon = ui.part(row, "icon"), what = ui.part(row, "what"), amount = ui.part(row, "amount");
            ui[icon].shown = line.picture.length > 0;
            ui[icon].picture = AssetId.of(line.picture);
            ui[what].text = line.title.length ? line.title : wording["attack"];
            ui[what].colour = ui[amount].colour = colours[!line.mine];
            final switch (line.kind)
            {
            case RecapLine.Kind.damage:
                ui[amount].text = figure(cast(long) line.amount);
                break;
            case RecapLine.Kind.absorbed:
                ui[amount].text = wording["absorbed"].replace("{amount}", figure(cast(long) line.amount));
                break;
            case RecapLine.Kind.held:
                ui[amount].text = wording["held"].replace("{seconds}", format!"%.1f"(line.amount));
                break;
            case RecapLine.Kind.interrupted:
                ui[amount].text = wording["interrupted"].replace("{spell}", line.stopped);
                break;
            }
        }
        const sum = ui.part(root, "total"), hint = ui.part(root, "hint");
        ui[sum].text = wording["sum"].replace("{taken}", figure(view.taken)).replace("{dealt}", figure(view.dealt)).replace("{seconds}", text(view.seconds));
        ui[sum].offset = Vec2(ui[sum].offset.x, -y - 8);
        y += 28;
        ui[hint].shown = view.unused.length > 0;
        ui[hint].text = wording["unused"].replace("{spells}", view.unused.join(", "));
        ui[hint].offset = Vec2(ui[hint].offset.x, -y);
        if (view.unused.length)
            y += 20;
        ui[root].size = Vec2(ui[root].size.x, y + 8);
    }
}

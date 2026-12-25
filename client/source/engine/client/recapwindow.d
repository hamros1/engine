/// The window at the end of a match, or while one waits to come back, with the last seconds before it, on a torn sheet of paper that is drawn by code. The look is ours.
module engine.client.recapwindow;

import engine.client.figures : figure;
import engine.client.ink;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : RatedView, RecapLine, RecapView;
import std.algorithm : min;
import std.array : join, replace;
import std.conv : text;
import std.format : format;
import std.string : toUpper;

final class RecapWindow
{
    bool isOpen;
    package WidgetId root;
    string rating;                  /// the line that says what became of it
    private WidgetId[] rows;
    private float top;              /// of the first row, below the title
    private string[string] wording;
    private enum Vec4 red = Vec4(0.72f, 0.06f, 0.08f, 1);
    private string title;

    this(Ui ui)
    {
        root = ui.create("recap");
        top = ui[root].size.y;      // the row in the table is as high as the empty window
        foreach (part; ["won", "lost", "fell", "draw", "sum", "unused", "attack", "absorbed", "held", "interrupted", "before", "last", "rated"])
            wording[part] = ui[ui.part(root, part)].text.idup;
    }

    void close(Ui ui)
    {
        ui[root].shown = isOpen = false;
    }

    /// Black is what the player did, and red what was done to them.
    void open(Ui ui, const RecapView view)
    {
        ui[root].shown = isOpen = true;
        title = wording[view.fell ? "fell" : view.draw ? "draw" : view.won ? "won" : "lost"].toUpper;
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
            ui[ui.part(row, "before")].text = line.before < 0.05f ? wording["last"] : wording["before"].replace("{seconds}", format!"%.1f"(line.before));
            const icon = ui.part(row, "icon"), what = ui.part(row, "what"), amount = ui.part(row, "amount");
            ui[icon].shown = line.picture.length > 0;
            ui[icon].picture = AssetId.of(line.picture);
            ui[what].text = line.title.length ? line.title : wording["attack"];
            ui[what].colour = ui[amount].colour = ui[ui.part(row, "before")].colour = line.mine ? black : red;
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
        ui[sum].colour = black;
        ui[hint].colour = red;
        ui[sum].text = wording["sum"].replace("{taken}", figure(view.taken)).replace("{dealt}", figure(view.dealt)).replace("{seconds}", text(view.seconds));
        ui[sum].offset = Vec2(ui[sum].offset.x, -y - 8);
        y += 32;
        ui[hint].shown = view.unused.length > 0;
        ui[hint].text = wording["unused"].replace("{spells}", view.unused.join(", "));
        ui[hint].offset = Vec2(ui[hint].offset.x, -y);
        if (view.unused.length)
            y += 24;
        ui[root].size = Vec2(ui[root].size.x, y + 8);
        ui[ui.part(root, "rating")].shown = false;
        rating = null;
    }

    /// In the middle of the left side, or under what stands there already. Both are in units from the top.
    void clear(Ui ui, float screen, float used)
    {
        enum float strip = 20, gap = 8;         // the title stands so high over the sheet. Ours
        const high = ui[root].size.y;
        ui[root].offset.y = min(0, (screen - high) / 2 - used - strip - gap);
    }

    /// Below everything else. The server says it a moment after the end, before the window opens or while it is there.
    void rate(Ui ui, const RatedView view)
    {
        if (!isOpen || rating.length || !view.size)
            return;
        rating = wording["rated"].replace("{size}", text(view.size)).replace("{before}", text(view.before)).replace("{now}", text(view.now));
        const line = ui.part(root, "rating");
        ui[line].shown = true;
        ui[line].text = rating;
        ui[line].colour = view.now < view.before ? red : black;
        ui[line].offset = Vec2(ui[line].offset.x, -ui[root].size.y);
        ui[root].size = Vec2(ui[root].size.x, ui[root].size.y + 30);
    }

    void draw(Ui ui, ref FlatVertex[] paint) const
    {
        if (!isOpen)
            return;
        const place = ui.placeOf(root), one = (place.w - place.y) / ui[root].size.y;
        const sheet = Strip(place, 0, 6 * one, 733);
        sheet.draw(paint, black, 0, 1, 6 * one);
        sheet.draw(paint, paper);
        const strip = Strip(Vec4(place.x + 18 * one, place.y - 20 * one, place.x + (60 + 17 * title.length) * one, place.y + 20 * one), 14 * one, 4 * one, 97);
        strip.draw(paint, black, 0, 1, 5 * one);
        strip.draw(paint, red);
        strip.tear(paint, red, 1, 18 * one);
        write(paint, title, Vec2(place.x + 38 * one, place.y), 25 * one, -1, paper, 53);
    }
}

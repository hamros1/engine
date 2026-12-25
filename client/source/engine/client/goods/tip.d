/// The tooltip of a thing: its name in the colour of its quality, the quality as a word, a seal and a frame, so that each can be told without its colour.
/// All of it is there at once and stands still, but for one line that some things have of their own.
module engine.client.goods.tip;

import engine.client.goods.shimmer : litAt;
import engine.core.math : Vec2, Vec4;
import engine.game.itemdefs : ItemPlace;
import engine.scene.flat : DrawList;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import engine.ui.wrap : wrapText;
import engine.uimodel.goods : ThingView;
import std.algorithm : clamp, max, min;
import std.array : replace;
import std.conv : to;
import std.math : floor;

package(engine.client) final class ThingTip
{
    Ui ui;                          /// its own, over everything else
    private WidgetId root, seal, title, kind, thought, words, forged, shown, source;
    private WidgetId[8] frame;
    private string[ItemPlace.max + 1] places;
    private string shows, unknown, forges;
    private ulong of;               /// the thing that it is about, by id or look
    private double open = 0;        /// milliseconds

    this(Ui ui)
    {
        this.ui = ui;
        root = ui.create("thingTip");
        seal = ui.part(root, "seal");
        title = ui.part(root, "title");
        kind = ui.part(root, "kind");
        thought = ui.part(root, "thought");
        words = ui.part(root, "words");
        forged = ui.part(root, "forged");
        shown = ui.part(root, "shown");
        source = ui.part(root, "source");
        shows = ui[shown].text.idup;
        forges = ui[forged].text.idup;
        unknown = ui[ui.part(root, "unknown")].text.idup;
        foreach (i, ref one; frame)
            one = ui.part(root, "frame" ~ (i + 1).to!string);
        foreach (i; 1 .. ItemPlace.max + 1)
            places[i] = ui[ui.part(root, (cast(ItemPlace) i).to!string)].text.idup;
    }

    /// Nothing is under the pointer.
    void forget()
    {
        of = 0;
    }

    /// Beside the cell, which lies there in pixels of the window.
    void show(ref DrawList list, const ref ThingView thing, Vec2 window, Vec4 cell, float seconds)
    {
        const now = thing.id ? thing.id : ulong(thing.look) << 32 | 1;
        open = now == of ? open + seconds * 1000 : 0;
        of = now;
        const unit = ui.unit, inset = 14 * unit, gap = 3 * unit;
        float width = 0, top = inset;
        const signed = thing.seal.length > 0;
        const sealed = signed ? ui[seal].size.x * unit + 8 * unit : 0;
        void line(WidgetId widget, string text, float beside = 0)
        {
            ui[widget].shown = text.length > 0;
            if (!text.length)
                return;
            ui[widget].text = text;
            ui[widget].offset = Vec2(inset, -top) * (1 / unit);
            width = max(width, ui.fontOf(widget).widthOf(text) + beside);
            top += ui.fontOf(widget).height + gap;
        }
        line(title, thing.known ? thing.title : unknown, sealed);
        ui[title].colour = thing.colour;
        const place = places[thing.wears];
        line(kind, thing.word.length && place.length ? thing.word ~ "  ·  " ~ place : thing.word ~ place, sealed);
        ui[seal].shown = signed;
        if (signed)
        {
            ui[seal].picture = AssetId.of(thing.seal);
            ui[seal].colour = thing.colour;
            top = max(top, inset + ui[seal].size.y * unit + gap);
        }
        top += gap;
        ui[thought].shown = thing.thoughts.length > 0;
        if (thing.thoughts.length)
        {
            float widest = 0;                       // the tooltip stands still when the words change
            foreach (one; thing.thoughts)
                widest = max(widest, ui.fontOf(thought).widthOf(one));
            const lit = litAt(thing.shine, thing.thoughts.length, open);
            line(thought, thing.thoughts[lit.line]);
            width = max(width, widest);
            ui[thought].colour = lit.colour;
            ui[thought].shine = lit.shine;
            top += gap;
        }
        ui[words].shown = thing.text.length > 0;
        if (thing.text.length)
        {
            const font = &ui.fontOf(words);
            width = max(width, min(font.widthOf(thing.text), floor(230 * unit)));
            const lines = wrapText(*font, thing.text, width);
            const height = font.height * lines.length + gap * (lines.length - 1);
            ui[words].offset = Vec2(inset, -top) * (1 / unit);
            ui[words].size = Vec2(width, height) * (1 / unit);
            ui[words].text = thing.text;
            top += height + 2 * gap;
        }
        line(forged, thing.maker.length ? forges.replace("{maker}", thing.maker).replace("{material}", thing.material) : "");
        line(shown, thing.shownAs.length ? shows.replace("{look}", thing.shownAs) : "");
        line(source, thing.source);
        const size = Vec2(width + 2 * inset, top - gap + inset);
        ui[root].size = size * (1 / unit);
        foreach (one; frame)
        {
            ui[one].shown = thing.frame.length > 0;
            ui[one].picture = AssetId.of(thing.frame);
            ui[one].colour = thing.colour;
        }
        // to the left of the cell if there is room, or else to the right, and never outside the window
        const away = 6 * unit;
        const x = cell.x - away - size.x >= 0 ? cell.x - away - size.x : cell.z + away;
        const y = clamp(cell.y, 0, max(0, window.y - size.y));
        ui[root].offset = Vec2(x, -y) * (1 / unit);
        list.quads ~= ui.draw.quads;
    }
}

/// One place that can hold a thing: its picture, the frame and the seal of its quality, and how many. In a grid nothing moves.
module engine.client.goods.cell;

import engine.core.math : Vec2;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.goods : ThingView;
import std.conv : text;

package struct Cell
{
    WidgetId root;
    ubyte box, slot;                /// what it is a place for
    private WidgetId icon, unknown, frame, ground, seal, count, light;

    this(Ui ui, WidgetId window)
    {
        root = ui.create("thing", window);
        icon = ui.part(root, "icon");
        unknown = ui.part(root, "unknown");
        frame = ui.part(root, "frame");
        ground = ui.part(root, "sealGround");
        seal = ui.part(root, "seal");
        count = ui.part(root, "count");
        light = ui.part(root, "light");
    }

    void place(Ui ui, Vec2 at)
    {
        ui[root].offset = at;
    }

    void hide(Ui ui)
    {
        ui[root].shown = false;
    }

    /// Pale: it is on the pointer, or a wish for it waits.
    void show(Ui ui, const(ThingView)* thing, bool pale, bool lit)
    {
        ui[root].shown = true;
        ui[light].shown = lit;
        ui[unknown].shown = thing && !thing.known;
        foreach (part; [icon, frame, ground, seal, count])
            ui[part].shown = thing !is null;
        if (!thing)
            return;
        ui[icon].picture = AssetId.of(thing.picture);
        ui[icon].shown = thing.picture.length > 0;
        ui[icon].alpha = pale ? 0.3f : 1;
        ui[frame].picture = AssetId.of(thing.frame);
        ui[seal].picture = AssetId.of(thing.seal);
        ui[frame].shown = ui[ground].shown = ui[seal].shown = thing.frame.length > 0;
        ui[frame].colour = ui[seal].colour = thing.colour;
        ui[count].shown = thing.count > 1;
        ui[count].text = thing.count > 1 ? text(thing.count) : "";
    }
}

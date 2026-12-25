/// What every window lies on: a sheet of dark ink with a thick black edge that leans a little, and its title on a torn red strip, as the words of a match
/// and of whoever speaks have it. All ours.
module engine.client.windowink;

import engine.client.ink;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import std.string : toUpper;

private enum Vec4 red = Vec4(0.80f, 0.10f, 0.10f, 1);

/// The title is that of its rows. Ground is the colour of the sheet. The places are those of the last layout.
package void drawWindow(Ui ui, ref FlatVertex[] paint, WidgetId root, Vec4 ground, uint seed)
{
    drawSheet(paint, ui.placeOf(root), ui[ui.part(root, "title")].text, ui.unit, ground, seed);
}

/// The same with any title at any place. One: how many pixels a unit has.
package void drawSheet(ref FlatVertex[] paint, Vec4 place, const(char)[] titled, float one, Vec4 ground, uint seed)
{
    const sheet = Strip(place, 10 * one, 4 * one, seed);
    sheet.draw(paint, black, 0, 1, 6 * one);
    sheet.draw(paint, mixed(paper, black, 0.25f), 0, 1, 2 * one);
    sheet.draw(paint, ground, 0, 1, 0.8f * one);
    const title = titled.toUpper;
    const strip = Strip(Vec4(place.x + 16 * one, place.y - 13 * one, place.x + (54 + 14.5f * title.length) * one, place.y + 21 * one), 12 * one, 3 * one, seed + 97);
    strip.draw(paint, black, 0, 1, 4 * one);
    strip.draw(paint, red);
    strip.tear(paint, red, 1, 14 * one);
    write(paint, title, Vec2(place.x + 34 * one, place.y + 4 * one), 20 * one, -1, paper, seed + 53);
}

/// A black edge around a picture in a window.
package void drawEdge(Ui ui, ref FlatVertex[] paint, Vec4 place, uint seed)
{
    Strip(place, 0, 2 * ui.unit, seed).draw(paint, black, 0, 1, 3 * ui.unit);
}

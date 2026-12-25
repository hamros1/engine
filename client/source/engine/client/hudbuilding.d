/// The part of the interface that stays while somebody builds.
module engine.client.hudbuilding;

import engine.client.nametags : drawNames;
import engine.client.windows : Windows;
import engine.core.math : Mat4, Vec2, Vec3;
import engine.scene.flat : DrawList, FlatVertex, Quad;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : NameView;

/// Tool is what lies over all of it. Free is where no window stands, in units.
package DrawList drawBuilding(Ui ui, ref Windows windows, WidgetId errors, const NameView[] names, const Mat4 projection, Vec2 window, float[2] free,
    scope Vec3 delegate(uint unit) nameOf, float clock, const DrawList tool)
{
    windows.place(ui, projection, window, free, nameOf);
    ui.showOnly(windows.heard ~ errors);
    const over = ui.draw;
    FlatVertex[] flying;
    Quad[] pieces;
    drawNames(flying, pieces, names, projection, window, nameOf, clock);
    windows.bubbles.draw(ui, flying);
    const low = flying.length, signs = pieces.length;
    windows.question.draw(ui, flying);
    flying ~= tool.triangles;
    pieces ~= over.quads;
    return DrawList(pieces ~ tool.quads, flying, signs + over.lowQuads, low);
}

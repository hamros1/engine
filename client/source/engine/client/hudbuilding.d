/// The part of the interface that stays while somebody builds, and while a picture covers all of it.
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
    flying ~= tool.triangles;
    pieces ~= over.quads[0 .. over.askQuads] ~ tool.quads;
    DrawList list = {lowQuads: signs + over.lowQuads, lowTriangles: low, askQuads: pieces.length, askTriangles: flying.length};
    windows.question.draw(ui, flying);
    list.quads = pieces ~ over.quads[over.askQuads .. $];
    list.triangles = flying;
    return list;
}

/// What somebody asks, over a picture that covers everything else. Only that takes a click meanwhile.
package DrawList drawQuestion(Ui ui, ref Windows windows, DrawList below)
{
    ui.showOnly([windows.question.root]);
    const over = ui.draw;
    if (!over.quads.length)
        return below;
    auto flying = below.triangles.dup;
    windows.question.draw(ui, flying);
    below.askQuads = below.quads.length;
    below.askTriangles = below.triangles.length;
    below.quads = below.quads ~ over.quads;
    below.triangles = flying;
    return below;
}

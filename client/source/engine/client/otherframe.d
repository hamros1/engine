/// The frame of somebody else, with their cast and auras under it. The target has one, and the focus the same at another size.
module engine.client.otherframe;

import engine.client.auras : showTargetAuras;
import engine.client.buttons : Aura;
import engine.client.castbar : CastBar;
import engine.client.unitframe : UnitFrame;
import engine.core.math : Vec4;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : UnitView;

package struct OtherFrame
{
    UnitFrame frame;
    CastBar cast_;
    Aura[] auras;

    this(Ui ui, WidgetId root)
    {
        frame = UnitFrame(ui, root);
        cast_ = CastBar(ui, ui.create("targetCast", root));
    }

    WidgetId root() const
    {
        return frame.root;
    }

    void show(Ui ui, const ref UnitView view, float seconds, Vec4 hostile, Vec4 friendly, Vec4 casting)
    {
        frame.show(ui, view, hostile, friendly);
        cast_.show(ui, view.cast_, seconds, casting);
        showTargetAuras(ui, root, cast_.root, auras, view.auras);
    }
}

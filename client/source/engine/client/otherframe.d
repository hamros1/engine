/// The frame of somebody else, with their cast and auras under it. The target has one, and the focus the same at another size.
module engine.client.otherframe;

import engine.client.auras : showTargetAuras;
import engine.client.buttons : Aura;
import engine.client.castbar : CastBar;
import engine.client.controlmarks : BigEffect, ControlMarks;
import engine.client.unitframe : UnitFrame;
import engine.core.math : Vec4;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : UnitView;

package struct OtherFrame
{
    UnitFrame frame;
    CastBar cast_;
    Aura[] auras;
    private BigEffect effect;
    private ControlMarks controls, cooldowns;

    this(Ui ui, WidgetId root)
    {
        frame = UnitFrame(ui, root);
        cast_ = CastBar(ui, ui.create("targetCast", root));
        effect = BigEffect(ui, ui.part(root, "effect"));
        controls = ControlMarks(ui.part(root, "controls"));
        cooldowns = ControlMarks(ui.part(root, "cooldowns"));
    }

    WidgetId root() const
    {
        return frame.root;
    }

    void show(Ui ui, const ref UnitView view, float seconds, Vec4 hostile, Vec4 friendly, Vec4 casting,
        const Vec4[3] controlColours)
    {
        frame.show(ui, view, hostile, friendly);
        cast_.show(ui, view.cast_, seconds, casting);
        effect.show(ui, view.important);
        controls.show(ui, view.controls, controlColours);
        cooldowns.show(ui, view.cooldowns, controlColours);
        showTargetAuras(ui, root, cast_.root, auras, view.auras);
    }
}

/// The frame of somebody else, with their cast and auras over it. The target has one, and the focus the same at another size.
module engine.client.otherframe;

import engine.client.auras : showTargetAuras;
import engine.client.buttons : Aura;
import engine.client.castbar : CastBar;
import engine.client.controlmarks : BigEffect, ControlMarks;
import engine.client.practice : PracticePanel;
import engine.client.unitframe : UnitFrame;
import engine.core.math : Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : UnitView;

package struct OtherFrame
{
    UnitFrame frame;
    CastBar cast_;
    Aura[] auras;
    private BigEffect effect;
    private ControlMarks controls, cooldowns, watched;
    private PracticePanel practice;

    this(Ui ui, WidgetId root)
    {
        frame = UnitFrame(ui, root);
        cast_ = CastBar(ui, ui.create("targetCast", root), true);
        effect = BigEffect(ui, ui.part(root, "effect"));
        controls = ControlMarks(ui.part(root, "controls"), 24);
        cooldowns = ControlMarks(ui.part(root, "cooldowns"), 24);
        watched = ControlMarks(ui.part(root, "watched"), 24);
        practice = PracticePanel(ui, root);
    }

    WidgetId root() const
    {
        return frame.root;
    }

    void draw(Ui ui, ref FlatVertex[] paint, float unquiet) const
    {
        frame.draw(ui, paint, unquiet);
        if (!ui[root].shown)
            return;
        cast_.draw(ui, paint);
        practice.draw(ui, paint);
    }

    void show(Ui ui, const ref UnitView view, float seconds, Vec4 hostile, Vec4 friendly, Vec4 health, Vec4 casting,
        const Vec4[3] controlColours)
    {
        frame.show(ui, view, seconds, view.hostile ? hostile : friendly, health);
        cast_.show(ui, view.cast_, seconds, casting);
        effect.show(ui, view.important);
        controls.show(ui, view.controls, controlColours);
        cooldowns.show(ui, view.cooldowns, controlColours);
        watched.show(ui, view.watched, controlColours);
        practice.show(ui, view.practice);
        showTargetAuras(ui, root, auras, view.auras);
    }
}

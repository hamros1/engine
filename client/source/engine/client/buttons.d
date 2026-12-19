module engine.client.buttons;

import engine.core.math : Vec4;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : SlotView, AuraView;
import std.algorithm : max, clamp;
import std.conv : text;
import std.math : ceil;

package struct Button
{
    WidgetId root;
    float pressed = 0;

    /// Colours: usable, lacks power, unusable, the key, and the key of something too far away.
    void show(Ui ui, const ref SlotView slot, float seconds, const Vec4[5] colours)
    {
        pressed = max(0, pressed - seconds);
        const icon = ui.part(root, "icon"), sweep = ui.part(root, "sweep"), number = ui.part(root, "seconds");
        ui[icon].shown = slot.there;
        ui[icon].picture = AssetId.of(slot.picture);
        ui[icon].colour = colours[slot.usable ? 0 : slot.lacksPower ? 1 : 2];
        ui[ui.part(root, "border")].colour = colours[slot.there && slot.lacksPower ? 1 : 0];
        ui[ui.part(root, "key")].colour = colours[slot.tooFar ? 4 : 3];
        ui[ui.part(root, "pushed")].shown = pressed > 0;
        ui[sweep].shown = slot.cooldownLeft > 0;
        ui[sweep].share = slot.cooldownTotal > 0 ? clamp(slot.cooldownLeft / slot.cooldownTotal, 0, 1) : 0;
        ui[number].shown = slot.cooldownLeft > 0 && slot.cooldownTotal > 1.5f;      // not for the global one
        ui[number].text = slot.cooldownLeft >= 60 ? text(cast(int) ceil(slot.cooldownLeft / 60), "m") : text(cast(int) ceil(slot.cooldownLeft));
    }
}

package struct Aura
{
    WidgetId root;

    WidgetId show(Ui ui, const ref AuraView aura)
    {
        const border = ui.part(root, "border"), count = ui.part(root, "count");
        ui[root].shown = true;
        ui[ui.part(root, "icon")].picture = AssetId.of(aura.picture);
        ui[border].shown = aura.harmful;
        ui[border].colour = aura.border;
        ui[count].shown = aura.stacks > 1;
        ui[count].text = text(aura.stacks);
        if (ui.has(root, "sweep"))
        {
            const sweep = ui.part(root, "sweep");
            ui[sweep].shown = aura.total > 0 && aura.left > 0;
            ui[sweep].share = aura.total > 0 ? clamp(aura.left / aura.total, 0, 1) : 0;
        }
        return root;
    }
}

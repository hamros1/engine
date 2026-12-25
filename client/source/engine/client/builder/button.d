/// One word that can be clicked, on a place that the rows name.
module engine.client.builder.button;

import engine.core.math : Vec4;
import engine.ui.ui : Ui, WidgetId;

package struct Button
{
    WidgetId root;
    string name;

    this(Ui ui, WidgetId where, string name)
    {
        root = ui.create("option", where);
        this.name = name;
        ui[ui.part(root, "label")].text = ui[where].text;
    }

    void show(Ui ui, float[2] pointer, bool on, Vec4 plain, Vec4 chosen)
    {
        ui[ui.part(root, "light")].shown = ui.contains(root, pointer);
        ui[ui.part(root, "label")].colour = on ? chosen : plain;
    }
}

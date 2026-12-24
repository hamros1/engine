/// The two bars at the bottom of the screen and their buttons.
module engine.client.buttonbars;

import engine.client.buttons;
import engine.client.input.bindings : Bindings;
import engine.client.spot : Spot;
import engine.core.math : Vec4;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : barPlaces, barRow, firstBar, SlotView;

package struct ButtonBars
{
    Button[barPlaces] buttons;
    WidgetId first, second;
    private uint namedKeys = uint.max;      /// the change of the keys that the buttons show

    this(Ui ui)
    {
        first = ui.create("actionBar");
        second = ui.create("secondBar");
        foreach (i, ref button; buttons)
            button.create(ui, i < firstBar ? first : second, i);
    }

    /// The button gives way for a moment.
    void press(size_t slot)
    {
        buttons[slot].pressed = 0.1f;       // ours: in WoW for as long as the key is held
    }

    void clear()
    {
        foreach (ref button; buttons)
            button.clear();
    }

    /// The button that was clicked, or none.
    Spot find(WidgetId clicked) const
    {
        foreach (i, ref button; buttons)
            if (button.root == clicked)
                return Spot(Spot.Kind.button, i);
        return Spot.init;
    }

    /// Carries: something hangs on the pointer and could be put down here.
    void show(Ui ui, const ref SlotView[barPlaces] slots, float seconds, bool hasSecond, bool carries, const Bindings bindings, const Vec4[6] colours)
    {
        ui[second].shown = hasSecond;
        foreach (i, ref button; buttons)
        {
            // The second row is there for whoever has something in it, or carries something to it. The second bar is there when it is switched on.
            button.shows(ui, i < firstBar ? i < barRow || slots[i].there || carries : hasSecond);
            button.show(ui, slots[i], seconds, colours);
        }
        if (namedKeys != bindings.changes)
            foreach (i, ref button; buttons)
                button.name(ui, bindings.slotLabel(i));
        namedKeys = bindings.changes;
    }
}

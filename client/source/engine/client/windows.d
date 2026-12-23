/// The windows for what one does with others: the button to look for a match and what somebody says. The HUD treats them as one.
module engine.client.windows;

import engine.client.hud : Spot;
import engine.client.seekbutton : SeekButton;
import engine.client.talkwindow : TalkWindow;
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : ScreenView;

package struct Windows
{
    private SeekButton seek;
    TalkWindow talk;
    private uint speaker;           /// whose words are shown

    this(Ui ui)
    {
        seek = SeekButton(ui, ui.create("seek"));
        talk = TalkWindow(ui);
    }

    /// Which of them it is, or none.
    Spot.Kind find(WidgetId clicked) const
    {
        return clicked == seek.root ? Spot.Kind.seek : clicked == talk.root ? Spot.Kind.talk : Spot.Kind.none;
    }

    void press(Spot.Kind kind)
    {
        if (kind == Spot.Kind.seek)
            seek.press();
        else if (kind == Spot.Kind.talk)
            talk.press();
    }

    /// The button is no window that Escape closes.
    bool isOpen() const
    {
        return talk.isOpen;
    }

    void close()
    {
        talk.closed = true;
    }

    void show(Ui ui, const ref ScreenView view, float seconds)
    {
        seek.show(ui, view.seek, seconds);
        talk.show(ui, view.talk, seconds);
        speaker = view.talk.unit;
    }

    /// The words hang over whoever says them. NameOf gives the point over a unit's head.
    void place(Ui ui, const Mat4 projection, Vec2 window, scope Vec3 delegate(uint unit) nameOf)
    {
        if (!talk.isOpen)
            return;
        const at = nameOf(speaker), seen = projection * Vec4(at.x, at.y, at.z, 1);
        talk.place(ui, window, seen.w > 0 ? Vec2((seen.x / seen.w + 1) / 2 * window.x, (1 - seen.y / seen.w) / 2 * window.y) : window * 0.5f);
    }

    void draw(Ui ui, ref FlatVertex[] paint, float unquiet) const
    {
        seek.draw(ui, paint, unquiet);
        talk.draw(ui, paint);
    }
}

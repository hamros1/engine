/// The small frames of one's own side and of the other: the target's frame once more for each unit, as with the focus.
module engine.client.members;

import engine.client.castbar : CastBar;
import engine.client.otherframe : OtherFrame;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : CastEnd, UnitView;
import std.algorithm : min;

package struct Members
{
    private enum float scale = 0.8f, apart = 155, tall = 86;    // ours, in the units of the copy. Between two of them there is room for a cast and auras
    private enum most = 5;                              /// a side has no more in our largest arena

    WidgetId root;
    private OtherFrame[] frames;
    private uint[] units;                               /// whom each of them shows
    private float room;                                 /// how much height they may take together

    /// Room: from the top of the first, in the units of the interface. With more frames than fit they come closer together.
    this(Ui ui, string screen, float room)
    {
        this.room = room / scale;
        root = ui.create(screen);
        ui[root].scale = scale;
    }

    void show(Ui ui, const UnitView[] views, float seconds, Vec4 hostile, Vec4 friendly, Vec4 health, scope Vec4 delegate(const ref UnitView) castColour,
        const Vec4[3] controlColours)
    {
        units.length = 0;
        while (frames.length < views.length && frames.length < most)
            frames ~= OtherFrame(ui, ui.create("target", root));
        const gap = spacing(views.length, room);
        foreach (i, ref frame; frames)
            ui[frame.root].offset = Vec2(0, -gap * i);
        foreach (i, ref frame; frames)
        {
            const view = i < views.length ? views[i] : UnitView.init;
            if (view.there)
                units ~= view.unit;
            frame.show(ui, view, seconds, hostile, friendly, health, castColour(view), controlColours);
        }
    }

    void draw(Ui ui, ref FlatVertex[] paint, float unquiet) const
    {
        foreach (ref frame; frames)
            frame.draw(ui, paint, unquiet);
    }

    uint vowUnder(const Ui ui, float[2] pointer) const
    {
        foreach (ref frame; frames)
            if (const spell = frame.frame.vowUnder(ui, pointer))
                return spell;
        return 0;
    }

    /// From the top of one to that of the next, for so many of them in this room, in the units of the copy.
    private static float spacing(size_t count, float room)
    {
        return count > 2 ? min(apart, (room - tall) / (count - 1)) : apart;
    }

    unittest // Four friends end 368 units below the top of the screen, over the chat, and five enemies 700 of the 768 below it. Two have all their room
    {
        import std.math : isClose;
        assert(spacing(2, 400) == 155 && isClose((60 + 3 * spacing(4, 320 / scale) + tall) * scale, 368));
        assert(isClose((250 + 4 * spacing(5, 500 / scale) + tall) * scale, 700));
    }

    /// Counted from 0. 0 for nobody, or somebody who is not in sight.
    uint unitOf(size_t place) const
    {
        return place < units.length ? units[place] : 0;
    }

    /// 0 when the click was on none of them.
    uint unitAt(WidgetId clicked) const
    {
        foreach (i, unit; units)
            if (frames[i].root == clicked)
                return unit;
        return 0;
    }

    void castEnded(Ui ui, uint unit, CastEnd how, Vec4 colour)
    {
        foreach (i, known; units)
            if (known == unit)
                frames[i].cast_.end(ui, how, colour);
    }

    /// The units have other numbers.
    void renumbered()
    {
        foreach (ref frame; frames)
            frame.frame.forget();
    }

    void clear()
    {
        foreach (ref frame; frames)
        {
            frame.cast_.state = CastBar.State.idle;
            frame.frame.forget();
        }
    }
}

/// The frames of the player, the target, the focus, the friends and the enemies, with their casts and auras. The HUD treats them as one.
module engine.client.frames;

import engine.client.buttons : Aura;
import engine.client.castbar : CastBar;
import engine.client.controlmarks : BigEffect, ControlMarks;
import engine.client.members : Members;
import engine.client.otherframe : OtherFrame;
import engine.client.smallframes : isLarge, SmallFrames;
import engine.client.spot : Spot;
import engine.client.unitframe : UnitFrame;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : CastEnd, FrameOf, ScreenView, UnitView;
import std.algorithm : max;

package struct Frames
{
    private enum float focusScale = 0.75f;  // TargetFrame.lua:17
    UnitFrame player;
    CastBar ownCast;
    OtherFrame target, focus;
    Members friends, enemies;
    SmallFrames manyFriends, manyEnemies;   /// instead of them, with many on a side
    WidgetId focusPlace;                    /// holds the frame of the focus, and has its size
    Aura[] playerAuras;                     /// the HUD shows them after the plates, whose widgets come first
    private ControlMarks ownControls;
    private BigEffect ownEffect;

    this(Ui ui)
    {
        player = UnitFrame(ui, ui.create("player"));
        target = OtherFrame(ui, ui.create("target"));
        focusPlace = ui.create("focus");
        ui[focusPlace].scale = focusScale;
        focus = OtherFrame(ui, ui.create("target", focusPlace));
        ui[focus.root].offset = Vec2.init;
        friends = Members(ui, "friends", 320);
        enemies = Members(ui, "enemies", 500);
        manyFriends = SmallFrames(ui, ui.create("manyFriends", friends.root), false, 1 / ui[friends.root].scale);
        manyEnemies = SmallFrames(ui, ui.create("manyEnemies"), true);
        ownCast = CastBar(ui, ui.create("castBar"), false);
        ownEffect = BigEffect(ui, ui.part(player.root, "effect"));
        ownControls = ControlMarks(ui.part(player.root, "controls"), 24);
    }

    /// The frame that was clicked, or none.
    Spot find(WidgetId clicked) const
    {
        if (const unit = max(friends.unitAt(clicked), enemies.unitAt(clicked), manyFriends.unitAt(clicked), manyEnemies.unitAt(clicked)))
            return Spot(Spot.Kind.member, unit);
        if (clicked == player.root)
            return Spot(Spot.Kind.frame, 0, FrameOf.player);
        if (clicked == target.root)
            return Spot(Spot.Kind.frame, 0, FrameOf.target);
        if (clicked == focus.root)
            return Spot(Spot.Kind.frame, 0, FrameOf.focus);
        return Spot.init;
    }

    void castEnded(Ui ui, FrameOf whose, CastEnd how, Vec4 colour)
    {
        auto bar = whose == FrameOf.player ? &ownCast : whose == FrameOf.target ? &target.cast_ : &focus.cast_;
        bar.end(ui, how, colour);
    }

    /// On the small frame of this unit.
    void unitCastEnded(Ui ui, uint unit, CastEnd how, Vec4 colour)
    {
        foreach (list; [&friends, &enemies])
            list.castEnded(ui, unit, how, colour);
        foreach (list; [&manyFriends, &manyEnemies])
            list.castEnded(ui, unit, how, colour);
    }

    /// The next match reuses them.
    void clear()
    {
        ownCast.state = target.cast_.state = focus.cast_.state = CastBar.State.idle;
        forgetHealth();
        friends.clear();
        enemies.clear();
        manyFriends.forget(true);
        manyEnemies.forget(true);
    }

    /// The units have other numbers.
    void renumbered()
    {
        forgetHealth();
        friends.renumbered();
        enemies.renumbered();
        manyFriends.forget(false);
        manyEnemies.forget(false);
    }

    /// The friend at this place, counted from 0. 0 for nobody, or somebody who is not in sight.
    uint friendAt(size_t place) const
    {
        return max(friends.unitOf(place), manyFriends.unitOf(place));
    }

    private void forgetHealth()
    {
        player.forget();
        target.frame.forget();
        focus.frame.forget();
    }

    void show(Ui ui, const ref ScreenView view, float seconds, scope Vec4 delegate(string) const colour, const Vec4[3] controlColours)
    {
        const hostile = colour("hostile"), friendly = colour("friendly");
        Vec4 castColour(const ref UnitView of) { return colour(of.cast_.shielded ? "castShielded" : "casting"); }
        player.show(ui, view.player, seconds, colour("health"));
        target.show(ui, view.target, seconds, hostile, friendly, castColour(view.target), controlColours);
        focus.show(ui, view.focus, seconds, hostile, friendly, castColour(view.focus), controlColours);
        const large = isLarge(view), target = view.target.there ? view.target.unit : 0;
        friends.show(ui, large ? null : view.friends, seconds, hostile, friendly, &castColour, controlColours);
        enemies.show(ui, large ? null : view.enemies, seconds, hostile, friendly, &castColour, controlColours);
        manyFriends.show(ui, large ? view.friends : null, target, seconds, friendly, &castColour, controlColours);
        manyEnemies.show(ui, large ? view.enemies : null, target, seconds, hostile, &castColour, controlColours);
        ownCast.show(ui, view.player.cast_, seconds, castColour(view.player));
        if (view.held.title.length)
            ownCast.hide(ui);           // the card lies there and says more than that the cast is broken
        ownEffect.show(ui, view.player.important);
        ownControls.show(ui, view.player.controls, controlColours);
    }

    /// The spell of the vow that the pointer is on, or 0.
    uint vowUnder(const Ui ui, float[2] pointer) const
    {
        foreach (frame; [&player, &target.frame, &focus.frame])
            if (const spell = frame.vowUnder(ui, pointer))
                return spell;
        const spell = friends.vowUnder(ui, pointer);
        return spell ? spell : enemies.vowUnder(ui, pointer);
    }

    void draw(Ui ui, ref FlatVertex[] paint, float unquiet) const
    {
        player.draw(ui, paint, unquiet);
        foreach (frame; [&target, &focus])
            frame.draw(ui, paint, unquiet);
        foreach (side; [&friends, &enemies])
            side.draw(ui, paint, unquiet);
        foreach (side; [&manyFriends, &manyEnemies])
            side.draw(ui, paint, unquiet);
        ownCast.draw(ui, paint);
    }
}

/// What the player is told while they are lost: what holds them, what ends it, and a line of ink that runs out with the time. WoW leaves this to addons
/// (its own LossOfControlFrame came later); the way of showing it is ours.
module engine.client.held;

import engine.client.ink;
import engine.core.math : Vec2, Vec4;
import engine.game.auras : hasAura;
import engine.game.defs : AuraKind, SpellId;
import engine.game.events : AuraEnd, AuraRemoved;
import engine.game.helpless : isHelpless;
import engine.game.rules : Rules;
import engine.game.unit : Aura, Unit;
import engine.game.world : World;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : HeldView, TooltipView;
import std.algorithm : any, clamp, max;
import std.conv : text;
import std.math : ceil;
import std.uni : toUpper;

/// Of several the one that lasts longest.
HeldView heldOf(const World world, const ref Unit unit, scope TooltipView delegate(const ref Aura aura) @safe say) @safe
{
    HeldView view;
    if (!unit.alive || !hasAura(world, unit, AuraKind.lost))
        return view;
    foreach (ref aura; unit.auras)
        if (aura.length.count && aura.ends - world.now > typeof(aura.length)(cast(long) view.steps) && aura.effects.any!((ref const e) => world.rules.effect(e.def).aura == AuraKind.lost))
        {
            const said = say(aura);
            view.title = said.title;
            view.words = said.description;
            view.steps = (aura.ends - world.now).count;
            view.left = view.steps / float(aura.length.count);
            view.seconds = view.steps / 60f;
            view.began = (aura.ends - aura.length).number;
        }
    return view;
}

/// Does the card say it when it takes hold of the player? Then nothing else needs to.
bool isOnCard(const Rules rules, SpellId spell) @safe
{
    return rules.effectsOf(spell).any!((ref const row) => row.aura == AuraKind.lost);
}

/// Whoever put it there and whoever bears it are told when it ends before its time: by damage, by a friend, or by a way out.
bool endsEarly(const Rules rules, const AuraRemoved aura) @safe
{
    return aura.reason == AuraEnd.broken || aura.reason == AuraEnd.removed && rules.effectsOf(aura.spell).any!((ref const row) => isHelpless(row.aura));
}

package struct HeldStrip
{
    private enum Vec4 violet = Vec4(0.58f, 0.18f, 0.88f, 1), red = Vec4(0.80f, 0.10f, 0.10f, 1);

    private enum float drawn = 88;      /// units high, for which the lengths here are meant. Its row says how high it is
    private WidgetId root, words, swept;
    private HeldView view;
    private float fresh = 0;            /// what is left of the flash with which it opens, in seconds

    this(Ui ui)
    {
        root = ui.create("held");
        words = ui.part(root, "words");
        swept = ui.create("swept");
    }

    /// Where a word that must be obeyed sweeps in, and for whoever put it there the name of a strong control. In pixels, as wide as what is there beside its letters.
    Vec4 sweptPlace(const Ui ui) const { return ui.placeOf(swept); }

    void show(Ui ui, const HeldView view, float seconds)
    {
        const another = view.title.length && (view.title != this.view.title || view.began != this.view.began);
        fresh = another ? flashes : max(0, fresh - seconds);
        this.view = view;
        ui[root].shown = view.title.length > 0;
        ui[words].text = view.words;
        ui[words].colour = black;
    }

    void draw(Ui ui, ref FlatVertex[] paint) const
    {
        if (!view.title.length)
            return;
        const box = ui.placeOf(root), one = (box.w - box.y) / drawn, high = 40 * one;
        const top = Strip(Vec4(box.x + 30 * one, box.y, box.z - 30 * one, box.y + high), 12 * one, 3 * one, 61), low = Strip(Vec4(box.x, box.y + high - 3 * one, box.z, box.w), 8 * one, 3 * one, 73);
        low.draw(paint, black, 0, 1, 4 * one);
        low.draw(paint, paper);
        top.draw(paint, black, 0, 1, 3 * one);
        // The title, and beside it whole seconds, as over the buttons
        write(paint, view.title.toUpper, Vec2(box.x + 52 * one, box.y + high / 2), 25 * one, -1, paper, 29);
        write(paint, text(cast(int) ceil(view.seconds)), Vec2(box.z - 52 * one, box.y + high / 2), 31 * one, 1, view.seconds > 2 ? paper : red, 31);
        const line = Strip(Vec4(box.x + 20 * one, box.w - 10 * one, box.z - 20 * one, box.w - 4 * one), 2 * one, 1 * one, 17);
        line.draw(paint, black);
        line.draw(paint, violet, 0, clamp(view.left, 0f, 1f));
        if (fresh > 0)              // the letters of its words lie over it
            foreach (strip; [low, top])
                strip.draw(paint, flash(fresh));
    }
}

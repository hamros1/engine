/// What the mouse does with the interface: clicks, and abilities that are dragged from one place to another.
module engine.client.clicking;

import engine.client.bars : Placed;
import engine.client.hud : Spot;
import engine.client.input.bindings : Modifier;
import engine.client.naturepage : swearing;
import engine.client.play : Play;
import engine.client.talentwindow : TalentWindow;
import engine.core.input : InputEvent, MouseButton;
import engine.game.defs : ClassId, SpellId, TalentId;
import engine.game.spirits : isWhole;
import engine.game.step : ChooseClass, ChooseTalent, ChooseWhole;
import engine.game.talents : isVow;
import engine.game.unit : UnitId;
import engine.uimodel.views : FrameOf;
import std.algorithm : filter;
import std.array : array;

package final class Clicking
{
    private Play play;
    private Spot[MouseButton.max + 1] taken;    /// by the interface, from the press to the release
    private uint[MouseButton.max + 1] asked;    /// which question stood there when the button went down
    private float[2] pressedAt = 0; /// the left button
    private bool mayDrag;           /// since then, and an ability is under it

    this(Play play)
    {
        this.play = play;
    }

    /// Where nobody plays only the menu can be clicked, and what somebody asks.
    bool takesMenu(const InputEvent event)
    {
        const down = event.kind == InputEvent.Kind.buttonDown;
        if (!down && event.kind != InputEvent.Kind.buttonUp)
            return false;
        const spot = play.presentation.hud.spotAt(event.x, event.y);
        const began = taken[event.button];
        const isMine = spot.kind == Spot.Kind.option || spot.kind == Spot.Kind.question;
        taken[event.button] = down && isMine ? spot : Spot.init;
        if (down)
            asked[event.button] = play.presentation.hud.windows.question.now;
        else if (isMine && began == spot)
        {
            if (spot.kind == Spot.Kind.option)
                play.presentation.hud.choose(spot.slot);
            else
                answer(spot, event.button);
        }
        return isMine;
    }

    /// Only what stood there from the press to the release: another question can have come meanwhile.
    private void answer(Spot spot, MouseButton button)
    {
        if (asked[button] == play.presentation.hud.windows.question.now)
            play.presentation.hud.pressWindow(spot);
    }

    /// The interface takes a click before the world does, and keeps the button until it is released. While the mouse looks around it has no
    /// pointer to click with. A click counts where it began and ended, as in WoW.
    bool takes(const InputEvent event)
    {
        if (event.kind == InputEvent.Kind.focusLost)
        {
            taken[] = Spot.init;
            mayDrag = false;
            play.presentation.hud.windows.natures.hold(0, false);
        }
        if (event.kind == InputEvent.Kind.pointer && mayDrag && play.presentation.hud.isDrag(pressedAt, [event.x, event.y]))
            pickUp(taken[MouseButton.left]);
        const down = event.kind == InputEvent.Kind.buttonDown;
        if (!down && event.kind != InputEvent.Kind.buttonUp)
            return false;
        const spot = play.presentation.hud.spotAt(event.x, event.y);
        if (down)
        {
            asked[event.button] = play.presentation.hud.windows.question.now;
            if (spot.kind != Spot.Kind.macro_)
                play.presentation.hud.macros.leave();
            play.presentation.hud.windows.leave();
            const goods = &play.presentation.hud.windows.goods;
            const carries = play.presentation.hud.carried.what || goods.lifted;
            taken[event.button] = play.actions.controls.wantsMouse ? Spot.init : carries ? Spot(Spot.Kind.carried) : spot;
            if (event.button == MouseButton.left)
            {
                pressedAt = [event.x, event.y];
                if (taken[event.button].kind == Spot.Kind.nature)
                    play.presentation.hud.windows.natures.hold(spot.slot, true);
                // what hangs on the pointer goes down first: after a lost focus it still hangs there
                mayDrag = !carries && (spot.kind == Spot.Kind.entry || spot.kind == Spot.Kind.macro_ && play.presentation.hud.macros.macroAt(spot.slot)
                    || spot.kind == Spot.Kind.button && play.actions.holds(Modifier.shift) || goods.mayLift(spot));
            }
            return taken[event.button].kind != Spot.Kind.none;
        }
        const began = taken[event.button];
        taken[event.button] = Spot.init;
        if (event.button == MouseButton.left)
        {
            mayDrag = false;
            play.presentation.hud.windows.natures.hold(0, false);
        }
        if (began.kind == Spot.Kind.none)
            return false;
        if (began.kind == Spot.Kind.carried)
        {
            putDown(spot);
            return true;
        }
        if (began != spot)
            return true;
        if (spot.kind == Spot.Kind.button)
            play.press(spot.slot);
        else if (spot.kind == Spot.Kind.option)
            play.presentation.hud.choose(spot.slot);
        else if (spot.kind == Spot.Kind.entry)
        {
            const entry = play.presentation.hud.book.at(spot.slot);
            if (entry && entry.movable)
                play.use(SpellId(entry.spell));
        }
        else if (spot.kind == Spot.Kind.talent && spot.slot < TalentWindow.leaf)
            wish(spot.slot);
        else if (spot.kind == Spot.Kind.macro_)
            play.presentation.hud.clickMacros(spot.slot, [event.x, event.y]);
        else if (spot.kind == Spot.Kind.seek)
        {
            play.presentation.hud.pressWindow(spot);
            play.wantsSeek = true;
        }
        else if (spot.kind == Spot.Kind.question)
            answer(spot, event.button);
        else if (spot.kind == Spot.Kind.talk || spot.kind == Spot.Kind.people || spot.kind == Spot.Kind.paper || spot.kind == Spot.Kind.size
            || spot.kind == Spot.Kind.bags || spot.kind == Spot.Kind.character || spot.kind == Spot.Kind.nature || spot.kind == Spot.Kind.spirit || spot.kind == Spot.Kind.forge
            || spot.kind == Spot.Kind.gains || spot.kind == Spot.Kind.small || spot.kind == Spot.Kind.shows || spot.kind == Spot.Kind.reminder || spot.kind == Spot.Kind.talent)
            play.presentation.hud.pressWindow(spot, event.button == MouseButton.right);
        else if (spot.kind == Spot.Kind.member)
        {
            if (event.button == MouseButton.left)
                play.select(UnitId(cast(uint) spot.slot));
        }
        else if (spot.kind == Spot.Kind.frame && event.button == MouseButton.left)
            play.select(spot.frame == FrameOf.player ? play.own : spot.frame == FrameOf.target ? play.targeting.target : play.targeting.focus);
        return true;
    }

    /// Chooses a talent. The next match begins with the same wishes, which can change until the row opens.
    private void wish(size_t number)
    {
        if (const other = play.presentation.hud.talents.classAt(number))
            return play.give(ChooseClass(ClassId(other)));
        const id = TalentId(play.presentation.hud.talents.at(number));
        const def = play.world.rules.findTalent(id);
        if (!def)
            return;
        play.wishes = play.wishes.filter!(old => play.world.rules.talent(old).class_ != def.class_ || play.world.rules.talent(old).row != def.row).array ~ id;
        const unit = &play.world.unit(play.own), choice = unit.plansWhole ? unit.plannedWhole : unit.talents;
        if (isVow(play.world.rules, id) && isWhole(play.world.rules, choice))       // then it cannot be sworn by itself
            play.give(ChooseWhole(swearing(play.world.rules, choice, id)));
        else
            play.give(ChooseTalent(id));
    }

    /// From the book it is a copy, from the bar the ability itself. As in WoW also during a fight.
    private void pickUp(Spot spot)
    {
        mayDrag = false;
        auto carried = &play.presentation.hud.carried;
        if (spot.kind == Spot.Kind.entry)
        {
            const entry = play.presentation.hud.book.at(spot.slot);
            if (!entry || !entry.movable)
                return;
            carried.what = Placed(SpellId(entry.spell));
        }
        else if (spot.kind == Spot.Kind.macro_)
        {
            carry(Placed(SpellId.init, play.presentation.hud.macros.macroAt(spot.slot)));
        }
        else if (spot.kind == Spot.Kind.bags || spot.kind == Spot.Kind.character)
            play.presentation.hud.windows.goods.lift(spot);
        else
        {
            if (spot.kind != Spot.Kind.button || !play.bar[spot.slot])
                return;
            carry(play.bar[spot.slot]);
            place(spot.slot, Placed.init);
        }
        taken[MouseButton.left] = Spot(Spot.Kind.carried);
    }

    /// What lay in that place hangs on the pointer afterwards (CGActionBar::PutActionInSlot). Anywhere else the ability is gone.
    private void putDown(Spot spot)
    {
        if (play.presentation.hud.windows.goods.lifted)
            return play.presentation.hud.windows.goods.drop(spot);
        auto carried = &play.presentation.hud.carried;
        const what = carried.what;
        carried.what = Placed.init;
        if (!what || spot.kind != Spot.Kind.button)
            return;
        const old = play.bar[spot.slot];
        place(spot.slot, what);
        if (old != what)
            carry(old);
    }

    private void carry(Placed what)
    {
        play.presentation.hud.carried.what = what;
        if (what.macro_)
            play.presentation.hud.carried.picture = play.macroUse.pictureOf(play.macros.at(play.world.unit(play.own).class_, what.macro_));
    }

    private void place(size_t slot, Placed what)
    {
        play.bar[slot] = what;
        play.bars.keep(play.world.unit(play.own).class_, play.bar);
    }
}

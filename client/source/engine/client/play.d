/// Joins the player's actions, selection and presentation for one view of a fight.
module engine.client.play;

import engine.client.input.actions : Actions;
import engine.client.hud : Spot;
import engine.client.targeting : candidatesOf, Targeting;
import engine.client.view.presentation : Presentation;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.time : ticksPerSecond;
import engine.game.defs : SpellFlag, SpellId;
import engine.game.events;
import engine.game.step : Command, StartAttack, StopAttack, StopCasting, UseSpell;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol.messages : CastAnswer, CastSpell, EnterArea, MatchState;
import engine.uimodel.views : FrameOf;
import std.sumtype : match, SumType;

/// The app decides how to report these. Commands never wait on this queue.
alias Notice = SumType!(bool, CastFailed, UnitDied, Damaged, CastSpell, CastAnswer, EnterArea, MatchState, ubyte);

final class Play
{
    World world;
    UnitId own;
    SpellId[12] bar;
    Actions actions;
    Targeting targeting;
    Presentation presentation;
    Notice[] notices;
    bool unused;                /// the last press was a key without a command
    double elapsedSteps = 0;    /// includes the fraction between pictures
    private Command[] waiting;
    private Spot[MouseButton.max + 1] taken;    /// by the interface, from the press to the release
    private bool chose;             /// Only a player selection, including clearing the target.

    this(Presentation presentation)
    {
        this.presentation = presentation;
        actions.bindings = presentation.hud.bindings;
    }

    float advance(double elapsed)
    {
        import std.algorithm : min;

        elapsedSteps += elapsed * ticksPerSecond;
        return cast(float) min(elapsed, 0.25);
    }

    /// Returns false when the player leaves by the menu.
    bool handle(const InputEvent event, bool canStop)
    {
        actions.hear(event);
        unused = false;
        if (presentation.hud.menuTakes(event, actions.chordOf(event)))
            return true;
        if (ofInterface(event))
            return !presentation.hud.menu.leaves;
        actions.handle(event);
        unused = event.kind == InputEvent.Kind.keyDown && !actions.known;
        if (event.kind == InputEvent.Kind.buttonDown &&
            (event.button == MouseButton.left || event.button == MouseButton.right))
        {
            const view = presentation.displayed;
            targeting.hasPress = view.size[0] > 0 && view.size[1] > 0;
            if (targeting.hasPress)
                targeting.pressed = view.at(event.x / view.size[0] * 2 - 1, 1 - event.y / view.size[1] * 2, world);
        }
        if (event.kind == InputEvent.Kind.buttonUp)
        {
            float x, y;
            const button = actions.controls.takeClick(x, y);
            if (button && targeting.hasPress)
            {
                targeting.clicked = button;
                targeting.picked = targeting.pressed;
            }
        }
        if (!actions.controls.wantsMouse)
        {
            targeting.hasPress = false;
            targeting.pressed = UnitId.init;
        }
        if (actions.toggle)
            notices ~= Notice(presentation.speaker.toggle());
        if (actions.press)
            press(actions.slot, actions.atFocus);
        if (actions.focus)
        {
            targeting.focus = targeting.target;     // without a target nobody, as in WoW
            presentation.focused();
        }
        if (actions.directional)
        {
            import engine.game.control : MoveInput;
            import engine.protocol.units : encodeFacing, decodeFacing;
            const unit = &world.unit(own);
            const spell = world.rules.directionalSpell(unit.class_, unit.level);
            if (spell)
            {
                const facing = cast(float) decodeFacing(encodeFacing(actions.controls.facing));
                UseSpell use = {spell: spell, travelInput: MoveInput(0, actions.controls.directions, facing)};
                give(use);
            }
        }
        if (actions.next)
            next(actions.back);
        if (actions.attack)
        {
            if (world.unit(own).attacking)
                give(StopAttack());
            else
                attack();
        }
        if (event.kind == InputEvent.Kind.keyDown && event.key == Key.escape)
        {
            if (canStop)
                give(StopCasting());
            else if (targeting.target)
                select(UnitId.init);
            else
                presentation.hud.openMenu();
        }
        return true;
    }

    /// The interface takes a click before the world does, and keeps the button until it is released. While the mouse looks around it has no
    /// pointer to click with. A click counts where it began and ended, as in WoW.
    private bool ofInterface(const InputEvent event)
    {
        if (event.kind == InputEvent.Kind.focusLost)
            taken[] = Spot.init;
        const down = event.kind == InputEvent.Kind.buttonDown;
        if (!down && event.kind != InputEvent.Kind.buttonUp)
            return false;
        const spot = presentation.hud.spotAt(event.x, event.y);
        if (down)
        {
            taken[event.button] = actions.controls.wantsMouse ? Spot.init : spot;
            return taken[event.button].kind != Spot.Kind.none;
        }
        const began = taken[event.button];
        taken[event.button] = Spot.init;
        if (began.kind == Spot.Kind.none)
            return false;
        if (began != spot)
            return true;
        if (spot.kind == Spot.Kind.button)
            press(spot.slot, actions.wantsFocus);
        else if (spot.kind == Spot.Kind.option)
            presentation.hud.choose(spot.slot);
        else if (event.button == MouseButton.left)
            select(spot.frame == FrameOf.player ? own : spot.frame == FrameOf.target ? targeting.target : targeting.focus);
        return true;
    }

    private void press(size_t slot, bool atFocus)
    {
        presentation.hud.press(slot);
        use(bar[slot], atFocus);
    }

    private void give(T)(T action)
    {
        waiting ~= Command(own, typeof(Command.action)(action));
    }

    /// The caller takes the commands immediately after a key or click, in order.
    Command[] take(out bool selected)
    {
        selected = chose;
        chose = false;
        auto commands = waiting;
        waiting = null;
        return commands;
    }

    private bool next(bool back)
    {
        bool selected;
        const found = targeting.next(candidatesOf(world, own), world.unit(own), elapsedSteps, back, selected);
        if (selected)
            changed();
        return found;
    }

    private void select(UnitId target)
    {
        if (targeting.select(target))
            changed();
    }

    private void changed()
    {
        chose = true;
        presentation.selected(targeting.target, hasEnemy);
        UnitId target;
        if (targeting.attack(world.unit(own), world.units, target))
        {
            if (target)
                give(StartAttack(target));
            else
                give(StopAttack());
        }
    }

    private bool hasEnemy() const
    {
        return targeting.hasEnemy(world.unit(own), world.units);
    }

    /// As in WoW, whoever attacks nobody gets the nearest enemy.
    private void attack()
    {
        if (hasEnemy || next(false))
            give(StartAttack(targeting.target));
    }

    /// At the focus the target stays, and without a focus the spell has nobody to go to.
    private void use(SpellId spell, bool atFocus)
    {
        if (!spell)
            return;
        if (world.rules.spell(spell).flags.has(SpellFlag.startsAttack) && !atFocus && !hasEnemy)
            next(false);
        give(UseSpell(spell, atFocus ? targeting.focus : targeting.target));
    }

    void click()
    {
        const button = targeting.clicked;
        if (!button)
            return;
        const found = targeting.picked;
        targeting.clicked = MouseButton.none;
        targeting.picked = UnitId.init;
        if (button == MouseButton.left || found)
            select(found);
        if (button == MouseButton.right && found && hasEnemy)
            give(StartAttack(found));
    }

    void describe(const ref GameEvent event)
    {
        presentation.describe(event, targeting.target, targeting.focus);
        event.match!(
            (const CastFailed failed) {
                if (failed.caster == own)
                    notices ~= Notice(failed);
            },
            (const UnitDied died) { notices ~= Notice(died); },
            (const _) {},
        );
    }

    void observe(float facing, float seconds)
    {
        presentation.observe(actions.controls, facing);
        foreach (ref result; presentation.advance(seconds))
            notices ~= Notice(result);
    }
}

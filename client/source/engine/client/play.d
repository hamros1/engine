/// Joins the player's actions, selection and presentation for one view of a fight.
module engine.client.play;

import engine.client.input.actions : Actions;
import engine.client.targeting : candidatesOf, Targeting;
import engine.client.view.presentation : Presentation;
import engine.core.input : InputEvent, MouseButton;
import engine.core.time : ticksPerSecond;
import engine.game.defs : SpellFlag, SpellId;
import engine.game.events;
import engine.game.step : Command, StartAttack, StopAttack, StopCasting, UseSpell;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol.messages : CastAnswer, CastSpell, EnterArea, MatchState;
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
    double elapsedSteps = 0;    /// includes the fraction between pictures
    private Command[] waiting;
    private bool chose;             /// Only a player selection, including clearing the target.

    this(Presentation presentation)
    {
        this.presentation = presentation;
    }

    float advance(double elapsed)
    {
        import std.algorithm : min;

        elapsedSteps += elapsed * ticksPerSecond;
        return cast(float) min(elapsed, 0.25);
    }

    /// Returns false when escape had nothing to stop.
    bool handle(const InputEvent event, bool canStop)
    {
        actions.handle(event);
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
        {
            presentation.hud.press(actions.slot);
            use(bar[actions.slot]);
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
            next(actions.shift);
        if (actions.attack)
        {
            if (world.unit(own).attacking)
                give(StopAttack());
            else
                attack();
        }
        if (actions.escape)
        {
            if (canStop)
                give(StopCasting());
            else if (targeting.target)
                select(UnitId.init);
            else
                return false;
        }
        return true;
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

    private void use(SpellId spell)
    {
        if (!spell)
            return;
        if (world.rules.spell(spell).flags.has(SpellFlag.startsAttack) && !hasEnemy)
            next(false);
        give(UseSpell(spell, targeting.target));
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
        presentation.describe(event, targeting.target);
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

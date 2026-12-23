/// Joins the player's actions, selection and presentation for one view of a fight.
module engine.client.play;

import engine.client.bars : Bar, Bars, Placed;
import engine.client.input.actions : Actions;
import engine.client.input.bindings : Modifier;
import engine.client.helping : recipientOf;
import engine.client.hud : Spot;
import engine.client.macros : Macros;
import engine.client.macrouse : MacroUse;
import engine.client.recap : Recap;
import engine.client.talentwindow : TalentWindow;
import engine.client.targeting : candidatesOf, Targeting;
import engine.client.view.presentation : Presentation;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.time : ticksPerSecond;
import engine.game.control : MoveInput;
import engine.game.defs : EffectKind, SpellFlag, SpellId, TalentId;
import engine.game.events;
import engine.game.forms : current;
import engine.game.rules : isSteered;
import engine.game.step : ChooseTalent, Command, StartAttack, StopAttack, StopCasting, UseSpell;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol.messages : CastAnswer, CastSpell, EnterArea, MatchState;
import engine.uimodel.views : barPlaces, FrameOf;
import std.algorithm : filter;
import std.array : array;
import std.sumtype : match, SumType;

/// The app decides how to report these. Commands never wait on this queue.
alias Notice = SumType!(bool, CastFailed, UnitDied, Damaged, CastSpell, CastAnswer, EnterArea, MatchState, ubyte);

final class Play
{
    World world;
    UnitId own;
    Bar bar;                    /// as the player has it now
    Bars bars;
    MacroUse macroUse;
    Actions actions;
    Targeting targeting;
    Presentation presentation;
    Notice[] notices;
    bool unused;                /// the last press was a key without a command
    double elapsedSteps = 0;    /// includes the fraction between pictures
    package bool canStop;       /// a cast of the player
    private Command[] waiting;
    private TalentId[] wishes;      /// for every class
    private Recap recap;
    private float over = 0;         /// seconds since the end of the match
    private double clock = 0, clapped = -1;     /// seconds since the start, and when a button with a feint was last pressed
    private Spot[MouseButton.max + 1] taken;    /// by the interface, from the press to the release
    private float[2] pressedAt = 0; /// the left button
    private bool mayDrag;           /// since then, and an ability is under it
    package bool wantsSeek;         /// the button was pressed to look for a match, or to stop that
    package UnitId wantsTalk;       /// was clicked with the right button, and is no enemy
    private bool chose;             /// Only a player selection, including clearing the target.

    this(Presentation presentation)
    {
        this.presentation = presentation;
        actions.bindings = presentation.hud.bindings;
        bars = new Bars;
        macroUse = new MacroUse(this);
        presentation.hud.macros.check = (title, everybody) => macroUse.check(title, everybody);
        presentation.hud.macros.removed = (number) {
            bars.forget(world.unit(own).class_, number);
            foreach (ref place; bar)
                if (place.macro_ == number)
                    place = Placed.init;
        };
    }

    float advance(double elapsed)
    {
        import std.algorithm : min;

        elapsedSteps += elapsed * ticksPerSecond;
        return cast(float) min(elapsed, 0.25);
    }

    /// The player's own bar, or else this one.
    void fillBar(const SpellId[barPlaces] start)
    {
        const unit = &world.unit(own);
        bar = bars.of(unit.class_, unit.level, start, world.rules, macros);
        presentation.hud.beginMacros(unit.class_);
        recap = Recap.init;
        over = 0;
        foreach (id; wishes)
            give(ChooseTalent(id));
    }

    /// The macros that the player wrote earlier.
    void useMacros(Macros macros)
    {
        presentation.hud.macros.macros = macros;
    }

    package inout(Macros) macros() inout
    {
        return presentation.hud.macros.macros;
    }

    /// Returns false when the player leaves by the menu.
    bool handle(const InputEvent event, bool canStop)
    {
        actions.hear(event);
        this.canStop = canStop;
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
            const unit = &world.unit(own);
            const spell = world.rules.directionalSpell(unit.class_, unit.level);
            if (spell)
                use(spell, UnitId.init, false);
        }
        if (actions.book)
            presentation.hud.toggleBook();
        if (actions.talents)
            presentation.hud.toggleTalents();
        if (actions.member)
        {
            size_t place = 1;
            foreach (ref unit; world.units)
                if (unit.id == own ? actions.member == 1 : unit.side == world.unit(own).side && ++place == actions.member)
                {
                    select(unit.id);
                    break;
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
            if (presentation.hud.carried.what)
                presentation.hud.carried.what = Placed.init;     // ours. The order of the rest is WoW's, ToggleGameMenu
            else if (canStop)
                give(StopCasting());
            else if (presentation.hud.closeWindows())
            {
            }
            else if (targeting.target)
                select(UnitId.init);
            else
                presentation.hud.openMenu();
        }
        return true;
    }

    /// The interface takes a click before the world does, and keeps the button until it is released. While the mouse looks around it has no
    /// pointer to click with. A click counts where it began and ended, as in WoW.
    /// Between two matches there is only the interface. False when the player wants out.
    bool waits(const InputEvent event)
    {
        actions.hear(event);
        const escape = event.kind == InputEvent.Kind.keyDown && event.key == Key.escape;
        return !escape || presentation.hud.closeWindows();
    }

    private bool ofInterface(const InputEvent event)
    {
        if (event.kind == InputEvent.Kind.focusLost)
        {
            taken[] = Spot.init;
            mayDrag = false;
        }
        if (event.kind == InputEvent.Kind.pointer && mayDrag && presentation.hud.isDrag(pressedAt, [event.x, event.y]))
            pickUp(taken[MouseButton.left]);
        const down = event.kind == InputEvent.Kind.buttonDown;
        if (!down && event.kind != InputEvent.Kind.buttonUp)
            return false;
        const spot = presentation.hud.spotAt(event.x, event.y);
        if (down)
        {
            if (spot.kind != Spot.Kind.macro_)
                presentation.hud.macros.leave();
            taken[event.button] = actions.controls.wantsMouse ? Spot.init : presentation.hud.carried.what ? Spot(Spot.Kind.carried) : spot;
            if (event.button == MouseButton.left)
            {
                pressedAt = [event.x, event.y];
                mayDrag = spot.kind == Spot.Kind.entry || spot.kind == Spot.Kind.macro_ && presentation.hud.macros.macroAt(spot.slot) || spot.kind == Spot.Kind.button && actions.holds(Modifier.shift);
            }
            return taken[event.button].kind != Spot.Kind.none;
        }
        const began = taken[event.button];
        taken[event.button] = Spot.init;
        if (event.button == MouseButton.left)
            mayDrag = false;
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
            press(spot.slot, actions.wantsFocus);
        else if (spot.kind == Spot.Kind.option)
            presentation.hud.choose(spot.slot);
        else if (spot.kind == Spot.Kind.entry)
        {
            const entry = presentation.hud.book.at(spot.slot);
            if (entry && entry.movable)
                use(SpellId(entry.spell), actions.wantsFocus);
        }
        else if (spot.kind == Spot.Kind.talent)
            wish(spot.slot);
        else if (spot.kind == Spot.Kind.macro_)
            presentation.hud.clickMacros(spot.slot, [event.x, event.y]);
        else if (spot.kind == Spot.Kind.seek)
        {
            presentation.hud.pressSeek();
            wantsSeek = true;
        }
        else if (spot.kind == Spot.Kind.talk)
            presentation.hud.talk.press();
        else if (spot.kind == Spot.Kind.member)
        {
            if (event.button == MouseButton.left)
                select(UnitId(cast(uint) spot.slot));
        }
        else if (event.button == MouseButton.left)
            select(spot.frame == FrameOf.player ? own : spot.frame == FrameOf.target ? targeting.target : targeting.focus);
        return true;
    }

    /// Chooses a talent. The next match begins with the same wishes, which can change until the row opens.
    private void wish(size_t number)
    {
        if (number == TalentWindow.reminder)
            return presentation.hud.toggleTalents();
        const id = TalentId(presentation.hud.talents.at(number));
        const def = world.rules.findTalent(id);
        if (!def)
            return;
        wishes = wishes.filter!(old => world.rules.talent(old).class_ != def.class_ || world.rules.talent(old).row != def.row).array ~ id;
        give(ChooseTalent(id));
    }

    /// From the book it is a copy, from the bar the ability itself. As in WoW also during a fight.
    private void pickUp(Spot spot)
    {
        mayDrag = false;
        auto carried = &presentation.hud.carried;
        if (spot.kind == Spot.Kind.entry)
        {
            const entry = presentation.hud.book.at(spot.slot);
            if (!entry || !entry.movable)
                return;
            carried.what = Placed(SpellId(entry.spell));
        }
        else if (spot.kind == Spot.Kind.macro_)
        {
            carry(Placed(SpellId.init, presentation.hud.macros.macroAt(spot.slot)));
        }
        else
        {
            if (!bar[spot.slot])
                return;
            carry(bar[spot.slot]);
            place(spot.slot, Placed.init);
        }
        taken[MouseButton.left] = Spot(Spot.Kind.carried);
    }

    /// What lay in that place hangs on the pointer afterwards (CGActionBar::PutActionInSlot). Anywhere else the ability is gone.
    private void putDown(Spot spot)
    {
        auto carried = &presentation.hud.carried;
        const what = carried.what;
        carried.what = Placed.init;
        if (!what || spot.kind != Spot.Kind.button)
            return;
        const old = bar[spot.slot];
        place(spot.slot, what);
        if (old != what)
            carry(old);
    }

    private void carry(Placed what)
    {
        presentation.hud.carried.what = what;
        if (what.macro_)
            presentation.hud.carried.picture = macroUse.pictureOf(macros.at(world.unit(own).class_, what.macro_));
    }

    private void place(size_t slot, Placed what)
    {
        bar[slot] = what;
        bars.keep(world.unit(own).class_, bar);
    }

    private void press(size_t slot, bool atFocus)
    {
        presentation.hud.press(slot);
        if (bar[slot].macro_)
            macroUse.run(macros.at(world.unit(own).class_, bar[slot].macro_));
        else
            use(bar[slot].spell, atFocus);
    }

    package void give(T)(T action)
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

    package void select(UnitId target)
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
    package void attack()
    {
        if (hasEnemy || next(false))
            give(StartAttack(targeting.target));
    }

    /// At the focus the target stays, and without a focus the spell has nobody to go to.
    private void use(SpellId spell, bool atFocus)
    {
        if (spell)
            use(spell, atFocus ? targeting.focus : targeting.target, !atFocus);
    }

    /// Where a spell that is steered would go now. Nothing for any other.
    package MoveInput steering(SpellId spell) const
    {
        import engine.protocol.units : encodeFacing, decodeFacing;
        if (!isSteered(world.rules.displacement(spell)))
            return MoveInput.init;
        return MoveInput(0, actions.controls.directions, cast(float) decodeFacing(encodeFacing(actions.controls.facing)));
    }

    /// Whoever hammers the key of a spell with a feint wants the spell. Only a press after a pause ends it.
    private bool isSecondThought(SpellId spell)
    {
        enum pause = 0.25;              // ours, seconds
        if (!world.rules.spell(spell).feintMs)
            return false;
        const waited = clock - clapped;
        clapped = clock;
        return waited >= pause;
    }

    /// What the button is now. The server asks the same again.
    package void use(SpellId button, UnitId at, bool atTarget)
    {
        const spell = current(world, world.unit(own), button);
        if (isSteered(world.rules.displacement(spell)))
        {
            UseSpell steered = {spell: spell, travelInput: steering(spell)};
            return give(steered);
        }
        if (atTarget && world.rules.spell(spell).flags.has(SpellFlag.startsAttack) && !hasEnemy)
            next(false);
        UseSpell plain = {spell: spell, target: recipientOf(world, own, atTarget ? targeting.target : at, spell), again: isSecondThought(spell)};
        give(plain);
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
        else if (button == MouseButton.right && found != own)
            wantsTalk = found;
    }

    void describe(const ref GameEvent event)
    {
        presentation.describe(event, targeting.target, targeting.focus);
        recap.heard(world, own, presentation.looks, event);
        event.match!(
            (const CastFailed failed) {
                if (failed.caster == own)
                    notices ~= Notice(failed);
            },
            (const UnitDied died) { notices ~= Notice(died); },
            (const CastLaunched done) { lookAlong(done); },
            (const _) {},
        );
    }

    /// Whoever steps behind somebody looks where that one looks. The keys go on from there, or the next input would turn them back.
    private void lookAlong(const CastLaunched done)
    {
        import std.algorithm : any;
        if (done.caster == own && world.exists(done.target) && world.rules.effectsOf(done.spell).any!(effect => effect.kind == EffectKind.stepBehind))
            actions.controls.facing = world.unit(done.target).body_.facing;
    }

    void observe(float facing, float seconds)
    {
        clock += seconds;
        presentation.observe(actions.controls, facing);
        recap.watch(world, own);
        enum float pause = 1;       // ours: the last blow is seen before the window comes
        if (recap.isOver && over < pause && (over += seconds) >= pause)
            presentation.hud.showRecap(recap.view(presentation.looks));
        foreach (ref result; presentation.advance(seconds))
            notices ~= Notice(result);
    }
}

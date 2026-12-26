/// Joins the player's actions, selection and presentation for one view of a fight.
module engine.client.play;

import engine.client.bars : Bar, Bars, Placed;
import engine.client.builder : Builder;
import engine.client.clicking : Clicking;
import engine.client.input.actions : Actions;
import engine.client.input.bindings : Doing;
import engine.client.helping : recipientOf;
import engine.client.macros : Macros;
import engine.client.macrouse : MacroUse;
import engine.client.naturepage : changesOf, choosing, hexagonOf;
import engine.client.ending : Ending;
import engine.client.targeting : Targeting;
import engine.client.view.finish : Finish;
import engine.client.view.presentation : Presentation;
import engine.client.view.spoken : describe;
import engine.client.spiritpage : idsOf, standingOf, toggled;
import engine.client.view.shadows : Shadows;
import engine.client.view.signs : Signs;
import engine.client.spot : Spot;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.time : ticksPerSecond;
import engine.game.control : MoveInput;
import engine.game.defs : AuraKind, EffectKind, SpellFlag, SpellId, TalentId;
import engine.game.events;
import engine.client.whilebuilding : besides, build;
import engine.game.forms : baseOf, current;
import engine.game.habits : feintOf;
import engine.game.rules : isSteered, Rules;
import engine.game.spirits : openIn;
import engine.game.step : ChooseTalent, ChooseWhole, Command, StartAttack, StopAttack, StopCasting, UseSpell;
import engine.game.dashes : mayStepBehind;
import engine.game.travel : wayOf;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol.messages : CastAnswer, CastSpell, EnterArea, MatchState;
import engine.uimodel.natures : Stand;
import engine.uimodel.views : barPlaces, barRow;
import std.sumtype : match, SumType;

/// The app decides how to report these. Commands never wait on this queue.
alias Notice = SumType!(bool, CastFailed, UnitDied, Damaged, CastSpell, CastAnswer, EnterArea, MatchState, ubyte);

final class Play
{
    World world;
    UnitId own;
    Bar bar;                    /// as the player has it now
    private const(SpellId)[] laid;      /// borrowed buttons that this window has laid on the bar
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
    package TalentId[] wishes;      /// for every class, and the vow
    package TalentId[][] elsewhere; /// whole choices for the ground that one is not on
    private Ending ending;
    Finish finish;              /// the picture at the end of somebody great
    Shadows shadows;            /// behind whoever has earned one
    Signs signs;                /// likewise, before a round
    private double clock = 0, clapped = -1;     /// seconds since the start, and when a button with a feint was last pressed
    package Clicking clicking;
    package bool wantsSeek;         /// the button was pressed to look for a match, or to stop that
    package UnitId wantsTalk;       /// was clicked with the right button, and is no enemy
    package uint wantsThing;        /// the same, and it is a thing
    private uint pressedThing, pickedThing;     /// as targeting.pressed and picked
    private bool chose;             /// Only a player selection, including clearing the target.

    this(Presentation presentation)
    {
        this.presentation = presentation;
        actions.bindings = presentation.hud.bindings;
        bars = new Bars;
        macroUse = new MacroUse(this);
        clicking = new Clicking(this);
        presentation.hud.macros.check = (title, everybody) => macroUse.check(title, everybody);
        presentation.hud.windows.natures.compare = (stand) => changesOf(presentation.looks, world, world.unit(own), stand);
        presentation.hud.windows.natures.choose = &takeNature;
        presentation.hud.windows.spirits.check = (ground, choice) => standingOf(world.rules, world.unit(own), ground, choice);
        presentation.hud.windows.spirits.toggle = (choice, which) => toggled(world.rules, choice, which);
        presentation.hud.windows.spirits.choose = (ground, choice) => take(ground, idsOf(choice));
        presentation.hud.macros.removed = (number) {
            bars.forget(world.unit(own).class_, number);
            foreach (ref place; bar)
                if (place.macro_ == number)
                    place = Placed.init;
        };
    }

    /// Since the start.
    package double seconds() const { return elapsedSteps / ticksPerSecond; }

    /// As one with the vow and the spirits. The next match begins with it too.
    private void takeNature(Stand stand)
    {
        const rules = world.rules, unit = &world.unit(own);
        take(openIn(rules, world.mode).ground, choosing(rules, hexagonOf(rules), unit.plansWhole ? unit.plannedWhole : unit.talents, stand));
    }

    /// For the ground that one is on, or for the other one: that is only for whoever keeps it, and nothing changes here.
    private void take(size_t ground, TalentId[] all)
    {
        import engine.game.spirits : mostOf;
        import std.algorithm : filter;
        import std.array : array;
        const rules = world.rules;
        if (ground != openIn(rules, world.mode).ground)
        {
            elsewhere ~= all;
            return;
        }
        wishes = wishes.filter!(id => !mostOf(rules, rules.talent(id).row)).array ~ all;
        give(ChooseWhole(all));
    }

    float advance(double elapsed)
    {
        import std.algorithm : min;

        elapsedSteps += elapsed * ticksPerSecond;
        layBorrowed();
        return cast(float) min(elapsed, 0.25);
    }

    /// A button that a spirit brings along lies on the first free place of the first bar as soon as it is worn. Whoever takes it away has it away until they come back.
    private void layBorrowed()
    {
        import engine.game.spirits : isPart;
        import std.algorithm : any, canFind, countUntil;
        if (!own || own.value > world.units.length)
            return;
        const unit = &world.unit(own);
        foreach (id; unit.talents)
        {
            const spell = world.rules.talent(id).spell;
            if (!isPart(world.rules, id) || world.rules.isPassive(spell) || laid.canFind(spell))
                continue;
            laid ~= spell;
            const free = bar[0 .. barRow].countUntil!(place => !place);
            if (free < 0 || bar[].any!(place => place.spell == spell))
                continue;
            bar[free].spell = spell;
            bars.keep(unit.class_, bar);
        }
    }

    /// Against the computer nobody keeps it but this window: a new match begins with what was chosen in calm last.
    const(TalentId)[] kept(const Rules rules) const
    {
        import engine.game.talents : isKept;
        import std.algorithm : filter;
        import std.array : array;
        return wishes.filter!(id => isKept(rules, id)).array;
    }

    /// The player's own bar, or else this one.
    void fillBar(const SpellId[barPlaces] start)
    {
        const unit = &world.unit(own);
        bar = bars.of(unit.class_, unit.level, start, world.rules, macros);
        presentation.hud.beginMacros(unit.class_);
        ending = Ending.init;
        finish.clear();
        shadows.clear();
        presentation.hud.banner.clear();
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

    /// Returns false when the player leaves or logs out by the menu.
    bool handle(const InputEvent event, bool canStop)
    {
        actions.hear(event);
        this.canStop = canStop;
        unused = false;
        const answers = event.kind == InputEvent.Kind.buttonDown && presentation.hud.spotAt(event.x, event.y).kind == Spot.Kind.question;
        if (finish.takes(event) || !answers && presentation.hud.windows.forge.strikes.takes(event))
            return true;
        if (presentation.builder && presentation.builder.isOpen && (besides(this, event) || presentation.builder.takes(event)))
            return true;
        if (presentation.hud.menuTakes(event, actions.chordOf(event)))
            return true;
        if (clicking.takes(event))
        {
            if (presentation.hud.menu.builds)
                build(this);
            return !presentation.hud.menu.leaves && !presentation.hud.menu.logsOut;
        }
        actions.handle(event);
        unused = event.kind == InputEvent.Kind.keyDown && !actions.known;
        if (event.kind == InputEvent.Kind.buttonDown &&
            (event.button == MouseButton.left || event.button == MouseButton.right))
        {
            const view = presentation.displayed;
            targeting.hasPress = view.size[0] > 0 && view.size[1] > 0;
            if (targeting.hasPress)
            {
                const x = event.x / view.size[0] * 2 - 1, y = 1 - event.y / view.size[1] * 2;
                targeting.pressed = view.at(x, y, world);
                pressedThing = targeting.pressed ? 0 : presentation.things.pick(view.camera.position, view.camera.towards(x, y, view.aspect), (from, to) => view.sees(from, to, world));
            }
        }
        if (event.kind == InputEvent.Kind.buttonUp)
        {
            float x, y;
            const button = actions.controls.takeClick(x, y);
            if (button && targeting.hasPress)
            {
                targeting.clicked = button;
                targeting.picked = targeting.pressed;
                pickedThing = pressedThing;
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
            press(actions.slot);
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
        if (actions.people)
            presentation.hud.togglePeople();
        if (actions.bags)
            presentation.hud.toggleBags();
        if (actions.character)
            presentation.hud.toggleCharacter();
        if (actions.chat)
            presentation.hud.windows.chat.open();
        if (actions.member)
        {
            const who = actions.member == 1 ? own : UnitId(presentation.hud.frames.friendAt(actions.member - 2));
            if (who)
                select(who);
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
            if (presentation.hud.windows.goods.lifted)
                presentation.hud.windows.goods.lifted = 0;
            else if (presentation.hud.carried.what)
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

    /// Where somebody builds, or null. Whoever goes away stops building, also when a match calls them.
    void comesTo(Builder builder)
    {
        if (presentation.builder && presentation.builder !is builder)
            presentation.builder.close();
        presentation.builder = builder;
    }

    /// Between two matches there are only the windows, the menu and the chat. False when the player leaves or logs out by the menu.
    bool waits(const InputEvent event)
    {
        actions.hear(event);
        if (presentation.hud.menuTakes(event, actions.chordOf(event)))
            return true;
        if (clicking.takesMenu(event))
            return !presentation.hud.menu.leaves && !presentation.hud.menu.logsOut;
        if (actions.means(event, Doing.chat))
            presentation.hud.windows.chat.open();
        if (event.kind == InputEvent.Kind.keyDown && event.key == Key.escape && !presentation.hud.closeWindows())
            presentation.hud.openMenu();
        return true;
    }

    package void press(size_t slot)
    {
        presentation.hud.press(slot);
        if (bar[slot].macro_)
            macroUse.run(macros.at(world.unit(own).class_, bar[slot].macro_));
        else
            use(bar[slot].spell);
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
        const found = targeting.next(world, own, elapsedSteps, back, selected);
        if (selected)
            changed();
        return found;
    }

    package void select(UnitId target)
    {
        if (targeting.select(target))
            changed();
    }

    void changed()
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

    /// As in WoW, whoever attacks nobody gets the enemy that the key for the next one would take.
    package void attack()
    {
        if (hasEnemy || next(false))
            give(StartAttack(targeting.target));
    }

    package void use(SpellId spell)
    {
        if (spell)
            use(spell, targeting.target, true);
    }

    /// Where a spell that is steered would go now. Nothing for any other.
    package MoveInput steering(SpellId spell, UnitId at) const
    {
        import engine.protocol.units : encodeFacing, decodeFacing;
        if (!isSteered(wayOf(world, world.unit(own), spell, at)) && !mayStepBehind(world, world.unit(own), spell))
            return MoveInput.init;
        return MoveInput(0, actions.controls.directions, cast(float) decodeFacing(encodeFacing(actions.controls.facing)));
    }

    /// Whoever hammers the key of a spell with a feint wants the spell. Only a press after a pause ends it, and only while that spell is being cast.
    private bool isSecondThought(SpellId spell)
    {
        enum pause = 0.25;              // ours, seconds
        if (!feintOf(world.rules, world.unit(own), world.rules.spell(spell)))
            return false;
        const waited = clock - clapped, winding = world.unit(own).cast_.spell;
        clapped = clock;
        return waited >= pause && canStop && (!winding || baseOf(world.rules.spell(winding)) == baseOf(world.rules.spell(spell)));
    }

    /// What the button is now. The server asks the same again.
    package void use(SpellId button, UnitId at, bool atTarget)
    {
        const spell = current(world, world.unit(own), button);
        if (atTarget)
            at = targeting.target;
        if (mayStepBehind(world, world.unit(own), spell))
            at = isSteered(wayOf(world, world.unit(own), spell, targeting.target)) ? UnitId.init : targeting.target;
        if (mayStepBehind(world, world.unit(own), spell) || isSteered(wayOf(world, world.unit(own), spell, at)))
        {
            UseSpell steered = {spell: spell, target: mayStepBehind(world, world.unit(own), spell) ? at : UnitId.init, travelInput: steering(spell, at)};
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
        {
            wantsTalk = found;
            wantsThing = found ? 0 : pickedThing;
        }
    }

    void describe(const ref GameEvent event)
    {
        import std.algorithm : any;
        presentation.describe(event, targeting.target, targeting.focus);
        ending.heard(world, own, presentation.looks, event);
        finish.heard(world, presentation, event);
        shadows.heard(event);
        event.match!(
            (const CastFailed failed) { if (failed.caster == own) notices ~= Notice(failed); },
            (const UnitDied died) { notices ~= Notice(died); },
            (const CastLaunched done) {
                if (world.rules.effectsOf(done.spell).any!(effect => effect.kind == EffectKind.stepBehind))
                    lookAlong(done.caster, done.target);
            },
            (const SpellTriggered proc) {
                if (proc.caster == own || proc.target == own)
                    presentation.models.worked[proc.spell.value] = true;
                if (world.rules.effectsOf(proc.spell).any!(effect => effect.aura == AuraKind.stepsBehind))
                    lookAlong(proc.caster, proc.target);
            },
            (const Healed help) { presentation.leeched(event, help); },
            (const _) {},
        );
    }

    /// Whoever steps behind somebody looks where that one looks. The server has said that the step was made. The keys go on from there, or the next input would
    /// turn them back.
    private void lookAlong(UnitId who, UnitId behind)
    {
        if (who == own && behind != own && world.exists(behind))
            actions.controls.facing = world.unit(behind).body_.facing;
    }

    void observe(float facing, float seconds)
    {
        clock += seconds;
        presentation.observe(actions.controls, facing);
        presentation.hud.menu.mayBuild = presentation.builder && presentation.builder.site.mayBuild;
        if (presentation.hud.windows.forge.strikes.step(seconds))       // before what is heard is played, so both come with the same picture
            presentation.struck();
        ending.observe(world, own, presentation, seconds, finish.comes);
        finish.advance(world, own, presentation, seconds);
        presentation.hud.banner.held = finish.runs;
        foreach (ref result; presentation.advance(seconds))
            notices ~= Notice(result);
        shadows.off = !presentation.hud.windows.shows.seesShadows;
        shadows.advance(world, own, presentation, seconds);
    }
}

/// Uses a macro against the fight as it is now, and shows what it would do.
module engine.client.macrouse;

import engine.client.input.bindings : Modifier;
import engine.client.helping : recipientOf;
import engine.client.macros;
import engine.client.play : Play;
import engine.game.cast_ : mayQueue, whyNot;
import engine.game.defs : SpellId;
import engine.game.events : CastFailure;
import engine.game.forms : current;
import engine.game.space : mayAttack;
import engine.game.step : StartAttack, StopCasting;
import engine.game.unit : UnitId;
import engine.uimodel.views : barPlaces, MacroView, ScreenView;

final class MacroUse
{
    private Play play;
    private const(Line)[][string] readMacros;   /// by their text

    this(Play play)
    {
        this.play = play;
    }

    /// Everything in one go, as with several keys at the same moment. Of the abilities that share the global cooldown only the first that can be used
    /// is, and when none can, the first says why.
    void run(const Macro macro_)
    {
        SpellId refused;
        UnitId refusedAt;
        bool usedGlobal, used, stopped;
        foreach (ref line; linesOf(macro_))
        {
            const now = moment;         // a line before this one can have chosen another target
            Who who;
            string title;
            if (!line.choose(now, who, title))
                continue;
            const at = unitOf(who);
            final switch (line.does)
            {
            case Does.target:
                if (at)
                    play.select(at);
                break;
            case Does.focus:
                play.targeting.focus = at;
                play.presentation.focused();
                break;
            case Does.startattack:
                if (who == Who.target)
                    play.attack();
                else if (at && mayAttack(play.world.unit(play.own), play.world.unit(at)))
                    play.give(StartAttack(at));
                break;
            case Does.stopcasting:
                if (play.canStop && !stopped)
                    play.give(StopCasting());
                stopped = play.canStop;
                break;
            case Does.cast_:
                const unit = &play.world.unit(play.own);
                const button = play.presentation.models.named(play.world.rules, unit.class_, title);
                if (!button)
                    break;              // of another class
                const spell = current(play.world, *unit, button);
                const global = play.world.rules.spell(spell).globalCooldownMs > 0;
                if (global && usedGlobal)
                    break;
                const to = recipientOf(play.world, play.own, at, spell);
                const reason = whyNot(play.world, *unit, spell, to, false, false, play.steering(spell, to));
                const freed = stopped && (reason == CastFailure.casting || reason == CastFailure.globalCooldown);
                if (reason && !freed && !mayQueue(play.world, *unit, spell, reason))
                {
                    if (!refused)
                    {
                        refused = spell;
                        refusedAt = at;
                    }
                    break;
                }
                play.use(spell, at, who == Who.target);
                used = true;
                usedGlobal |= global;
                break;
            }
        }
        if (refused && !used)
            play.use(refused, refusedAt, refusedAt == play.targeting.target);
    }

    private const(Line)[] linesOf(const Macro macro_)
    {
        if (const known = macro_.text in readMacros)
            return *known;
        Problem problem;
        return readMacros[macro_.text] = read(macro_.text, (title) => Trouble.none, problem);
    }

    private UnitId unitOf(Who who) const
    {
        const id = who == Who.target ? play.targeting.target : who == Who.focus ? play.targeting.focus : play.own;
        return play.world.exists(id) ? id : UnitId.init;
    }

    private Moment moment() const
    {
        Moment now = {shift: play.actions.holds(Modifier.shift), ctrl: play.actions.holds(Modifier.control), alt: play.actions.holds(Modifier.alt)};
        foreach (who, ref seen; now.seen)
            if (const id = unitOf(cast(Who) who))
            {
                const unit = &play.world.unit(id);
                const friend = unit.side == play.world.unit(play.own).side;
                seen = Seen(true, friend, !friend, !unit.alive);
            }
        return now;
    }

    /// The ability that it would use now, and at whom.
    private SpellId abilityOf(const Macro macro_, out UnitId at)
    {
        const now = moment;
        foreach (ref line; linesOf(macro_))
        {
            Who who;
            string title;
            if (line.does != Does.cast_ || !line.choose(now, who, title))
                continue;
            const unit = &play.world.unit(play.own);
            if (const spell = play.presentation.models.named(play.world.rules, unit.class_, title))
            {
                at = unitOf(who);
                return spell;
            }
        }
        return SpellId.init;
    }

    string pictureOf(const Macro macro_)
    {
        UnitId at;
        return play.presentation.models.pictureOf(macro_.icon ? macro_.icon : abilityOf(macro_, at));
    }

    /// View makes the picture of the fight for these abilities, each with its own target. The macros around them are added here.
    ScreenView screen(scope ScreenView delegate(const ref SpellId[barPlaces] abilities, const UnitId[] targets) view)
    {
        const class_ = play.world.unit(play.own).class_;
        SpellId[barPlaces] abilities;
        UnitId[barPlaces] targets = play.targeting.target;
        foreach (i, place; play.bar)
            abilities[i] = place.macro_ ? abilityOf(play.macros.at(class_, place.macro_), targets[i]) : place.spell;
        auto screen = view(abilities, targets);
        foreach (i, place; play.bar)
            if (place.macro_)
            {
                const macro_ = play.macros.at(class_, place.macro_);
                auto slot = &screen.slots[i];
                slot.there = true;
                slot.usable |= !abilities[i];
                slot.name = macro_.name;
                slot.picture = pictureOf(macro_);
            }
        if (play.presentation.hud.macros.isOpen)
            foreach (number; 1 .. Macros.all + 1)
            {
                const macro_ = play.macros.at(class_, number);
                screen.macros ~= macro_.name.length ? MacroView(macro_.name, pictureOf(macro_)) : MacroView.init;
            }
        return screen;
    }

    /// One for everybody may name what another class has.
    Trouble check(string title, bool everybody)
    {
        auto trouble = Trouble.ability;
        const unit = &play.world.unit(play.own);
        foreach (ref row; play.world.rules.tables.classes)
            if (everybody || row.id == unit.class_)
                if (const spell = play.presentation.models.named(play.world.rules, row.id, title))
                    if (!play.world.rules.isPassive(spell))
                    {
                        if (play.world.rules.directionalSpell(row.id, unit.level) != spell)
                            return Trouble.none;
                        trouble = Trouble.ownKey;
                    }
        return trouble;
    }
}

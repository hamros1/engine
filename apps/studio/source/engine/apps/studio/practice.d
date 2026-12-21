/// One Studio partner operating its own controls. It cannot see the human's commands.
module engine.apps.studio.practice;

import engine.core.math : Vec3;
import engine.core.random : Random;
import engine.core.table : Key, Numbered, Ref, Table;
import engine.core.time : Ticks;
import engine.game.cast_ : whyNot;
import engine.game.control : Button, MoveInput, moveOf;
import engine.game.defs : ClassDef, ClassId, SpellDef, SpellId;
import engine.game.events : CastFailure;
import engine.game.rules : Rules;
import engine.game.space : canSee, inMeleeReach, isClear, mayAttack;
import engine.game.step : Command, StopCasting, UseSpell;
import engine.game.unit : Cast, UnitId;
import engine.game.world : World;
import std.math : atan2;

@Table("practice") struct PracticeDef
{
    @Key @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    @Ref!SpellDef SpellId cast_;
    @Ref!SpellDef SpellId reply;
    ubyte feintPercent;
    ubyte cancelFromPercent;
    ubyte cancelToPercent;

    void check(const Rules rules) const
    {
        import std.algorithm : any;
        import std.conv : text;
        import std.exception : enforce;

        const name = text("practice row ", id);
        enforce(feintPercent <= 100 && cancelFromPercent > 0 && cancelFromPercent <= cancelToPercent &&
            cancelToPercent < 100, name ~ " needs a chance and an interval inside the cast");
        foreach (spell; [cast_, reply])
            enforce(rules.tables.classSpells.any!(row => row.class_ == class_ && row.spell == spell)
                && rules.isHarmful(spell) && rules.needsTarget(spell) && !rules.isPassive(spell),
                name ~ " needs two attacks the partner knows");
        enforce(rules.spell(cast_).castMs && !rules.spell(reply).castMs,
            name ~ " needs a wind-up and an instant reply");
    }
}

final class Practice
{
    private PracticeDef row;
    private Random random;
    private uint request, attempt;
    private Ticks cancelAt;
    private bool replyDue;
    private Command[2] commands; // steering and at most one press

    this(PracticeDef row, const Rules rules, Random random)
    {
        row.check(rules);
        this.row = row;
        this.random = random;
    }

    /// Whether its row still fits the rules.
    void check(const Rules rules) const
    {
        row.check(rules);
    }

    /// Keep the random stream across rematches, never an old plan.
    void reset()
    {
        request = attempt = 0;
        cancelAt = Ticks.init;
        replyDue = false;
    }

    /// Choose once, only on seeing our own actual bar. Count progress after any pushback.
    private bool cancel(const ref Cast active, Ticks left)
    {
        if (attempt != active.request)
        {
            attempt = active.request;
            cancelAt = Ticks.init;
            const low = (active.length.count * row.cancelFromPercent + 99) / 100;
            const high = active.length.count * row.cancelToPercent / 100;
            if (low <= high && random.percent(row.feintPercent))
                cancelAt = Ticks(random.between(cast(int) low, cast(int) high));
        }
        // Commands are for the next step, before cast completion.
        return cancelAt.count && active.length.count - left.count + 1 >= cancelAt.count;
    }

    Command[] think(const World world, UnitId self, UnitId enemy, bool fights)
    {
        const unit = world.unit(self);
        if (!unit.alive)
            return null;
        const target = world.unit(enemy);
        const visible = fights && mayAttack(unit, target) && canSee(world, unit, target);
        const to = visible ? target.body_.position - unit.body_.position : Vec3.init;
        const facing = to.x || to.y ? cast(float) atan2(to.y, to.x) : unit.body_.facing;
        MoveInput movement = {facing: facing};
        size_t count = 1;
        void press(T)(T action)
        {
            commands[count++] = Command(self, typeof(Command.action)(action));
        }

        if (unit.isCasting)
        {
            const active = unit.cast_;
            if (active.request == request && active.request && active.spell == row.cast_ &&
                (!visible || cancel(active, active.ends - world.now)))
            {
                press(StopCasting(active.request));
                replyDue = visible;
            }
        }
        else if (!visible)
        {
            replyDue = false;
        }
        else
        {
            const close = inMeleeReach(world, unit, target) && isClear(world, unit, target);
            const reason = whyNot(world, unit, row.cast_, enemy, false);
            const waiting = reason == CastFailure.cooldown || reason == CastFailure.globalCooldown ||
                reason == CastFailure.lockedOut || reason == CastFailure.notEnoughPower;
            const reply = (replyDue || waiting) &&
                whyNot(world, unit, row.reply, enemy, false) == CastFailure.none;
            replyDue = false;
            if (reply || waiting)
            {
                movement.buttons.add(Button.back);
                if (reply)
                    press(UseSpell(row.reply, enemy, ++request));
            }
            else
            {
                if (!close)
                    movement.buttons.add(Button.forward);
                else if (reason == CastFailure.none)
                    press(UseSpell(row.cast_, enemy, ++request));
            }
        }
        commands[0] = Command(self, typeof(Command.action)(moveOf(movement)));
        return commands[0 .. count];
    }
}

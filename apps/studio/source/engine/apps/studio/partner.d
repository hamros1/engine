/// The local opponent. Without a practice row it walks up and tries a random legal attack.
module engine.apps.studio.partner;

import engine.apps.studio.practice : Practice;
import engine.core.math : length, Vec3;
import engine.core.random : Random;
import engine.game.cast_ : whyNot;
import engine.game.defs : SpellFlag, SpellId;
import engine.game.events : CastFailure;
import engine.game.space : canSee, distance, inMeleeReach, isClear;
import engine.game.step : Command, Move, StartAttack, StopAttack, UseSpell;
import engine.game.unit : UnitId;
import engine.game.world : World;
import std.math : atan2;

struct Partner
{
    bool fights;                        /// otherwise it only stands there
    Practice practice;
    private Random random = Random(7);

    /// What it does in this step.
    Command[] think(const World world, UnitId self, UnitId enemy)
    {
        if (practice)
            return practice.think(world, self, enemy, fights);
        const unit = world.unit(self), other = world.unit(enemy);
        if (!unit.alive)
            return null;
        Command give(T)(T action)
        {
            return Command(self, typeof(Command.action)(action));
        }
        if (!fights || !other.alive || !canSee(world, unit, other))
            return [give(Move(Vec3.init, unit.body_.facing)), give(StopAttack())];
        const to = other.body_.position - unit.body_.position;
        const facing = cast(float) atan2(to.y, to.x);

        SpellId[] possible;
        float reach = 0;                // of its farthest harmful spell
        foreach (ref row; world.rules.tables.classSpells)
        {
            if (row.class_ != unit.class_ || world.rules.isPassive(row.spell) || !world.rules.isHarmful(row.spell)
                || world.rules.displacement(row.spell))      // it walks up by itself
                continue;
            const spell = world.rules.spell(row.spell);
            if (!spell.flags.has(SpellFlag.meleeRange) && spell.range > reach)
                reach = spell.range;
            if (whyNot(world, unit, row.spell, enemy, false) == CastFailure.none)
                possible ~= row.spell;
        }
        const near = isClear(world, unit, other)
            && (reach > 0 ? distance(unit, other) < reach - 5 : inMeleeReach(world, unit, other) && distance(unit, other) < 3);
        auto commands = [give(Move(near || unit.isCasting ? Vec3.init : to, facing)), give(StartAttack(enemy))];
        if (possible.length && near && random.below(60) == 0)       // about once a second, as somebody slow would
            commands ~= give(UseSpell(possible[random.below(cast(uint) possible.length)], enemy));
        return commands;
    }
}

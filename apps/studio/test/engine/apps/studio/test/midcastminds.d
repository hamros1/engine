/// The computer's caster leaps away in the middle of its cast, and not once its line lies.
module engine.apps.studio.test.midcastminds;

import engine.apps.studio.test.livingweapon : duel, order, use;
import engine.apps.studio.test.practice : drill;
import engine.core.math : Vec3;
import engine.core.time : Ticks;
import engine.game.defs;
import engine.game.events;
import engine.game.step;
import engine.game.unit;
import engine.game.world : World;
import std.conv : text;
import std.sumtype : match;

private enum melee = ClassId(3), caster = ClassId(4);
private enum player = UnitId(1), other = UnitId(2);
private enum lunge = SpellId(69), core = SpellId(72);

unittest // Somebody comes close 10 steps after the beginning of Beam. It has 18 steps to see that
{
    foreach (spell; [SpellId(59), core])
    {
        auto world = duel(melee, 1, caster);
        auto self = &world.unit(other);
        world.unit(player).body_.position.x = -15;
        auto partner = drill(world, 3);
        foreach (_; 0 .. 30)                                // it looks around first
        {
            partner.think(world, other, player);
            step(world, null);
        }
        self.powers[Power.strain].parts = 100 * powerUnit;
        step(world, [order(other, UseSpell(spell, player, 1))]);
        assert(self.cast_.spell == spell);
        const late = spell == core ? 130 : 10;              // the line lies from the 128th step on
        int leaped;
        foreach (n; 0 .. late + 40)
        {
            world.unit(player).body_.position = n < late ? Vec3(-15, -3, 0) : self.body_.position - Vec3(3, 0, 0);
            const orders = partner.think(world, other, player);
            if (self.cast_.spell != spell)
                break;
            foreach (ref event; step(world, n < late ? null : orders))      // until then it only looks on
                event.match!((const CastLaunched done) { if (done.spell == lunge && self.isCasting) leaped = n; }, (const _) {});
        }
        assert(spell == core ? !leaped : leaped >= 10 && leaped <= 10 + 24, text(spell, " ", leaped));
    }
}

unittest // Chased from behind it springs without turning round first: in the step in which it presses, its back is still to the enemy
{
    auto world = duel(melee, 1, caster);
    auto self = &world.unit(other);
    self.body_.position = Vec3(0, -3, 0);
    world.unit(player).body_.position = Vec3(-15, -3, 0);
    auto partner = drill(world, 3);
    foreach (spell; [60, 61, 62, 70, 89, 290])       // whatever else it would do first
        self.cooldowns ~= Cooldown(SpellId(spell), world.now + Ticks(6000));
    bool leaped;
    foreach (n; 0 .. 60)
    {
        world.unit(player).body_.position = Vec3(-3, -3, 0);
        self.body_.position = Vec3(0, -3, 0);
        self.body_.facing = 0;
        const orders = partner.think(world, other, player);
        foreach (ref event; step(world, orders))
            event.match!((const CastLaunched done) { leaped |= done.spell == lunge; }, (const _) {});
        if (leaped)
            break;
    }
    assert(leaped && self.body_.position.x > 0.98f);
}

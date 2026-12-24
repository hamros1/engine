/// Where a computer goes when there is a place to hold: to it, and back to it. Without such a place it changes nothing. All of it is ours.
module engine.game.pointways;

import engine.core.math : length, Vec3;
import engine.game.control : moveOf;
import engine.game.holding : objectiveOf;
import engine.game.practiceways : towards;
import engine.game.rounds : isBreak;
import engine.game.space : canSee, distance, mayAttack;
import engine.game.step : Command, Move;
import engine.game.unit : Unit;
import engine.game.world : World;
import std.algorithm : any;
import std.sumtype : match;

/// Yards. Near is an enemy whom it fights on the way there, and beyond far from the place it goes back whoever is near.
private enum float near = 15, far = 25;

/// It fights as anywhere else, walks to the place, or fights from where it stands on it.
package enum Errand : ubyte { fight, go, stay }

package Errand errandOf(const World world, const ref Unit unit)
{
    const row = objectiveOf(world);
    if (!row || !unit.alive || isBreak(world))
        return Errand.fight;
    const away = length(unit.body_.position - world.holding.at);
    if (away <= far && world.units.any!((ref const other) => mayAttack(unit, other) && canSee(world, unit, other) && distance(unit, other) <= near))
        return Errand.fight;
    return away > row.radius / 2 ? Errand.go : Errand.stay;     // half of it, so that not everybody stands on the edge
}

/// One step on the way there.
package Command[] goThere(const World world, const ref Unit unit, ref int turn)
{
    return [Command(unit.id, typeof(Command.action)(moveOf(towards(world, unit.body_.position, world.holding.at, turn))))];
}

/// The same commands without a step.
package Command[] standing(Command[] commands)
{
    foreach (ref command; commands)
        command.action.match!((ref Move move) { move.direction = Vec3.init; }, (ref _) {});
    return commands;
}

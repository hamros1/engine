/// Rounds of a match, ours: the break before each one, and who has won how many.
module engine.game.rounds;

import engine.core.math : Vec3;
import engine.core.time : fromMs, Tick, Ticks;
import engine.game.cast_ : stopCast;
import engine.game.defs;
import engine.game.presence : bringBack;
import engine.game.space : move;
import engine.game.unit : Cast, Unit, WaitingStop;
import engine.game.world : World;
import std.algorithm : any;

@safe:

struct Rounds
{
    ubyte number;           /// which one, from 1. None before the first step, or if the match has none
    Tick begins;            /// the last step before it. Everything that counts from the beginning of a round counts from here
    ubyte[] won;            /// by side
}

/// The row of what is played here.
MatchModeDef modeOf(const World world)
{
    foreach (ref row; world.rules.tables.matchModes)
        if (row.id == world.mode)
            return row;
    return MatchModeDef.init;
}

/// A fight against a creature is no contest between players, and has its own end.
bool hasCreature(const World world)
{
    foreach (ref unit; world.units)
        if (isCreature(world, unit))
            return true;
    return false;
}

/// Only the computer plays its class. Whoever fills the place of a person is none.
bool isCreature(const World world, const ref Unit unit)
{
    foreach (ref row; world.rules.tables.creatures)
        if (row.class_ == unit.class_)
            return true;
    return false;
}

/// Is this match won by rounds? Before the first step the rows say so, and then what was begun.
bool hasRounds(const World world)
{
    return world.rounds.number || !world.now.number && modeOf(world).roundsToWin && !hasCreature(world);
}

/// Nobody moves, acts or is hurt.
bool isBreak(const World world)
{
    return world.rounds.number && world.now <= world.rounds.begins;
}

/// After a round, before anybody is brought back: whoever fell lies there.
bool isPause(const World world)
{
    return isBreak(world) && world.now <= breakBegan(world);
}

/// Who has won more rounds than any other side. Nobody if two have as many.
ubyte[] leader(const World world)
{
    ubyte[] first;
    uint most = 1;
    foreach (i, won; world.rounds.won)
        if (won > most || won == most && !first.length)
        {
            most = won;
            first = [cast(ubyte) i];
        }
        else if (won == most)
            first ~= cast(ubyte) i;
    return first.length == 1 ? first : null;
}

/// Has this step brought everybody back to where they began?
bool isBroughtBack(const World world)
{
    const began = breakBegan(world);
    return isBreak(world) && began.number && world.now == began + Ticks(1);
}

/// When the first round began to be fought. What opens during a match counts from here.
Tick matchBegan(const World world)
{
    return hasRounds(world) ? Tick.init + fromMs(modeOf(world).breakMs) : Tick.init;
}

private Tick breakBegan(const World world)
{
    return world.rounds.begins - fromMs(modeOf(world).breakMs);
}

/// First in every step. Says whether it belongs to a break.
package bool updateBreak(World world)
{
    if (!world.rounds.number)
    {
        if (world.now != Tick(1) || !modeOf(world).roundsToWin || hasCreature(world))
            return false;
        world.rounds = Rounds(1, Tick.init + fromMs(modeOf(world).breakMs));
    }
    if (isBroughtBack(world))
    {
        bringBack(world);
        world.holding.clear();
        world.waves = null;
    }
    if (isPause(world))
        foreach (ref unit; world.units)
            if (!unit.gone)
            {
                unit.travelStarts = null;
                unit.body_.direction = Vec3.init;
                unit.forgetJump();
                move(world, unit);              // whoever was in the air comes down
            }
    return isBreak(world);
}

/// This side has won a round. Says whether that is the match.
package bool winRound(World world, ubyte side)
{
    if (world.rounds.won.length <= side)
        world.rounds.won.length = side + 1;
    if (++world.rounds.won[side] >= modeOf(world).roundsToWin)
        return true;
    world.rounds.number++;
    return false;
}

/// The next round, or the same one again if nobody has won it. Where somebody has fallen the pause comes first. Whoever won because all others left
/// does not wait for it, unless the mode always pauses.
package void beginBreak(World world, bool pauses = false)
{
    const mode = modeOf(world), fell = world.units.any!((ref const unit) => !unit.gone && !unit.alive);
    world.rounds.begins = world.now + fromMs(mode.breakMs) + fromMs(fell || pauses ? mode.pauseMs : 0);
    foreach (ref unit; world.units)
    {
        if (unit.isCasting)
            stopCast(world, unit, unit.id);
        unit.queued = Cast.init;
        unit.waitingStop = WaitingStop.init;
    }
}

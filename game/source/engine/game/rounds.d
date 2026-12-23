/// Rounds of a match, ours: the break before each one, what is on offer in it, and who has won how many.
module engine.game.rounds;

import engine.core.random : Random;
import engine.core.time : fromMs, Tick, Ticks;
import engine.game.defs;
import engine.game.presence : bringBack;
import engine.game.talents : isFor;
import engine.game.unit : Unit;
import engine.game.world : World;
import std.algorithm : canFind, filter;
import std.array : array;

@safe:

struct Rounds
{
    ubyte number;           /// which one, from 1. None before the first step, or if the match has none
    Tick begins;            /// the last step before it. Everything that counts from the beginning of a round counts from here
    ubyte[] won;            /// by side
    package ubyte dealt;    /// the last one that there was an offer for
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

/// Nobody moves, acts or is hurt, but everybody can choose.
bool isBreak(const World world)
{
    return world.rounds.number && world.now <= world.rounds.begins;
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

/// Is this row chosen anew before each round, out of what is dealt?
bool isDealt(const World world, const ref TalentRowDef row)
{
    return row.moment == ChoiceMoment.eachRound && hasRounds(world);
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
    if (world.now == breakBegan(world) + Ticks(1))
    {
        if (isBroughtBack(world))
            bringBack(world);
        deal(world);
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

/// The next round, or the same one again if nobody has won it.
package void beginBreak(World world)
{
    world.rounds.begins = world.now + fromMs(modeOf(world).breakMs);
    foreach (ref unit; world.units)
        unit.offered = null;
}

/// One order of the cards for everybody, and each gets the first of them that they may take. So all see the same, but for what somebody has already.
/// The dice are for this alone: no hit changes because of an offer. For a round that is played again everybody has chosen already.
private void deal(World world)
{
    if (world.rounds.dealt == world.rounds.number)
        return;
    world.rounds.dealt = world.rounds.number;
    foreach (ref row; world.rules.tables.talentRows)
    {
        if (!isDealt(world, row))
            continue;
        TalentId[] cards;
        foreach (ref talent; world.rules.tables.talents)
            if (talent.row == row.id)
                cards ~= talent.id;
        foreach_reverse (i; 1 .. cards.length)
        {
            const other = world.dealer.below(cast(uint) i + 1), card = cards[i];
            cards[i] = cards[other];
            cards[other] = card;
        }
        foreach (ref unit; world.units)
        {
            auto free = cards.filter!(id => isFor(world.rules.talent(id), unit.class_) && !unit.talents.canFind(id)).array;
            unit.offered ~= free[0 .. $ < row.offers ? $ : row.offers];
        }
    }
}

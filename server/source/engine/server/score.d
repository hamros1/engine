/// How the match stands, for everybody the same.
module engine.server.score;

import engine.game.events : GameEvent, MatchEnded, UnitDied;
import engine.game.rounds : isBreak, isPause;
import engine.game.world : World;
import engine.protocol : MatchState;
import engine.server.results : phaseOf, secondsLeft;
import engine.server.translate : fitting, msUntil;
import std.sumtype : match;

package struct Score
{
    enum ubyte nobody = 255;

    private ushort[] deaths;                /// by side
    ubyte winner = nobody;                  /// the only side that won

@safe:

    /// Somebody of this side takes part.
    void enlist(ubyte side)
    {
        if (deaths.length <= side)
            deaths.length = side + 1;
    }

    /// Remember deaths and the winner. Return whether the match state changed.
    bool record(const World world, const GameEvent[] events)
    {
        bool changed;
        foreach (ref event; events)
            event.match!(
                (const UnitDied died) {
                    deaths[world.unit(died.unit).side]++;
                    changed = true;
                },
                (const MatchEnded ended) {
                    winner = ended.draw ? nobody : ended.winner;
                    changed = true;
                },
                (const _) {},
            );
        return changed;
    }

    MatchState state(const World world) const
    {
        const rounds = &world.rounds;
        return MatchState(cast(uint) world.now.number, phaseOf(world), secondsLeft(world), winner, deaths.dup,
            isBreak(world) && !isPause(world) ? fitting!ushort(msUntil(rounds.begins, world.now)) : ushort(0), rounds.number, rounds.won.dup, cast(uint) rounds.begins.number);
    }
}

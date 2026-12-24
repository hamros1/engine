/// The records of what is played, and how it ends.
module engine.game.matchdefs;

import engine.core.table : Key, Numbered, Ref, Table;
import engine.game.defs : ModeId, SpellDef, SpellId;

/// What ends a match. LastSide: only one side has a living unit. Goals: every side that has goals has come to an end with them, whoever lives.
enum MatchEnd : ubyte { lastSide, goals }

@Table("match_modes") struct MatchModeDef
{
    @Key ModeId id;
    uint limitMs;       /// then whoever has won most rounds wins, or nobody, and goals that are open are lost
    MatchEnd ends;
    ubyte roundsToWin;  /// ours: whoever wins so many first wins the match. 0: it is one fight, without a break before it
    uint breakMs;       /// before each round, also the first
    uint pauseMs;       /// ours: after a round in which somebody fell, before the next break begins
    bool yields;        /// nobody dies: whoever would fall stays at 1 health and is out
}

/// Ours, after WoW's Dampening: after this time everybody gets the aura again and again, so that healing cannot make a match endless.
@Table("dampening") struct DampeningDef
{
    @Key @Numbered uint id;
    @Ref!MatchModeDef ModeId mode;
    @Ref!SpellDef SpellId spell;
    uint afterMs, everyMs;
}

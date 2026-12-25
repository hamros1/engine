/// The records of what is played, and how it ends.
module engine.game.matchdefs;

import engine.core.table : Key, MaxLength, Numbered, Ref, Table;
import engine.game.defs : ModeId, SpellDef, SpellId;

/// What ends a match. LastSide: only one side has a living unit. Goals: every side that has goals has come to an end with them, whoever lives.
/// Hold: whoever has held the place in match_objectives for long enough.
enum MatchEnd : ubyte { lastSide, goals, hold }

@Table("match_modes") struct MatchModeDef
{
    @Key ModeId id;
    uint limitMs;       /// then whoever has won most rounds wins, or nobody, and goals that are open are lost
    MatchEnd ends;
    ubyte roundsToWin;  /// ours: whoever wins so many first wins the match. 0: it is one fight, without a break before it
    uint breakMs;       /// before each round, also the first
    uint pauseMs;       /// ours: after a round in which somebody fell, before the next break begins
    uint waveMs;        /// ours: so long after the first of a side has fallen, everybody of that group comes back. 0: whoever falls stays there
    uint joinMs;        /// ours: whoever of them falls within this time after the first belongs to the group
    bool yields;        /// nobody dies: whoever would fall stays at 1 health and is out
}

/// Ours, after WoW's capture points: a place that a side takes by having more people there than any other.
@Table("match_objectives") struct MatchObjectiveDef
{
    @Key @Numbered uint id;
    @Ref!MatchModeDef ModeId mode;
    @MaxLength(32) string place;    /// the marker of the map in its middle
    float radius = 0;               /// yards. Whoever lives, does not hide and is so near counts
    uint takeMs;                    /// from nobody's to a side's with one more than any other
    uint fastMs;                    /// the same with mostMore or above, and evenly between them
    ubyte mostMore = 1;
    uint holdMs;                    /// held for so long in all, it wins the round
}

/// Ours, after WoW's Dampening: after this time everybody gets the aura again and again, so that healing cannot make a match endless.
@Table("dampening") struct DampeningDef
{
    @Key @Numbered uint id;
    @Ref!MatchModeDef ModeId mode;
    @Ref!SpellDef SpellId spell;
    uint afterMs, everyMs;
}

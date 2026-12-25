/// How well a player knows a class: experience and levels. Only one's own, and never anything that a fight could use. PLANS.md, section 70.
module engine.protocol.levels;

import engine.core.table : MaxLength;
import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, State, ToClient;
import std.meta : AliasSeq;

/// Where somebody is on the way through the levels.
struct LevelRow
{
    ubyte level;
    uint into, needed;                  /// of this level. Needed is 0 at the highest
}

/// The player's own, of the class that they play now: when they come into the world, and whenever it changes.
@ToClient(Opcode.progress) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct Progress
{
    uint class_;
    LevelRow now;
    uint rested;                        /// so much more they get, since they have been away
}

/// Why something was added.
enum More : ubyte { second = 1, rested = 2, rival = 3, helping = 4 }

/// Why it was less than usual.
enum Lessened : ubyte { none, stoodStill, samePeople, sameMission }

struct MoreRow
{
    More why;
    uint experience;
}

/// Something is over for this player, and what it gave is saved. Not sent if it gave nothing and there is nothing to say about it.
@ToClient(Opcode.experienceGained) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct ExperienceGained
{
    uint class_;
    bool isWon;
    uint experience;                    /// before anything was added
    Lessened less;
    @MaxLength(4) MoreRow[] more;
    LevelRow before, now;
}

alias LevelMessages = AliasSeq!(Progress, ExperienceGained);

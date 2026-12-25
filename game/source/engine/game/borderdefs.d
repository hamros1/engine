/// The records of a fight that nobody dies of, and of how far one may go from its middle.
module engine.game.borderdefs;

import engine.core.table : Key, Numbered, Ref, Table;
import engine.game.matchdefs : MatchModeDef;
import engine.game.defs : ModeId;

/// Why somebody is out who still lives. Beaten and gaveUp kneel.
enum Yielded : ubyte { no, beaten, gaveUp, fled }

/// How far one may go from the middle of a fight. Without a row there is no border.
@Table("match_borders") struct MatchBorderDef
{
    @Key @Numbered uint id;
    @Ref!MatchModeDef ModeId mode;
    float leaveYards = 0;       /// farther away than this one is warned
    float returnYards = 0;      /// and is back inside again within this
    uint awayMs;                /// so long one has to come back. Then one has fled
}

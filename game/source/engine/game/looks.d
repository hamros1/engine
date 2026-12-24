/// What somebody wears, by its number. A picture only: no rule ever asks for it.
module engine.game.looks;

import engine.core.ids : Id;
import engine.core.table : Key, Table;

alias LookId = Id!"look";

/// What it looks like stands in the client's tables.
@Table("looks") struct LookDef
{
    @Key LookId id;
}

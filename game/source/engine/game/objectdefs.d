/// Things of a place that one can use: a board, a sign, a box. How they look is told by the client's rows.
module engine.game.objectdefs;

import engine.core.ids : Id;
import engine.core.table : Key, MaxLength, Optional, Ref, Table;
import engine.game.defs : MapId, SpellDef, SpellId;
import engine.game.mapdata : MapDef;

alias ObjectId = Id!"object";

/// It is at rest or used. With talks it has something to read, and is never used up.
@Table("objects") struct ObjectDef
{
    @Key ObjectId id;
    @Ref!MapDef MapId map;                  /// in every area on it, but not in a match
    @MaxLength(32) string place;            /// a marker of the map
    @MaxLength(32) string name;
    @MaxLength(24) string restThing;        /// what is seen, a thing of `thing_pieces`
    @MaxLength(24) string usedThing;        /// and once it is used. Without one nothing is seen then
    @Optional @Ref!SpellDef SpellId spell;  /// is cast first, by whoever uses it. Without one it is used at once
    uint backMs;                            /// after so long it is at rest again. 0: it stays used
    @MaxLength(60) string notYet;           /// what whoever tries reads while a mission does not ask for it yet
}

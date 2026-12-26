/// What there is to own, by its number. No rule of a fight asks for any of it: clothes are looks.
module engine.game.itemdefs;

import engine.core.ids : Id;
import engine.core.table : Key, MaxLength, Numbered, Optional, Ref, Table;
import engine.game.looks : LookDef, LookId;

alias ItemId = Id!"item";
alias QualityId = Id!"quality";

/// Where one wears it. Bag: it holds others. None: it is only kept.
enum ItemPlace : ubyte { none, head, face, body, hands, waist, legs, feet, back, bag }

/// How alive a piece is and how it was earned. Never how strong it is.
@Table("qualities") struct QualityDef
{
    @Key QualityId id;
    bool oneWearer;                             /// one person at a time has such a piece. Whoever loses it loses its look too
}

@Table("items") struct ItemDef
{
    @Key ItemId id;
    @Ref!QualityDef QualityId quality;
    ItemPlace place;
    ushort most = 1;                            /// on one pile
    ubyte room;                                 /// of a bag: so many places
    @Optional @Ref!LookDef LookId look;         /// how it looks when it is worn. Known for good to whoever has had it
}

/// What everybody gets once.
@Table("first_items") struct FirstItemDef
{
    @Key uint id;
    @Ref!ItemDef ItemId item;
    ushort count = 1;
}

/// How the windows show a kind. The server knows only the title, which nobody may give to a piece of their own.
@Table("item_looks") struct ItemLookDef
{
    @Key @Numbered uint id;
    @Ref!ItemDef ItemId item;
    @MaxLength(40) string title;
    @MaxLength(160) string text;
    @MaxLength(80) string source;               /// where it came from
    @MaxLength(64) string picture;
}

struct ItemTables
{
    QualityDef[] qualities;
    ItemDef[] items;
    FirstItemDef[] firstItems;
    LookDef[] looks;                            /// only because the others name its rows
}

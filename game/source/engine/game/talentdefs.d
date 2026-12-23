/// The records of what a player chooses during a match.
module engine.game.talentdefs;

import engine.core.table : Key, Optional, Ref, Table;
import engine.game.defs : ClassDef, ClassId, SpellDef, SpellId, TalentId, TalentRowId;

/// When one chooses from a row. Once: any time in a match, for good. EachRound: in the break before each round, one more each time. In a match without
/// rounds that is once too.
enum ChoiceMoment : ubyte { once, eachRound }

/// Ours. The rows open one after the other, for everybody at the same time.
@Table("talent_rows") struct TalentRowDef
{
    @Key TalentRowId id;
    uint opensMs;               /// after the match began
    bool beforeFighting;        /// may stay empty, and closes for a unit once that has fought or used an ability
    ubyte offers;               /// so many of its talents are dealt before each round. 0: all can be chosen
    ChoiceMoment moment;
}

/// A spell that a unit has only when its player chose it. One in each row, or one for each round. A passive works at once, and any other gets a button.
@Table("talents") struct TalentDef
{
    @Key TalentId id;
    @Optional @Ref!ClassDef ClassId class_;     /// none: every class can choose it
    @Ref!TalentRowDef TalentRowId row;
    @Ref!SpellDef SpellId spell;
    uint laterMs;               /// this long after the round began laterSpell takes the place of spell. Both are passive
    @Optional @Ref!SpellDef SpellId laterSpell;
}

/// The records of what a player chooses during a match.
module engine.game.talentdefs;

import engine.core.table : Key, MaxLength, Optional, Ref, Table;
import engine.game.defs : ClassDef, ClassId, SpellDef, SpellId, TalentId, TalentRowId;

/// When one chooses from a row. Once: in a match, for good. InCalm: a vow or a technique. It belongs to the character and comes into every match with them, and another one
/// takes its place where there is no match and no fight.
enum ChoiceMoment : ubyte { once, inCalm }

/// Ours. The rows open one after the other, for everybody at the same time.
@Table("talent_rows") struct TalentRowDef
{
    @Key TalentRowId id;
    uint opensMs;               /// after the match began
    ChoiceMoment moment;
}

/// A spell that a unit has only when its player chose it. One in each row. A passive works at once, and any other gets a button.
@Table("talents") struct TalentDef
{
    @Key TalentId id;
    @Optional @Ref!ClassDef ClassId class_;     /// none: every class can choose it
    @Ref!TalentRowDef TalentRowId row;
    @Ref!SpellDef SpellId spell;
    uint laterMs;               /// so long after the round began, or the fight where there are no rounds, laterSpell takes the place of spell. Both are passive
    @Optional @Ref!SpellDef SpellId laterSpell;
    @Ref!TalentDef @Optional @MaxLength(2) TalentId[] beside;   /// ours: only for whoever has chosen one of these, as one leans towards a neighbour of one's nature
}

/// The records of a whole choice: what each button is for its spec, spirits, and the vows that pay for them. Ours. docs/PLANS.md, section 54.
module engine.game.spiritdefs;

import engine.core.table : Key, MaxLength, Numbered, Optional, Ref, Table;
import engine.game.defs : ClassDef, ClassId, ModeId, Moment, SpellDef, SpellId, SpellTagDef, TagId, TalentId, TalentRowId;
import engine.game.matchdefs : MatchModeDef;
import engine.game.talentdefs : TalentDef, TalentRowDef;

/// Ours. What a button is for its spec, such as the main attack. Every form of it is the same.
@Table("class_buttons") struct ClassButtonDef
{
    @Key @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    @Ref!SpellDef SpellId spell;
    @Ref!SpellTagDef TagId tag;
}

/// A row of talents that is chosen as part of a whole choice, and how many a choice holds of it. The row is one that is chosen in calm.
@Table("choice_rows") struct ChoiceRowDef
{
    @Key @Numbered uint id;
    @Ref!TalentRowDef TalentRowId row;
    ubyte most;
}

/// One row, or none where nobody has spirits.
@Table("spirit_rules") struct SpiritRulesDef
{
    @Key uint id;
    ubyte points;
    ubyte borrowed;                         /// so many of that kind at most
    ubyte shown;                            /// so many, the dearest, are told to everybody else
}

/// What tells everybody that it works: the rule that carries it out, any launch that it changes, or one that would not have reached without it.
enum ShownBy : ubyte { itself, launch, reach }

enum SpiritKind : ubyte { attack, defence, control, movement, borrowed }

/// What a talent is as a spirit.
@Table("spirits") struct SpiritDef
{
    @Key @Numbered uint id;
    @Ref!TalentDef TalentId talent;
    SpiritKind kind;
    ubyte cost;
    ShownBy shown;
    @Ref!ClassDef @Optional @MaxLength(16) ClassId[] notFor;    /// borrowed: the specs of the class that it comes from
    @Ref!TalentDef @Optional TalentId notWith;                  /// a technique that does the same already
}

/// A vow that gives points. It is chosen together with the spirits that it pays for.
@Table("vow_terms") struct VowTermsDef
{
    @Key @Numbered uint id;
    @Ref!TalentDef TalentId talent;
    ubyte points;
    bool oneKind;                           /// every spirit is of one kind, and none is borrowed
    bool showsAll;                          /// everybody else is told every spirit
    uint sleepsMs;                          /// so long from the beginning of a round the spirits do nothing. Without rounds from that of the fight
}

/// For which places a choice is kept. Each spec has one for each ground.
enum Ground : ubyte { matches, missions }

/// The ground of a mode. Every other mode, and a place without one, takes the choice for matches.
@Table("open_choices") struct OpenChoicesDef
{
    @Key @Numbered uint id;
    @Ref!MatchModeDef ModeId mode;
    Ground ground;
    bool earned;                            /// only what one has earned
}

/// Two spirits that fit together. At this moment their spell is set off, or without one it is a passive of whoever wears both. Nobody is told of it before it has worked.
@Table("resonances") struct ResonanceDef
{
    @Key @Numbered uint id;
    @Ref!TalentDef TalentId first, second;
    Moment moment;
    @Ref!SpellDef SpellId spell;
}

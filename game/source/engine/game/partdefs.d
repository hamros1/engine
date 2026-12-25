/// The records of which spells a class has, and of what belongs to a button without being one.
module engine.game.partdefs;

import engine.core.table : Key, Numbered, Ref, Table;
import engine.game.defs : ClassDef, ClassId, SpellDef, SpellId;

@Table("class_spells") struct ClassSpellDef
{
    @Key @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    @Ref!SpellDef SpellId spell;
    ubyte level = 1;
}

/// Ours. What a button sets off belongs to the button: what changes how strong that is changes this too.
@Table("button_parts") struct ButtonPartDef
{
    @Key @Numbered uint id;
    @Ref!SpellDef SpellId spell;
    @Ref!SpellDef SpellId button;
}

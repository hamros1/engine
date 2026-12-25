/// The records of units that no player is, and of what a unit learns from the blows it takes.
module engine.game.creaturedefs;

import engine.core.ids : Id;
import engine.core.table : Key, Numbered, Optional, Ref, Table;
import engine.game.defs : ClassDef, ClassId, SpellDef, SpellId;

alias LessonKindId = Id!"lesson kind";

/// Ours. A class that only the computer plays.
@Table("creatures") struct CreatureDef
{
    @Key @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    float reach = 0;            /// it is so many yards wider than a person: everybody reaches it, and it reaches them, from so much further away
}

/// Ours. A kind of attack that can be learnt, such as everything with a blade.
@Table("lesson_kinds") struct LessonKindDef
{
    @Key LessonKindId id;
    @Ref!SpellDef SpellId learnt;       /// the aura of whoever knows it. Its stacks are the teeth of the ring, and it is forgotten when it runs out
    @Optional @Ref!SpellDef SpellId taught;     /// with this it strikes back when its ring has been full for too long, see brim.d
}

/// Ours. Which kind each spell that hurts is of. Without one it teaches nothing, and is never known. One that does not hurt can have a kind, too.
@Table("spell_kinds") struct SpellKindDef
{
    @Key @Numbered uint id;
    @Ref!SpellDef SpellId spell;
    @Optional @Ref!LessonKindDef LessonKindId kind;
}

/// Ours. The aura of this spell makes its unit learn. See lessons.d. Of several that it carries, the last row counts.
@Table("lessons") struct LessonDef
{
    @Key @Numbered uint id;
    @Ref!SpellDef SpellId spell;
    ubyte eachPercent;          /// so much less from what it knows, for each tooth
    ubyte closedPercent;        /// what a great blow does to it while it is not open. Great is whatever counts for more on somebody open
    uint sameMs;                /// one tooth in this time at most
    @Ref!SpellDef SpellId gap;          /// on itself, when another kind breaks its full ring
    @Ref!SpellDef SpellId broken;       /// likewise a stun
    ubyte teeth;                /// with so many its ring is full. 0: with as many as the aura of a kind has stacks
    uint brimMs;                /// when nobody breaks a full ring for so long, it strikes back. 0: never
}

/// Ours. A cast that so many different kinds of attack stop, if they strike whoever casts it before it is over. See kindstops.d.
@Table("spell_stops") struct SpellStopDef
{
    @Key @Numbered uint id;
    @Ref!SpellDef SpellId spell;
    ubyte kinds;
}

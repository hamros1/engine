/// The records of what a spell lays on the ground or does on its way.
module engine.game.zonedefs;

import engine.core.table : Key, MaxLength, Numbered, Optional, Ref, Table;
import engine.game.defs : SpellDef, SpellId, SpellTagDef, TagId, ZoneDefId;

/// Ours. What a spell that carries its caster does on the way. Whoever steers against it stops at once.
@Table("spell_paths") struct SpellPathDef
{
    @Key @Numbered uint id;
    @Ref!SpellDef SpellId spell;
    float width = 0;                    /// yards to each side of the line, from middle to middle
    @Ref!SpellDef SpellId hits;         /// for each enemy passed, once
    @Ref!SpellDef SpellId braked;       /// on the caster who stops early
    @Ref!SpellDef SpellId wall;         /// on the caster whom a wall stops
}

enum ZoneStart : ubyte { beforeLaunch, broken, launched }
/// path: along the way that its spell has carried its owner, a line that is laid down when that ends.
enum ZonePlace : ubyte { caster, target, path }
enum ZoneShape : ubyte { circle, line }

/// Ours. A place on the ground that belongs to a spell. Whose feet are inside, is inside.
@Table("spell_zones") struct SpellZoneDef
{
    @Key @Numbered ZoneDefId id;
    @Ref!SpellDef SpellId spell;
    ZoneStart start;            /// beforeLaunch: during its cast, and gone with it. broken: when its aura is used up
    uint leadMs;                /// beforeLaunch: lies still this long before the cast ends, whatever the target does then
    bool leads;                 /// ours, beforeLaunch: it lies where the target will be then, if it goes on around the caster as it runs now
    ZoneShape shape;
    float radius = 0;           /// of a circle
    float innerRadius = 0;      /// launched: whoever is nearer to its middle than this is not inside
    float length = 0, width = 0;    /// of a line. beforeLaunch: it begins at the caster's feet. launched: its middle is under the target
    ZonePlace place;            /// launched: under whose feet
    ubyte count = 1;            /// broken, touchSpell: so many, evenly around the owner. launched: so many lines, evenly turned
    float turned = 0;           /// ours, launched: a line is turned by so many degrees from the way to its target
    float away = 0;             /// broken, touchSpell: yards from the owner
    bool air;                   /// ours, launched: it lies in the air as well, and reaches whoever floats
    bool hides;                 /// launched: nobody sees or reaches from the inside to the outside, or the other way
    @Optional @Ref!SpellDef SpellId enemySpell;     /// launched: goes off on every enemy inside, at once and then every periodMs
    uint periodMs;
    @Ref!SpellTagDef @Optional @MaxLength(16) TagId[] litBy;    /// launched: its owner's spell with one of these, on somebody inside, uses it up
    @Optional @Ref!SpellDef SpellId litSpell;       /// and sets this off on every enemy inside
    @Optional @Ref!SpellDef SpellId endSpell;       /// launched: goes off on every enemy inside when its time is over
    @Optional @Ref!SpellDef SpellId restSpell;      /// ours, launched: endSpell is only for one of them, the target or whoever is nearest to the middle, and this for all others
    @Optional @Ref!SpellDef SpellId caughtSpell;    /// launched: on its owner, once, if endSpell landed on anybody
    float breaksAt = 0;         /// launched: one blow that takes so many percent of its owner's health ends it. See snapping.d
    float pullSpeed = 0;        /// launched: and those are pulled to its middle, yards a second
    float pushSpeed = 0, pushYards = 0; /// launched: or they are thrown away from its middle, and its owner with them
    @Optional @Ref!SpellDef SpellId crossSpell;     /// launched: goes off on an enemy each time they step over its edge
    @Optional @Ref!SpellDef SpellId useSpell;       /// launched: goes off on an enemy inside each time they use an ability
    float softens = 0;          /// launched: who is inside takes so much less from outside, in percent. Only its own side
    @Optional @Ref!SpellDef SpellId touchSpell;     /// launched: goes off on the first enemy to step in, and the place is gone. Several lie `away` around the owner
    float luck = 0;             /// launched: in percent, how often an ability that its owner uses inside is ready again at once, and free. See zones.d
    @Optional @Ref!SpellDef SpellId luckSpell;      /// on its owner each time that happens
    float crushRadius = 0;      /// launched: an enemy so near to its middle ends it, once restMs are over
    @Optional @Ref!SpellDef SpellId friendSpell;    /// launched: goes off on each of its owner's side inside, at once and then every periodMs
    @Ref!SpellTagDef @Optional @MaxLength(16) TagId[] echoes;   /// launched: whenever its owner uses a spell with one of these
    @Optional @Ref!SpellDef SpellId echoSpell;      /// this goes off from its middle at the same target
    bool steps;                 /// launched: a form of its spell's button steps behind an enemy inside, once restMs are over
    bool onlyStands;            /// ours: it does nothing, and is there to be seen
    float returns = 0;          /// launched: from so many yards the same spell brings its owner back once. Its cooldown waits for that
    bool bound;                 /// launched: gone when its owner is outside, with the aura that its spell gave them
    uint durationMs, restMs;    /// not beforeLaunch: how long it stays, and lies there before anybody can take it
    @Optional @Ref!SpellDef SpellId ownerSpell;     /// broken: the first to step in takes it. Its owner sets this off, an enemy nothing
}

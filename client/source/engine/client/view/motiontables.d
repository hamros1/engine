module engine.client.view.motiontables;

import engine.assets.animation : Bone;
import engine.client.view.motions : Motion, MotionSet;
import engine.core.table : Key, Numbered, Ref, Table;
import engine.game.defs : Hand, SpellId, SpellDef;

/// For a hand without a weapon.
enum uint noWeapon = 255;

@Table("weapon_motions") struct WeaponMotionDef
{
    @Key uint id;
    uint kind;                      /// WoW's number for the kind of weapon, or noWeapon
    Motion main, off, ready, parry;
}

enum AimMarker { none, swing }

/// Idle stands for nothing.
@Table("spell_motions") struct SpellMotionDef
{
    @Key @Numbered uint id;
    @Ref!SpellDef SpellId spell;
    Motion aim, launch, flinch;
    Motion flight;                  /// drawn back for this strike while the spell carries the body
    AimMarker aimMarker;
}

/// What a unit looks like when it moves.
struct Look
{
    const(Bone)[] bones;
    const(MotionSet)* motions;
    uint[Hand.max + 1] weapons = noWeapon;
    bool[Hand.max + 1] holds;       /// anything, also a book
}

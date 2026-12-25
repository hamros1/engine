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

/// Swing: the aim is the strike, still at its swing. End: the clip runs with the wind-up, however long that is, and stands in its last pose.
enum AimMarker { none, swing, end }

/// Idle stands for nothing.
@Table("spell_motions") struct SpellMotionDef
{
    @Key @Numbered uint id;
    @Ref!SpellDef SpellId spell;
    Motion aim, launch, flinch;
    Motion flight;                  /// drawn back for this strike while the spell carries the body
    AimMarker aimMarker;
}

/// How far such a clip is, when so much of the wind-up is over and so many milliseconds are left.
float windShare(float progress, uint left) pure nothrow @nogc @safe
{
    enum float holds = 100;         // the last pose stands for so long, so that it can be read
    if (progress >= 1 || left <= holds)
        return 1;
    const whole = left / (1 - progress);
    return progress * whole / (whole - holds);
}

@safe unittest // Of a second the first 900 ms move and the last 100 stand. Of a cast that a blow made longer, too
{
    import std.math : isClose;
    assert(windShare(0, 1000) == 0 && isClose(windShare(0.45, 550), 0.5, 1e-5) && isClose(windShare(0.9, 100), 1, 1e-5) && windShare(0.95, 50) == 1 && windShare(1, 0) == 1);
    assert(isClose(windShare(0.2, 480), 0.24, 1e-5));       // of 600: 120 of 500
}

/// What a unit looks like when it moves.
struct Look
{
    const(Bone)[] bones;
    const(MotionSet)* motions;
    uint[Hand.max + 1] weapons = noWeapon;
    bool[Hand.max + 1] holds;       /// anything, also a book
}

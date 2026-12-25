/// Inside a realm the whole world has another drawing, and whoever stands in it could be lost among its lines. Under every enemy there lies a pale ring,
/// which is neither danger nor the target. Only a picture, and ours.
module engine.client.view.inrealm;

import engine.client.view.marks : markUnder;
import engine.core.math : length, Vec3, Vec4;
import engine.game.space : canSee;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.scene.frame : AssetId, GroundMark, Realm;

/// Nothing for whom one cannot see, for the dead, and for the target, which has a circle already.
package GroundMark[] ringsInRealms(const World world, UnitId own, UnitId target, const Realm[] realms, AssetId picture, scope Vec3 delegate(UnitId) feet,
    scope float delegate(UnitId) width)
{
    GroundMark[] rings;
    if (!realms.length)
        return rings;
    const viewer = &world.unit(own);
    foreach (ref unit; world.units)
        if (unit.side != viewer.side && unit.id != target && unit.alive && canSee(world, *viewer, unit) && isInside(realms, feet(unit.id)))
            rings ~= markUnder(world.map, feet(unit.id), width(unit.id), Vec4(1, 0.95f, 0.82f, 1), picture);
    return rings;
}

private bool isInside(const Realm[] realms, Vec3 at) pure nothrow @nogc @safe
{
    foreach (ref realm; realms)
        if (length(at - realm.centre) < realm.radius)
            return true;
    return false;
}

@safe unittest // A realm of 5 yards round (10, 0, 0): (13, 3, 0) is 4.24 away and in it, (13, 4.1, 0) 5.08 and not
{
    const Realm[1] realms = [{centre: Vec3(10, 0, 0), radius: 5}];
    assert(isInside(realms, Vec3(13, 3, 0)) && !isInside(realms, Vec3(13, 4.1f, 0)) && !isInside(null, Vec3(10, 0, 0)));
}

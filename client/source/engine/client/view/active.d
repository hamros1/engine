/// What a unit is in the middle of showing: the shapes around it and the cast that it winds up.
module engine.client.view.active;

import engine.client.view.attachments : Points;
import engine.client.view.kits : KitEffectDef, Kind;
import engine.core.math : Vec3;
import engine.core.time : ticksPerSecond;
import engine.game.defs : SpellId;
import engine.game.unit : Body, UnitId;

struct Visual
{
    const(KitEffectDef)* row;
    UnitId owner, other; // the moment chooses which of the two bodies carries the kit
    float age = 0, size = 1, light = 1;
    bool fresh = true;
    Vec3 origin, direction;
    bool placed;
    Vec3[] path, hands;
    uint strike;
    float radius = 0;
    bool aimed;     /// a ray or whip that goes to a place and not to the other body
    Vec3 end;
    const(KitEffectDef)* palette;
    float ground = float.nan;   /// until it is placed: at its owner's feet, if nobody said otherwise
    Points[] body_;     /// one, of an afterimage
}

/// A wire that somebody shoots at nobody goes to where it pulls them. One at a target knows its way.
void aimAhead(Visual[] begun, bool atNobody, const ref Body puller, Vec3 chest)
{
    foreach (ref v; atNobody ? begun : null)
        if (v.row.kind == Kind.ray || v.row.kind == Kind.whip)
        {
            v.aimed = true;
            v.end = chest + puller.travel.velocity * (puller.travel.remaining / ticksPerSecond);
        }
}

struct Aim
{
    SpellId spell;
    uint kit;
    float progress = 0;
    uint left;
    bool struck;
    uint request, strike;
    UnitId target;
}

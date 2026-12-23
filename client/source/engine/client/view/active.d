/// What a unit is in the middle of showing: the shapes around it and the cast that it winds up.
module engine.client.view.active;

import engine.client.view.attachments : Points;
import engine.client.view.kits : KitEffectDef;
import engine.core.math : Vec3;
import engine.game.defs : SpellId;
import engine.game.unit : UnitId;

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
    bool aimed;     /// a ray that goes to a place and not to the other body
    Vec3 end;
    const(KitEffectDef)* palette;
    float ground = float.nan;   /// until it is placed: at its owner's feet, if nobody said otherwise
    Points[] body_;     /// one, of an afterimage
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

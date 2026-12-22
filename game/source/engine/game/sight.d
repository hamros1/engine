/// What keeps units from reaching each other although no wall stands between them. Ours.
module engine.game.sight;

import engine.core.math : Vec3;
import engine.game.defs;
import engine.game.unit : Unit;
import engine.game.world : World;
import engine.game.zones : inside;
import std.algorithm : min;

@safe:

/// Is one of the two places in smoke, and the other not in the same?
bool isSmoked(const World world, Vec3 a, Vec3 b)
{
    foreach (ref zone; world.zones)
    {
        const def = &world.rules.tables.zones[zone.def.value - 1];
        if (def.hides && inside(*def, zone, a) != inside(*def, zone, b))
            return true;
    }
    return false;
}

/// How far a blinded unit reaches. Infinite for everybody else.
float sightOf(const World world, const ref Unit unit)
{
    float far = float.infinity;
    foreach (ref aura; unit.auras)
        foreach (ref effect; aura.effects)
            if (world.rules.effect(effect.def).aura == AuraKind.blind)
                far = min(far, effect.amount);
    return far;
}

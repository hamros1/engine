/// How large a body is, and what an aura makes of it. Only a picture: how far somebody reaches is in creatures.
module engine.client.view.bodies;

import engine.client.view.fighter : Side;
import engine.core.math : Vec3;
import engine.core.table : Key, Numbered, Ref, Table;
import engine.game.defs : SpellDef, SpellId;
import engine.game.unit : Unit;
import engine.game.world : World;
import engine.scene.frame : Fill;
import std.algorithm : min;
import std.math : abs;

/// Another size and another colour while an aura lasts. The last row that fits counts. All ours.
@Table("body_changes") struct BodyChangeDef
{
    @Key @Numbered uint id;
    @Ref!SpellDef SpellId spell;
    float size = 1;
    Vec3 colour;
}

struct BodyChange
{
    SpellId spell;
    float size = 1;
    const(Fill)[] fills;
}

struct Bodies
{
    private enum float growth = 7;      /// shares of what is left, a second
    private float[] sizes;

    /// Somebody else in this place is as large as they are at once.
    void forget()
    {
        sizes = null;
    }

    void advance(const World world, const Side[] sides, float seconds)
    {
        const fresh = sizes.length != sides.length;
        sizes.length = sides.length;
        foreach (i, ref size; sizes)
        {
            const change = changeOf(sides[i], world.units[i]);
            const wanted = change ? change.size : sides[i].fighter.size;
            size = fresh || abs(size - wanted) < 0.001f ? wanted : size + (wanted - size) * min(1, growth * seconds);
        }
    }

    float size(size_t i, const Side[] sides) const
    {
        return i < sizes.length ? sizes[i] : sides[i].fighter.size;
    }
}

/// What a change paints over the body.
const(Fill)[] fillsOf(const ref Side side, const ref Unit unit)
{
    const change = changeOf(side, unit);
    return change ? change.fills : null;
}

/// Null while it is as it was made.
private const(BodyChange)* changeOf(const ref Side side, const ref Unit unit)
{
    foreach_reverse (i, ref change; side.fighter.changes)
        foreach (ref aura; unit.auras)
            if (aura.spell == change.spell)
                return &side.fighter.changes[i];
    return null;
}

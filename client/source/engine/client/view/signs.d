/// What stands behind somebody in the last seconds before a round, because of what they have done: the ring with teeth of whoever taught
/// them, upright behind their head. It is gone
/// when the round begins, so it hides nothing of the fight. Only a picture. All ours.
module engine.client.view.signs;

import engine.client.rings : breakRing, BrokenTooth;
import engine.client.view.moves : Moves;
import engine.client.view.painted : perYard, stand;
import engine.client.view.presentation : Presentation;
import engine.core.math : Vec2, Vec3;
import engine.core.table : Key, MaxLength, Table;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.scene.effects : EffectVertex;
import engine.scene.flat : FlatVertex;
import std.algorithm : clamp, min;
import std.math : ceil, cos, sin;

/// Its number is what the server says of whoever has earned it.
@Table("signs") struct SignDef
{
    @Key uint id;
    @MaxLength(24) string whose;    /// the name of the one it comes from
    ubyte teeth;
    float reach = 0;                /// yards from the middle to the ring
    float height = 0;               /// of the middle, above the feet
    float behind = 0;               /// yards
    uint lastsMs;                   /// before the round begins
}

struct Signs
{
    const(SignDef)[] rows;
    const(uint)[] earned;           /// by the place of each unit: the number of a row, or 0
    float left = 0;                 /// seconds until the round begins, or 0: nothing counts down

    void arrange(const Moves moves)
    {
        const old = earned;
        uint[] now;
        foreach (before; moves.before)
            now ~= before && before.value <= old.length ? old[before.value - 1] : 0;
        earned = now;
    }

    /// From 0 to 1, by how much of its time is left. It opens in the first third and shuts in the last fifth.
    static float openAt(float left, float lasts) pure nothrow @nogc @safe
    {
        if (left <= 0 || left >= lasts)
            return 0;
        const t = clamp(min((lasts - left) / (lasts / 3), left / (lasts / 5)), 0.0f, 1.0f);
        return t * t * (3 - 2 * t);
    }

    /// From: the eye that sees them.
    void draw(ref EffectVertex[] vertices, const World world, const Presentation shown, Vec3 from) const
    {
        foreach (i, number; earned)
            foreach (ref row; rows)
                if (row.id == number && i < world.units.length && world.units[i].alive)
                    if (const open = openAt(left, row.lastsMs / 1000f))
                        ring(vertices, row, shown, shown.feet(world.units[i].id), shown.showings[i].facing, open, from);
    }

    /// The same ring as over whoever learns, whole, with a tooth of every kind. It comes and goes tooth by tooth.
    private static void ring(ref EffectVertex[] vertices, const ref SignDef row, const Presentation shown, Vec3 feet, float facing, float open, Vec3 from)
    {
        const ahead = Vec3(cos(facing), sin(facing), 0);
        BrokenTooth[] teeth;
        foreach (i; 0 .. row.teeth)
        {
            const kind = &shown.looks.kinds[i % $];
            teeth ~= BrokenTooth(kind.shape, shown.looks.colours[kind.colour.value - 1].value, i < ceil(open * row.teeth) ? -1 : 99);
        }
        FlatVertex[] paint;
        breakRing(paint, Vec2(0, 0), row.reach * perYard, teeth, 0, false);
        stand(vertices, paint, feet - ahead * row.behind + Vec3(0, 0, row.height), Vec3(-ahead.y, ahead.x, 0), from);
    }
}

unittest // of three seconds it is whole from the end of the first until 0.6 s are left, and half open on the way after 0.5 and 2.7
{
    import std.math : abs;

    assert(Signs.openAt(3, 3) == 0 && Signs.openAt(0, 3) == 0 && Signs.openAt(4, 3) == 0);
    assert(Signs.openAt(2, 3) == 1 && Signs.openAt(0.6f, 3) == 1);
    assert(abs(Signs.openAt(2.5f, 3) - 0.5f) < 1e-5 && abs(Signs.openAt(0.3f, 3) - 0.5f) < 1e-5);
}

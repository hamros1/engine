/// What stands behind somebody in the last seconds before a round, because of what they have done: a ring with teeth, upright and seen from the front. It is gone
/// when the round begins, so it hides nothing of the fight. Only a picture. All ours.
module engine.client.view.signs;

import engine.client.view.moves : Moves;
import engine.client.view.presentation : Presentation;
import engine.core.math : Vec3, Vec4;
import engine.core.table : Key, Table;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.scene.effects : EffectVertex;
import std.algorithm : clamp, min;
import std.math : cos, PI, sin;

/// Its number is what the server says of whoever has earned it.
@Table("signs") struct SignDef
{
    @Key uint id;
    ubyte teeth;
    float reach = 0;                /// yards from the middle to the outer edge
    float height = 0;               /// of the middle, above the feet
    float behind = 0;               /// yards
    Vec3 colour, edgeColour;        /// 0 to 255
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

    void draw(ref EffectVertex[] vertices, const World world, const Presentation shown) const
    {
        foreach (i, number; earned)
            foreach (ref row; rows)
                if (row.id == number && i < world.units.length && world.units[i].alive)
                    if (const open = openAt(left, row.lastsMs / 1000f))
                        ring(vertices, row, shown.feet(world.units[i].id), shown.showings[i].facing, open);
    }

    private static void ring(ref EffectVertex[] vertices, const ref SignDef row, Vec3 feet, float facing, float open)
    {
        const ahead = Vec3(cos(facing), sin(facing), 0), side = Vec3(-ahead.y, ahead.x, 0), middle = feet - ahead * row.behind + Vec3(0, 0, row.height);
        const light = Vec4(row.colour.x / 255, row.colour.y / 255, row.colour.z / 255, 0.9f), dark = Vec4(row.edgeColour.x / 255, row.edgeColour.y / 255, row.edgeColour.z / 255, 0.95f);
        Vec3 at(float turn, float far) { return middle + (side * cos(turn) + Vec3(0, 0, sin(turn))) * (far * row.reach); }
        void corner(Vec3 a, Vec3 b, Vec3 c, Vec4 colour) { vertices ~= [EffectVertex(a, colour), EffectVertex(b, colour), EffectVertex(c, colour)]; }
        void band(float inner, float outer, Vec4 colour)
        {
            enum parts = 48;
            foreach (i; 0 .. cast(int)(parts * open + 0.5f))        // it is drawn as a hand would, from the top round
            {
                const a = PI / 2 + i * 2 * PI / parts, b = a + 2 * PI / parts;
                corner(at(a, inner), at(a, outer), at(b, inner), colour);
                corner(at(b, inner), at(a, outer), at(b, outer), colour);
            }
        }
        band(0.80f, 1, dark);
        band(0.85f, 0.95f, light);
        foreach (i; 0 .. row.teeth)
        {
            const turn = PI / 2 + (i + 0.5f) * 2 * PI / row.teeth;
            const bites = clamp(open * row.teeth - i, 0.0f, 1.0f), wide = 0.62f * PI / row.teeth;
            corner(at(turn - wide, 0.84f), at(turn + wide, 0.84f), at(turn, 0.84f - 0.42f * bites), dark);
            corner(at(turn - wide * 0.6f, 0.84f), at(turn + wide * 0.6f, 0.84f), at(turn, 0.84f - 0.31f * bites), light);
        }
    }
}

unittest // of three seconds it is whole from the end of the first until 0.6 s are left, and half open on the way after 0.5 and 2.7
{
    import std.math : abs;

    assert(Signs.openAt(3, 3) == 0 && Signs.openAt(0, 3) == 0 && Signs.openAt(4, 3) == 0);
    assert(Signs.openAt(2, 3) == 1 && Signs.openAt(0.6f, 3) == 1);
    assert(abs(Signs.openAt(2.5f, 3) - 0.5f) < 1e-5 && abs(Signs.openAt(0.3f, 3) - 0.5f) < 1e-5);
}

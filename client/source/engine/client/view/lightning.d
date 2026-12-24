/// Lightning as it is drawn and not as it is photographed: a hard dark line round a hard light one, bent sharply, forked, and thinner until it is
/// gone. Each strand is a pure function of its number and of which picture it is in, and every shape and factor here is ours.
module engine.client.view.lightning;

import engine.client.view.drawn : apart, band;
import engine.client.view.kits : KitEffectDef;
import engine.client.view.matter : around, chance, Matter;
import engine.core.math : cross, normalized, Vec3;
import std.math : sqrt;

private enum joints = 7;
private enum up = Vec3(0, 0, 1);

/// Strands from one place to all sides, `far` yards long. Another picture is another `flicker`. What fades becomes thin.
package void lightning(ref Matter m, const ref KitEffectDef row, Vec3 at, float far, float fade, uint flicker)
{
    Strand[] strands;
    foreach (i; 0 .. row.count)
    {
        const seed = flicker * 97 + i;
        const high = 2 * chance(seed, 36) - 1, flat = sqrt(1 - high * high);
        const way = around(6.28f * chance(seed, 37)) * flat + up * high;
        const main = strand(at, way, far * (0.6f + 0.4f * chance(seed, 41)), row.width * fade, seed * 2);
        strands ~= main;
        if (chance(seed, 42) < 0.6f)
        {
            const from = 2 + cast(uint)(chance(seed, 43) * 2.99f);
            const aside = Vec3(chance(seed, 44) - 0.5f, chance(seed, 45) - 0.5f, chance(seed, 46) - 0.5f);
            strands ~= strand(main.at[from], normalized(way + aside * 1.8f, way), far * 0.38f, main.wide[from] * 0.8f, seed * 2 + 1);
        }
    }
    // All the dark first, or a strand would cut through the light of another.
    foreach (ref one; strands)
        ribbon(m, one, 2.3f, m.edge);
    foreach (ref one; strands)
        ribbon(m, one, 1, m.core);
}

private struct Strand
{
    Vec3[joints + 1] at;
    float[joints + 1] wide;             /// yards
}

/// Bent to one side and then to the other, now thick and now thin like a line from a brush. Its end is a point.
private Strand strand(Vec3 from, Vec3 way, float far, float wide, uint seed)
{
    Strand one;
    const side = normalized(cross(way, around(6.28f * chance(seed, 47)) + up * 0.3f), around(0)), other = cross(way, side);
    foreach (j; 0 .. joints + 1)
    {
        const n = seed * (joints + 1) + j;
        const along = far * (j + (j && j < joints ? 0.8f * (chance(n, 38) - 0.5f) : 0)) / joints;
        const bend = j ? far * (0.03f + 0.07f * chance(n, 39)) * (j % 2 ? 1 : -1) : 0;
        one.at[j] = from + way * along + side * bend + other * (j ? far * 0.1f * (chance(n, 40) - 0.5f) : 0);
        one.wide[j] = j < joints ? wide * (1 - 0.6f * j / joints) * (j ? 0.55f + 0.9f * chance(n, 48) : 1) : 0;
    }
    return one;
}

private void ribbon(ref Matter m, const ref Strand one, float wider, Vec3 colour)
{
    Vec3[2][joints + 1] sides;
    foreach (j, at; one.at)
    {
        const along = one.at[j < joints ? j + 1 : j] - one.at[j ? j - 1 : j];
        const out_ = normalized(cross(along, m.camera.position - at), m.camera.right) * (one.wide[j] * wider * apart(m, at) / 2);
        sides[j] = [at + out_, at - out_];
    }
    foreach (j; 0 .. joints)
        band(m, sides[j][0], sides[j][1], sides[j + 1][0], sides[j + 1][1], colour);
}

unittest // it goes from its place to its length, always forward, and ends in a point
{
    const one = strand(Vec3(1, 2, 3), up, 5, 0.1f, 7);
    assert(one.at[0] == Vec3(1, 2, 3) && one.wide[0] == 0.1f && one.wide[joints] == 0);
    assert(one.at[joints].z == 8);
    foreach (j; 1 .. joints)
        assert(one.at[j].z > one.at[j - 1].z && one.wide[j] > 0);
}

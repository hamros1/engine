/// Where the cracks in broken ground go. The shapes are ours.
module engine.client.view.cracks;

import engine.client.view.matter : around, chance;
import engine.core.math : dot, Vec3;
import std.math : PI;

package enum joints = 5;                    /// of one crack

/// Which way one crack goes at each of its joints, and what lies beside that.
package struct Crack
{
    Vec3[joints] ahead, aside;
}

/// So many cracks round a place are the same wherever it breaks, so each number of them is worked out once.
package const(Crack)[] cracksOf(uint count)
{
    static Crack[][uint] known;
    if (const all = count in known)
        return *all;
    auto all = new Crack[count];
    foreach (i, ref one; all)
    {
        const n = cast(uint) i;
        float angle = 2 * float(PI) * (n + 0.7f * chance(n, 28)) / count;
        foreach (j; 0 .. joints)
        {
            angle += 0.9f * (chance(n * joints + j, 30) - 0.5f);
            one.ahead[j] = around(angle);
            one.aside[j] = around(angle + float(PI) / 2);
        }
    }
    return known[count] = all;
}

unittest // The same each time. The first of two begins less than 0.7 of half a turn on, bent by 0.45 at most, and what lies beside it stands at a right angle
{
    const two = cracksOf(2);
    assert(two.length == 2 && cracksOf(2) is two && cracksOf(3).length == 3);
    foreach (ref one; two)
        foreach (j; 0 .. joints)
            assert(dot(one.ahead[j], one.aside[j]) < 1e-5f && dot(one.ahead[j], one.aside[j]) > -1e-5f);
    assert(two[0].ahead[0].x > -0.95f);
}

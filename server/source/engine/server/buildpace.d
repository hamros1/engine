/// How fast somebody may build.
module engine.server.buildpace;

import std.algorithm : min;

package struct BuildPace
{
    /// How much somebody may still do at once. Below 0 they have to wait.
    private static struct Allowance
    {
        double left = 0, at = 0;
    }

    /// A change in which much that is solid comes or goes counts as several: as one more for each of these triangles, counted by cell. A wall is about 50, and 200
    /// ordinary things are about 15,000. Ours
    private enum ulong workOfOne = 25_000;

    private Allowance[ulong] allowances;        /// by account

@safe:

    /// So many changes in a second, a group as one. One more is counted if it is in time.
    bool isInTime(ulong account, uint most, double now)
    {
        auto one = &allowances.require(account, Allowance(most, now));
        one.left = min(most, one.left + (now - one.at) * most);
        one.at = now;
        if (one.left < 1 - 1e-6)
            return false;
        one.left -= 1;
        return true;
    }

    /// The last change has cost this, whether it was done or refused.
    void charge(ulong account, ulong work)
    {
        allowances[account].left -= work / workOfOne;
    }

    void forget(ulong account)
    {
        allowances.remove(account);
    }
}

@safe unittest // 2 a second: two at once, the third half a second later. After one of 100,000 triangles one waits 2 and a half seconds instead
{
    BuildPace pace;
    assert(pace.isInTime(1, 2, 0) && pace.isInTime(1, 2, 0) && !pace.isInTime(1, 2, 0.4) && pace.isInTime(1, 2, 0.5) && pace.isInTime(2, 2, 0.5));
    pace.charge(1, 24_999);
    assert(!pace.isInTime(1, 2, 0.9) && pace.isInTime(1, 2, 1));
    pace.charge(1, 100_000);
    assert(!pace.isInTime(1, 2, 3.4) && pace.isInTime(1, 2, 3.5));
}

/// One fight in a form of a mission while it goes on: how many phases of its enemies are behind the group, how long it takes, and who keeps a vow in it.
module engine.server.formclock;

import engine.core.time : Tick, toMs;
import engine.game.deeds : phasesPassed;
import engine.game.defs : Stat;
import engine.game.unit : place, UnitId;
import engine.game.world : World;
import engine.server.honourrows : HonourRows, vowsOf;
import std.algorithm : canFind, filter;
import std.array : array;

package struct FormClock
{
    private static struct Enemy
    {
        UnitId unit;
        const(ubyte)[] percents;            /// where its phases begin
        ubyte passed;                       /// healing gives none of them back
    }

    private const(HonourRows)* rows;
    private Enemy[] enemies;
    private Tick from, until;
    private const(uint)[][] kept;           /// by unit: the vows that they have had in every step
    private bool isOn;                      /// a step of it has been followed

@safe:

    this(const(HonourRows)* rows)
    {
        this.rows = rows;
    }

    /// An enemy with phases. The first of them starts the clock.
    void came(UnitId unit, const ubyte[] percents, Tick now)
    {
        if (!percents.length)
            return;
        if (!enemies.length)
            from = until = now;
        enemies ~= Enemy(unit, percents);
    }

    /// After each step.
    void follow(const World world)
    {
        if (!enemies.length || isOver)
            return;
        foreach (ref enemy; enemies)
            if (world.exists(enemy.unit))
            {
                const unit = &world.unit(enemy.unit);
                const passed = phasesPassed(enemy.percents, unit.alive ? unit.health : 0, cast(long) unit.stat(Stat.maxHealth));
                if (passed > enemy.passed)
                    enemy.passed = passed;
            }
        until = world.now;
        kept.length = world.units.length;
        foreach (i, ref unit; world.units)
        {
            const now = vowsOf(*rows, unit.talents);
            kept[i] = isOn ? kept[i].filter!(vow => now.canFind(vow)).array : now;
        }
        isOn = true;
    }

    private bool isOver() const
    {
        foreach (ref enemy; enemies)
            if (enemy.passed < enemy.percents.length)
                return false;
        return true;
    }

    ubyte phases() const
    {
        uint all;
        foreach (ref enemy; enemies)
            all += enemy.passed;
        return all > ubyte.max ? ubyte.max : cast(ubyte) all;
    }

    /// Of everybody who has come.
    ubyte allPhases() const
    {
        uint all;
        foreach (ref enemy; enemies)
            all += enemy.percents.length;
        return all > ubyte.max ? ubyte.max : cast(ubyte) all;
    }

    /// Until the last of them has fallen.
    uint tookMs() const
    {
        return cast(uint) toMs(until - from);
    }

    /// From the first step to the last.
    const(uint)[] keptBy(UnitId who) const
    {
        return who.place <= kept.length ? kept[who.place - 1] : null;
    }
}

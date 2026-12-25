/// A great power that draws the world in its own style while it lasts: a ball that grows from where it began, and falls together at the end.
/// Only a picture. Whoever looks sees it from anywhere, but in a crowd only at its place, see CrowdDef. Walls, ways and blows stay as they are.
module engine.client.view.realms;

import engine.client.view.crowd : calmed, CrowdDef;
import engine.client.view.kits : ArtStyleDef, KitEffectDef;
import engine.client.view.moves : Moves;
import engine.core.math : length, lerp, Vec3;
import engine.game.unit : UnitId;
import engine.scene.frame : ArtStyle, Realm;
import std.algorithm : clamp, min, remove;

struct Realms
{
    private static struct One
    {
        UnitId unit, other;     /// whose it is, and with whom
        const(KitEffectDef)* row;
        Vec3 centre;
        float age = 0;          /// in ms
        float fallen = 0;       /// ms since the power ended
        bool seen;
        bool whole;             /// it is for the whole screen
        bool begun;
        float share = 0;        /// how far it has come from its place to the whole screen, 0 to 1
    }

    /// How long a realm takes from its place to the whole screen, when somebody walks into it, and back. And how much farther than its edge one has to
    /// walk out again. Ours.
    private enum float spreads = 0.5f, holds = 1.25f;

    private One[] all;
    private float near = 0, calm = 0;       /// of the crowd, while there is one

    /// The power of this unit still lasts. The first time says where it began, and for how long already.
    void hold(UnitId unit, const(KitEffectDef)* row, Vec3 feet, float age, UnitId other = UnitId.init)
    {
        foreach (ref one; all)
            if (one.unit == unit && one.row is row && !one.fallen)
            {
                one.seen = true;
                return;
            }
        all ~= One(unit, other, row, feet, age, 0, true);
    }

    /// After every hold of this step. In a crowd it matters who looks, and from where.
    void advance(float seconds, const(CrowdDef)* crowd = null, UnitId own = UnitId.init, Vec3 feet = Vec3.init)
    {
        if (crowd)
            near = crowd.realmYards;
        calm = crowd ? crowd.calm : 0;
        const chosen = crowd ? choose(own, feet) : all.length;
        foreach (i, ref one; all)
        {
            one.whole = !crowd || i == chosen;
            const step = one.begun ? seconds / spreads : 1;         // one that begins is there at once
            one.begun = true;
            one.share = clamp(one.share + (one.whole ? step : -step), 0, 1);
            one.age += seconds * 1000;
            if (!one.seen)
                one.fallen += seconds * 1000;
            one.seen = false;
        }
        all = all.remove!(one => one.fallen > 0 && one.fallen >= one.row.fallMs);
    }

    /// One at a time: one's own, or else the first of those that concern one.
    private size_t choose(UnitId own, Vec3 feet) const
    {
        size_t best = all.length;
        foreach (i, ref one; all)
        {
            const concerns = one.unit == own || one.other == own || length(feet - one.centre) < near * (one.whole ? holds : 1);
            if (concerns && (best == all.length || one.unit == own && all[best].unit != own))
                best = i;
        }
        return best;
    }

    /// Is one of them wider than its place?
    bool covers() const pure nothrow @nogc @safe
    {
        foreach (ref one; all)
            if (one.whole && radiusOf(one) > near)
                return true;
        return false;
    }

    private float radiusOf(const ref One one) const pure nothrow @nogc @safe
    {
        const whole = one.row.endSize;
        return reach(*one.row, one.age, one.fallen) * (one.share >= 1 ? 1 : lerp(min(1, near / whole), 1f, one.share * one.share));
    }

    /// Other units are in sight. One whose unit has gone falls together where it is.
    void arrange(const Moves moves)
    {
        foreach (ref one; all)
        {
            one.unit = one.unit ? moves.now(one.unit) : one.unit;
            one.other = one.other ? moves.now(one.other) : one.other;
        }
    }

    const(Realm)[] shown(const ArtStyleDef[] styles) const
    {
        const(Realm)[] result;
        foreach (ref one; all)
            foreach (ref style; styles)
                if (style.id == one.row.style)
                    result ~= Realm(one.centre, radiusOf(one), one.age / 1000, calm > 0 ? calmed(style.style, calm) : style.style);
        return result;
    }
}

/// It starts slowly and then rushes over the place. The end is as fast at first as the beginning was at last.
private float reach(const ref KitEffectDef row, float age, float fallen) pure nothrow @nogc @safe
{
    const grown = row.riseMs ? min(1, age / row.riseMs) : 1;
    const left = fallen > 0 ? 1 - min(1, fallen / row.fallMs) : 1;
    return row.endSize * grown * grown * left * left;
}

unittest // 100 yards in 2 s: a quarter after one. It stays where it began. Ended, half the fall later a quarter is left, and then nothing.
{
    KitEffectDef row = {endSize: 100, riseMs: 2000, fallMs: 400, style: 1};
    const ArtStyleDef[1] styles = [{id: 1, glow: Vec3(255, 0, 255)}];
    Realms realms;
    foreach (i; 0 .. 4)
    {
        realms.hold(UnitId(1), &row, Vec3(i, 0, 0), 0);
        realms.advance(0.25f);
    }
    auto seen = realms.shown(styles);
    assert(seen.length == 1 && seen[0].radius == 25 && seen[0].centre.x == 0 && seen[0].age == 1 && seen[0].style.glow == Vec3(1, 0, 1));
    foreach (i; 0 .. 4)
    {
        realms.hold(UnitId(1), &row, Vec3(9, 0, 0), 0);
        realms.advance(0.25f);
    }
    assert(realms.shown(styles)[0].radius == 100);
    realms.advance(0.2f);
    assert(realms.shown(styles)[0].radius == 25);
    realms.hold(UnitId(1), &row, Vec3(9, 0, 0), 0);         // it was used again: a new one begins beside the old one
    assert(realms.shown(styles).length == 2);
    realms.advance(0.2f);
    assert(realms.shown(styles).length == 1 && realms.shown(styles)[0].centre.x == 9);
}

unittest // Others come into sight: it goes on under its unit's new number. The unit goes out of sight: it falls together where it is.
{
    KitEffectDef row = {endSize: 100, fallMs: 400, style: 1};
    const ArtStyleDef[1] styles = [{id: 1}];
    Realms realms;
    realms.hold(UnitId(1), &row, Vec3(3, 0, 0), 0);
    realms.advance(0.1f);
    realms.arrange(Moves([UnitId.init, UnitId(1)]));
    realms.hold(UnitId(2), &row, Vec3(9, 0, 0), 0);
    realms.advance(0.1f);
    assert(realms.shown(styles).length == 1 && realms.shown(styles)[0].centre.x == 3 && realms.shown(styles)[0].radius == 100);
    realms.arrange(Moves([UnitId.init]));
    realms.advance(0.2f);
    assert(realms.shown(styles)[0].radius == 25 && realms.shown(styles)[0].centre.x == 3);
    realms.advance(0.2f);
    assert(!realms.shown(styles).length);
}

unittest // In a crowd a realm of 130 yards is 12 for whoever stands 20 away. Going in opens it, a quarter of the way after half the time, 12 + 118 / 4, and it closes again not at 14 yards but at 16
{
    const CrowdDef crowd = {above: 3, realmYards: 12, calm: 0.5f};
    KitEffectDef row = {endSize: 130, fallMs: 400, style: 1};
    const ArtStyleDef[1] styles = [{id: 1, line: Vec3(0, 255, 0)}];
    Realms realms;
    float after(float seconds, float away)
    {
        realms.hold(UnitId(1), &row, Vec3.init, 0, UnitId(2));
        realms.advance(seconds, &crowd, UnitId(3), Vec3(away, 0, 0));
        return realms.shown(styles)[0].radius;
    }
    assert(after(0.1f, 20) == 12 && after(1, 20) == 12 && !realms.covers);
    assert(realms.shown(styles)[0].style.line.y == 0.5f);
    assert(after(0.25f, 5) == 41.5f && realms.covers && after(0.25f, 5) == 130 && after(1, 14) == 130);
    assert(after(0.25f, 16) == 41.5f && !realms.covers && after(0.25f, 16) == 12);
    // for its caster and for whom it is about it is whole at once, however far they are
    foreach (own; [UnitId(1), UnitId(2)])
    {
        Realms his;
        his.hold(UnitId(1), &row, Vec3.init, 0, UnitId(2));
        his.advance(0.1f, &crowd, own, Vec3(50, 0, 0));
        assert(his.shown(styles)[0].radius == 130 && his.covers);
    }
}

unittest // One at a time: the first that concerns one keeps the screen, but one's own goes before it
{
    const CrowdDef crowd = {above: 3, realmYards: 12};
    KitEffectDef row = {endSize: 130, fallMs: 400, style: 1};
    const ArtStyleDef[1] styles = [{id: 1}];
    Realms realms;
    float[] after(float seconds, uint[] casters...)
    {
        foreach (caster; casters)
            realms.hold(UnitId(caster), &row, Vec3.init, 0);
        realms.advance(seconds, &crowd, UnitId(3), Vec3(5, 0, 0));
        float[] all;
        foreach (ref one; realms.shown(styles))
            all ~= one.radius;
        return all;
    }
    assert(after(0.1f, 1) == [130] && after(0.1f, 1, 2) == [130, 12]);
    assert(after(0.5f, 1, 2, 3) == [12, 12, 130]);
}
